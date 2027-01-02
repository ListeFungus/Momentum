import java.util.Base64

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services") apply false
    // END: FlutterFire Configuration
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val mobilePreview = providers.environmentVariable("MOMENTUM_PREVIEW").orNull == "true"
val previewKeystore = providers.environmentVariable("PREVIEW_KEYSTORE").orNull
val sparkPreview = System.getenv("MOMENTUM_SPARK") == "true"
val isolatedSharingTest = System.getenv("MOMENTUM_ISOLATED_ANDROID_BUILD") == "1"
val dartDefines = providers.gradleProperty("dart-defines").orNull.orEmpty()
    .split(",").map { String(Base64.getDecoder().decode(it)) }
val sparkDefine = "MOMENTUM_SPARK=true" in dartDefines
val debugSparkDefine = "MOMENTUM_DEBUG_SPARK=true" in dartDefines
val demoDefine = "MOMENTUM_FIREBASE_EMULATORS=true" in dartDefines
val playBuild = "MOMENTUM_PLAY=true" in dartDefines
val playPackage = providers.environmentVariable("MOMENTUM_PLAY_ID").orNull
require(playBuild == (playPackage != null)) { "Use tool/play/release.ps1 for Google Play" }
if (playBuild) {
    require(!mobilePreview && !isolatedSharingTest && !demoDefine && !debugSparkDefine && !sparkDefine)
    require(playPackage!!.matches(Regex("[a-z][a-z0-9_]*(\\.[a-z][a-z0-9_]*)+")) &&
        !playPackage.startsWith("com.example.")) { "Invalid Play application ID" }
}
require(!debugSparkDefine || (!mobilePreview && !isolatedSharingTest && !demoDefine && !sparkDefine)) {
    "Live debug is only available in the regular Momentum app without Firebase emulators"
}
require(!sparkPreview || !demoDefine) { "A Spark Preview cannot use emulators" }
require(sparkDefine == sparkPreview) { "Spark requires the Preview build script" }
if (sparkPreview) {
    val prepareOnly = System.getenv("MOMENTUM_PREPARE_UNSIGNED") == "true"
    require(mobilePreview && !isolatedSharingTest && (prepareOnly == (previewKeystore == null)))
    val config = file("src/release/google-services.json")
    require(config.exists()) { "Missing Preview Firebase registration" }
    val json = groovy.json.JsonSlurper().parse(config) as Map<*, *>
    require((json["project_info"] as Map<*, *>)["project_id"] == "momentum-dev-79fbc")
    require((json["client"] as List<*>).any {
        val info = (it as Map<*, *>)["client_info"] as Map<*, *>
        (info["android_client_info"] as Map<*, *>)["package_name"] == "com.example.momentum.preview"
    })
}
if ((!mobilePreview && !isolatedSharingTest && !demoDefine) || sparkPreview) apply(plugin = "com.google.gms.google-services")

if (playBuild) {
    // Keep the emulator and Preview configurations untouched, even during a build.
    val config = file(providers.environmentVariable("MOMENTUM_PLAY_FIREBASE").get())
    val json = groovy.json.JsonSlurper().parse(config) as Map<*, *>
    require((json["project_info"] as Map<*, *>)["project_id"] == "momentum-dev-79fbc")
    require((json["client"] as List<*>).count {
        val info = (it as Map<*, *>)["client_info"] as Map<*, *>
        (info["android_client_info"] as Map<*, *>)["package_name"] == playPackage
    } == 1) { "Missing Play Firebase registration" }
    // The plugin sets its default search paths in the task registration action.
    // Override those only after registration, and only for this release task.
    afterEvaluate {
        tasks.named<com.google.gms.googleservices.GoogleServicesTask>("processReleaseGoogleServices") {
            googleServicesJsonFiles.set(listOf(config))
            googleServicesJsonFiles.disallowChanges()
        }
    }
    androidComponents.beforeVariants { if (it.buildType != "release") it.enable = false }
    // The engine in Flutter's Maven artifact is already stripped. Supply the
    // matching tables separately, never as JNI libraries in the installed app.
    val engineSymbols = file(providers.environmentVariable("MOMENTUM_PLAY_SYMBOLS").get())
    androidComponents.onVariants(androidComponents.selector().withBuildType("release")) { variant ->
        for (abi in listOf("arm64-v8a", "armeabi-v7a", "x86_64")) {
            variant.bundleConfig.addMetadataFile(
                "com.android.tools.build.debugsymbols/$abi",
                layout.file(providers.provider { engineSymbols.resolve("$abi/libflutter.so.sym") }),
            )
        }
    }
}

android {
    namespace = "com.example.momentum"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "29.0.14206865"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    defaultConfig {
        applicationId = playPackage ?: if (mobilePreview) "com.example.momentum.preview" else "com.example.momentum"
        manifestPlaceholders["appLabel"] = if (mobilePreview) "Momentum Preview" else "Momentum"
        // Google Play automatic protection requires API 24. Keep local builds compatible with API 23.
        minSdk = if (playBuild) 24 else 23
        targetSdk = if (playBuild) maxOf(36, flutter.targetSdkVersion) else flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (mobilePreview && previewKeystore != null) {
            create("preview") {
                storeFile = file(previewKeystore)
                storePassword = providers.environmentVariable("PREVIEW_STORE_PASSWORD").get()
                keyAlias = "momentum-preview"
                keyPassword = storePassword
            }
        }
    }

    buildTypes {
        debug {
            if (isolatedSharingTest) {
                applicationIdSuffix = ".sharingtest"
            }
        }
        release {
            // AGP extracts the Dart AOT symbols before stripping the installed libraries.
            if (playBuild) ndk.debugSymbolLevel = "SYMBOL_TABLE"
            // Play bundles are signed separately with jarsigner. Gradle never gets the secret.
            signingConfig = if (playBuild) null
                else if (mobilePreview) signingConfigs.findByName("preview")
                else signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_11)
    }
}

flutter {
    source = "../.."
}
