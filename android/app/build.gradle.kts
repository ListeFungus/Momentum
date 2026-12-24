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
if (!mobilePreview) apply(plugin = "com.google.gms.google-services")

val isolatedSharingTest = System.getenv("MOMENTUM_ISOLATED_ANDROID_BUILD") == "1"

android {
    namespace = "com.example.momentum"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "29.0.14206865"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = if (mobilePreview) "com.example.momentum.preview" else "com.example.momentum"
        manifestPlaceholders["appLabel"] = if (mobilePreview) "Momentum Preview" else "Momentum"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 23
        targetSdk = flutter.targetSdkVersion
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
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = if (mobilePreview) signingConfigs.findByName("preview")
                else signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_11)
    }
}

if (isolatedSharingTest) {
    // The test package starts the named demo app from Dart. It has no real
    // Google Services registration and is installed next to the user's app.
    tasks.matching { it.name == "processDebugGoogleServices" }.configureEach {
        enabled = false
    }
}

flutter {
    source = "../.."
}
