import com.google.firebase.crashlytics.buildtools.gradle.CrashlyticsExtension
import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing reads android/key.properties (never committed). Without it,
// release builds are signed with the debug key so CI can build them; such
// builds must never be uploaded to Play.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
val hasReleaseKey = keystorePropertiesFile.exists()
if (hasReleaseKey) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

// AdMob App ID (not secret). dev always uses Google's test App ID. prod uses
// the real one from the Gradle property admobAppIdProd; until the AdMob
// account exists it is Google's test App ID too, because the ad SDK stops the
// app at start without a valid one (docs/ads.md).
val admobTestAppId = "ca-app-pub-3940256099942544~3347511713"
val admobProdAppId = (project.findProperty("admobAppIdProd") as String?) ?: admobTestAppId

android {
    namespace = "com.ourmoney.app"
    // flutter_local_notifications 23 and androidx.core 1.19 need API 37.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications needs Java 8+ time APIs on older Android.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures {
        resValues = true
    }

    defaultConfig {
        applicationId = "com.ourmoney.app"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    flavorDimensions += "environment"
    productFlavors {
        create("dev") {
            dimension = "environment"
            applicationIdSuffix = ".dev"
            manifestPlaceholders["admobAppId"] = admobTestAppId
            resValue("string", "app_name", "OurMoney Dev")
        }
        create("prod") {
            dimension = "environment"
            manifestPlaceholders["admobAppId"] = admobProdAppId
            resValue("string", "app_name", "OurMoney")
        }
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // Builds never upload R8 mapping files to Crashlytics: CI and local
            // builds must not write to the dev or prod projects. Turned on
            // with the Play release pipeline (Epic 5).
            configure<CrashlyticsExtension> {
                mappingFileUploadEnabled = false
            }
            signingConfig =
                if (hasReleaseKey) {
                    signingConfigs.getByName("release")
                } else {
                    signingConfigs.getByName("debug")
                }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
