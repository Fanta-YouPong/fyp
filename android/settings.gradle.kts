pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "8.9.1" apply false
    // START: FlutterFire Configuration
    // BLK-01: il plugin Crashlytics 3.x richiede google-services >= 4.4.1.
    // Con 4.3.15 il task :app:uploadCrashlyticsMappingFile*Release non era
    // nemmeno creabile e la build release falliva in configurazione.
    id("com.google.gms.google-services") version("4.4.2") apply false
    // Crashlytics (A1): upload dei mapping in build; la RACCOLTA runtime è
    // disattivata nel manifest e attivata solo nel flavor beta (main.dart).
    id("com.google.firebase.crashlytics") version("3.0.2") apply false
    // END: FlutterFire Configuration
    id("org.jetbrains.kotlin.android") version "2.1.0" apply false
}

include(":app")
