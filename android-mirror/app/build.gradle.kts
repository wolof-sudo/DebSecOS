plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

android {
    namespace = "os.debsec.mirror"
    compileSdk = 36

    defaultConfig {
        applicationId = "os.debsec.mirror"
        minSdk = 29          // Android 10: MediaProjection foreground service type
        targetSdk = 36
        versionCode = 1
        versionName = "0.1.0"
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    buildFeatures { viewBinding = false }
}

kotlin {
    compilerOptions { jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17) }
}

// Deliberately no AndroidX/Compose/Material dependencies: the app does one thing,
// and the framework alone keeps the APK small (debloat, design rule 21).
dependencies { }
