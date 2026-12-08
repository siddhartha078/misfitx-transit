import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keyProps = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}


android {
    namespace = "com.misfitx.misfitx_transit"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.misfitx.transit"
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
        // Redmi Note 12 Pro is 64-bit ARM: ship only arm64-v8a.
    }

    // Redmi Note 12 Pro is 64-bit ARM: drop the other ABIs that plugins bundle.
    // Native libs stay compressed in the APK and are unpacked at install (smaller download; the
    // Valhalla engine alone is ~7.6 MB stripped).
    packaging {
        jniLibs {
            excludes += listOf("lib/armeabi-v7a/**", "lib/x86_64/**", "lib/x86/**")
            useLegacyPackaging = true
        }
    }

    // Release signing comes from android/key.properties (git-ignored; keep the key out of the public repo).
    // Without it, release builds are signed with the debug key.
    signingConfigs {
        if (keyProps.getProperty("storeFile") != null) {
            create("misfitx") {
                storeFile = file(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("storePassword")
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("misfitx") ?: signingConfigs.getByName("debug")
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
    // Offline routing engine (Valhalla 3.9.2). The published .so is unstripped (133 MB);
    // AGP strips it with the NDK at packaging time.
    implementation("io.github.rallista:valhalla-mobile:0.6.6")
    implementation("io.github.rallista:valhalla-models-config:0.6.0") // ValhallaConfig is runtime-only in the POM
    // Compile-only, same versions the maplibre_gl plugin ships (MapLibre 13.7.1 is built on OkHttp 4.12):
    // lets MainActivity give MapLibre an OkHttp client that keeps to OpenFreeMap's limits (4 parallel
    // requests, our User-Agent) without changing which versions end up in the APK.
    compileOnly("org.maplibre.gl:android-sdk-opengl:13.7.1")
    compileOnly("com.squareup.okhttp3:okhttp:4.12.0")
}
