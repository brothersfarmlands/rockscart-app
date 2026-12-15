plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.rockscart.rockscart"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.rockscart.rockscart"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Staging key (android/app/staging.keystore, or the STAGING_KEYSTORE_B64 GitHub secret) so every build has the same SHA-1 that Firebase (Google sign-in) knows.
    // Not for the Play Store: Play builds are signed with the private upload key instead (see below).
    val stagingKey = file("staging.keystore")
    // Play Store upload key: set UPLOAD_STORE_FILE and UPLOAD_STORE_PASSWORD (the "Play Store bundle" workflow does this
    // from the UPLOAD_KEYSTORE_B64 and UPLOAD_KEYSTORE_PASSWORD GitHub secrets).
    val uploadStore = System.getenv("UPLOAD_STORE_FILE")?.takeIf { it.isNotBlank() }
    signingConfigs {
        create("staging") {
            storeFile = file("staging.keystore")
            storePassword = "android"
            keyAlias = "staging"
            keyPassword = "android"
        }
        if (uploadStore != null) {
            create("upload") {
                storeFile = file(uploadStore)
                storePassword = System.getenv("UPLOAD_STORE_PASSWORD")
                keyAlias = System.getenv("UPLOAD_KEY_ALIAS") ?: "upload"
                keyPassword = System.getenv("UPLOAD_KEY_PASSWORD") ?: System.getenv("UPLOAD_STORE_PASSWORD")
            }
        }
    }

    buildTypes {
        debug {
            if (stagingKey.exists()) signingConfig = signingConfigs.getByName("staging")
        }
        release {
            signingConfig = signingConfigs.getByName(
                when {
                    uploadStore != null -> "upload"
                    stagingKey.exists() -> "staging"
                    else -> "debug"
                },
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
