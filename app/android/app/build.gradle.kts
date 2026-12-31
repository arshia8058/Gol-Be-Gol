import java.util.Properties
import java.io.FileInputStream

// Release signing: credentials come from key.properties (local, gitignored)
// or environment variables (CI secrets). Never hardcode passwords here.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}
fun signingValue(prop: String, env: String): String? =
    ((keystoreProperties[prop] as String?) ?: System.getenv(env))
        ?.trim()
        ?.removePrefix("Secret:")
        ?.trim()
        ?.replace(Regex("\\s+"), "")

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "io.github.arshia8058.gol_be_gol"
    // flutter_local_notifications / androidx.core 1.19.0 require SDK 37.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Required by flutter_local_notifications (desugaring).
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "io.github.arshia8058.gol_be_gol"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            val storePath = signingValue("storeFile", "KEYSTORE_PATH")
            if (storePath != null) {
                storeFile = file(storePath)
                storePassword = signingValue("storePassword", "KEYSTORE_PASSWORD")
                keyAlias = signingValue("keyAlias", "KEY_ALIAS")
                keyPassword = signingValue("keyPassword", "KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            // Real release signing when credentials are present (CI secrets or
            // local key.properties). Debug fallback only for local dev builds
            // without the keystore; CI sets REQUIRE_RELEASE_SIGNING=1 so a
            // missing secret fails the build instead of silently debug-signing.
            val hasReleaseKey = signingValue("storeFile", "KEYSTORE_PATH") != null
            if (!hasReleaseKey && System.getenv("REQUIRE_RELEASE_SIGNING") == "1") {
                throw GradleException("Release signing secrets are missing (KEYSTORE_BASE64/KEYSTORE_PASSWORD/KEY_ALIAS/KEY_PASSWORD). Refusing to debug-sign a release APK.")
            }
            signingConfig = if (hasReleaseKey) {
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

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

// Firebase (optional): to enable FCM, drop google-services.json into this
// android/app folder, then uncomment the next line AND the classpath line
// documented in NOTES.md. The app builds and runs without it.
// apply(plugin = "com.google.gms.google-services")
