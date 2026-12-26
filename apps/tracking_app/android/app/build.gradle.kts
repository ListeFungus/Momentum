plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Private release key lives outside every Git worktree.
val signingHome = file(System.getProperty("user.home") + "/.android/momentum-tracking")
val keyFile = signingHome.resolve("tracking.p12")
val passwordFile = signingHome.resolve("password.txt")

android {
    namespace = "de.upgear.tracking_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        applicationId = "de.upgear.tracking_app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        resValue("string", "tracking_title", "Workout-Tracking")
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (keyFile.isFile && passwordFile.isFile) {
            create("tracking") {
                storeFile = keyFile
                storePassword = passwordFile.readText().trim()
                keyAlias = "tracking"
                keyPassword = storePassword
            }
        }
    }

    buildTypes {
        debug {
            applicationIdSuffix = ".debug"
            resValue("string", "tracking_title", "Workout · Test")
        }
        release {
            signingConfig = signingConfigs.findByName("tracking")
        }
    }
}

// Never silently create a release with a disposable signing key.
gradle.taskGraph.whenReady {
    if (allTasks.any { it.project == project && it.name.contains("Release") }) {
        check(keyFile.isFile && passwordFile.isFile) {
            "Missing personal signing files. See apps/tracking_app/README.md"
        }
    }
}

flutter {
    source = "../.."
}
