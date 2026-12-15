import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing comes from android/key.properties, which CI generates from
// GitHub Secrets (see .github/workflows/build-apk.yml) so every build uses
// the SAME keystore — a stable SHA-1 is required for Google sign-in. Without
// that file, release builds fall back to debug signing (local dev).
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

android {
    namespace = "com.dermacheckerbd.derma_checker_bd"
    compileSdk = flutter.compileSdkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.dermacheckerbd.derma_checker_bd"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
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
            keyAlias = keystoreProperties.getProperty("keyAlias") ?: ""
            keyPassword = keystoreProperties.getProperty("keyPassword") ?: ""
            storeFile =
                file(keystoreProperties.getProperty("storeFile") ?: "upload-keystore.jks")
            storePassword = keystoreProperties.getProperty("storePassword") ?: ""
        }
        // Repo-local debug keystore (committed): every machine and every CI
        // run signs debug builds — and release builds without key.properties
        // — with the SAME fingerprint. That single, stable SHA-1 is what the
        // Google OAuth Android client must be registered with; without it,
        // native Google sign-in fails with sign_in_failed / DEVELOPER_ERROR.
        // Passwords are the well-known public debug values ("android") —
        // safe to commit, this keystore never signs a production release.
        getByName("debug") {
            storeFile = file("debug.keystore")
            storePassword = "android"
            keyAlias = "androiddebugkey"
            keyPassword = "android"
        }
    }

    buildTypes {
        release {
            // Signed with the CI-restored upload keystore when present;
            // otherwise debug keys so `flutter run --release` still works.
            signingConfig = if (keystorePropertiesFile.exists())
                signingConfigs.getByName("release")
            else
                signingConfigs.getByName("debug")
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

// Self-healing debug signing: if the repo-local debug keystore is missing
// (e.g. a clone where .gitignore stripped it, or a fresh CI checkout),
// regenerate it with the standard debug credentials instead of failing
// `validateSigningDebug` with "Keystore file ... not found". When the
// committed keystore IS present this task is a no-op and the stable
// SHA-1 registered with the Google OAuth Android client is preserved.
val ensureDebugKeystore = tasks.register<Exec>("ensureDebugKeystore") {
    val ksFile = file("debug.keystore")
    onlyIf { !ksFile.exists() }
    commandLine(
        "keytool", "-genkeypair",
        "-keystore", ksFile.absolutePath,
        "-storetype", "PKCS12",
        "-storepass", "android",
        "-keypass", "android",
        "-alias", "androiddebugkey",
        "-keyalg", "RSA",
        "-keysize", "2048",
        "-validity", "10000",
        "-dname", "CN=Android Debug, O=DermaCheckerBD, C=US",
    )
}

tasks.matching { it.name == "validateSigningDebug" }.configureEach {
    dependsOn(ensureDebugKeystore)
}
