import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.isFile) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

val signingProperties =
    mapOf(
        "storeFile" to
            (keystoreProperties.getProperty("storeFile")
                ?: System.getenv("CARE_PILOT_UPLOAD_STORE_FILE")),
        "storePassword" to
            (keystoreProperties.getProperty("storePassword")
                ?: System.getenv("CARE_PILOT_UPLOAD_STORE_PASSWORD")),
        "keyAlias" to
            (keystoreProperties.getProperty("keyAlias")
                ?: System.getenv("CARE_PILOT_UPLOAD_KEY_ALIAS")),
        "keyPassword" to
            (keystoreProperties.getProperty("keyPassword")
                ?: System.getenv("CARE_PILOT_UPLOAD_KEY_PASSWORD")),
    )
val missingSigningProperties =
    signingProperties.filterValues { it.isNullOrBlank() }.keys
val signingConfigured = missingSigningProperties.isEmpty()

if (signingConfigured) {
    val storeFile = rootProject.file(signingProperties.getValue("storeFile")!!)
    if (!storeFile.isFile) {
        throw GradleException("Android release keystore not found: $storeFile")
    }
}

val releaseBuildRequested =
    gradle.startParameter.taskNames.any { it.contains("Release", ignoreCase = true) }
if (releaseBuildRequested && !signingConfigured) {
    throw GradleException(
        "Android release signing is incomplete. Missing: " +
            missingSigningProperties.joinToString() +
            ". Configure android/key.properties or the CARE_PILOT_UPLOAD_* environment variables.",
    )
}

android {
    namespace = "net.flozi.capi"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "net.flozi.capi"
        minSdk = 28
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (signingConfigured) {
            create("release") {
                keyAlias = signingProperties.getValue("keyAlias")
                keyPassword = signingProperties.getValue("keyPassword")
                storeFile = rootProject.file(signingProperties.getValue("storeFile")!!)
                storePassword = signingProperties.getValue("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    implementation("androidx.health.connect:connect-client:1.1.0")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
