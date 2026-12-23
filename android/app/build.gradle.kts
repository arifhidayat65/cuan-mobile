import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Google Services (Firebase) — applied only when google-services.json is
// present (added after completing FIREBASE_SETUP.md). This keeps the build
// working before Firebase is configured.
val qaBuild = System.getenv("CUAN_QA") == "1"
if (!qaBuild && file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

val releaseKeys = Properties()
val keyFile = rootProject.file("key.properties")
if (keyFile.isFile) keyFile.inputStream().use { releaseKeys.load(it) }
// Local release builds can supply a short-lived password without
// writing it into the repository or passing it on the command line.
System.getenv("CUAN_UPLOAD_PASSWORD")?.takeIf { it.isNotBlank() }?.let {
    releaseKeys.setProperty("storePassword", it)
    releaseKeys.setProperty("keyPassword", it)
}
val hasSigningKeys = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
    .all { !releaseKeys.getProperty(it).isNullOrBlank() }

android {
    namespace = "com.cuan.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = if (qaBuild) "com.cuan.app.qa" else "com.cuan.app"
        manifestPlaceholders["cuanLabel"] = if (qaBuild) "Cuan QA" else "Cuan"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (hasSigningKeys) {
                storeFile = rootProject.file(releaseKeys.getProperty("storeFile"))
                storePassword = releaseKeys.getProperty("storePassword")
                keyAlias = releaseKeys.getProperty("keyAlias")
                keyPassword = releaseKeys.getProperty("keyPassword")
            }
        }
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            proguardFiles("proguard-rules.pro")
        }
    }
}

tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    doFirst {
        check(hasSigningKeys) { "Missing release credentials in android/key.properties" }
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
