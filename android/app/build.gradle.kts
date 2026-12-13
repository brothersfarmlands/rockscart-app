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
    // Not for the Play Store: make a private upload key before publishing.
    val stagingKey = file("staging.keystore")
    signingConfigs {
        create("staging") {
            storeFile = file("staging.keystore")
            storePassword = "android"
            keyAlias = "staging"
            keyPassword = "android"
        }
    }

    buildTypes {
        debug {
            if (stagingKey.exists()) signingConfig = signingConfigs.getByName("staging")
        }
        release {
            signingConfig = signingConfigs.getByName(if (stagingKey.exists()) "staging" else "debug")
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
