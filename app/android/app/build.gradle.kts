import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "online.cartica.cartica_pos"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "online.cartica.cartica_pos"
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

    // La llave de firma nunca entra al repositorio (ADR 0003, ADR 0009). En
    // local va en android/key.properties; en la integracion continua, en
    // variables de entorno que llenan los secretos de GitHub. Sin llave, el
    // APK sale con la de depuracion y no sirve para actualizar cajas reales.
    val keyProperties = Properties().apply {
        val file = rootProject.file("key.properties")
        if (file.exists()) {
            file.inputStream().use { load(it) }
        }
    }
    fun signing(name: String, env: String): String? =
        keyProperties.getProperty(name) ?: System.getenv(env)

    val storeFilePath = signing("storeFile", "CARTICA_POS_KEYSTORE")

    signingConfigs {
        if (storeFilePath != null) {
            create("release") {
                storeFile = file(storeFilePath)
                storePassword = signing("storePassword", "CARTICA_POS_KEYSTORE_PASSWORD")
                keyAlias = signing("keyAlias", "CARTICA_POS_KEY_ALIAS")
                keyPassword = signing("keyPassword", "CARTICA_POS_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (storeFilePath != null) {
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
    // FileProvider para entregar el APK nuevo al instalador del sistema.
    implementation("androidx.core:core:1.13.1")
}
