import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
    // END: FlutterFire Configuration
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Firma release: credenziali in android/key.properties (GITIGNORATO) che punta
// al keystore FUORI dal repo.
//
// BLK-01: prima, senza key.properties, la variante release ripiegava in
// SILENZIO sulla firma debug. Il risultato era un APK "release" non
// distribuibile (Play lo rifiuta) e non aggiornabile sopra un'installazione
// firmata correttamente, senza un solo warning. Ora il fallback non esiste:
// una release senza keystore fallisce esplicitamente (vedi il controllo
// fail-closed in fondo al file). Debug e profile restano costruibili ovunque.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseKeystore = keystorePropertiesFile.exists()
if (hasReleaseKeystore) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

/// Chiavi obbligatorie: un key.properties incompleto deve fallire come un
/// key.properties assente, non produrre una configurazione di firma a metà.
val requiredKeystoreKeys = listOf("keyAlias", "keyPassword", "storeFile", "storePassword")
val missingKeystoreKeys =
    if (hasReleaseKeystore) {
        requiredKeystoreKeys.filter { keystoreProperties[it] == null }
    } else {
        emptyList()
    }

android {
    namespace = "com.mav.fyp"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Core library desugaring: richiesto da flutter_local_notifications per
        // usare le API java.time su minSdk bassi. Senza, la build fallisce con
        // "requires core library desugaring to be enabled".
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.mav.fyp"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Flavor "beta": app installabile ACCANTO alla prod (.beta) che punta al
    // progetto Firebase separato con suffisso -beta. Il google-services.json
    // del progetto beta va in android/app/src/beta/ (il plugin google-services
    // lo risolve per flavor). Build:
    //   flutter build apk --release --flavor beta --dart-define=FYP_ENV=beta
    flavorDimensions += "env"
    productFlavors {
        create("prod") {
            dimension = "env"
            resValue("string", "app_name", "FantaYouPong")
        }
        create("beta") {
            dimension = "env"
            applicationIdSuffix = ".beta"
            versionNameSuffix = "-beta"
            resValue("string", "app_name", "FYP Beta")
        }
    }

    signingConfigs {
        create("release") {
            if (hasReleaseKeystore && missingKeystoreKeys.isEmpty()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // Nessun fallback sulla debug key: se il keystore manca la
            // variante resta NON firmata e il controllo fail-closed sotto
            // interrompe la build. Un artefatto non firmato e' comunque
            // preferibile a uno firmato in debug, perche' non e'
            // installabile per errore al posto di una release vera.
            signingConfig =
                if (hasReleaseKeystore && missingKeystoreKeys.isEmpty()) {
                    signingConfigs.getByName("release")
                } else {
                    null
                }
        }
    }
}

// Fail-closed (BLK-01): interrompe solo quando si sta davvero costruendo un
// artefatto release, così `flutter build apk --debug` e `--profile` continuano
// a funzionare su macchine senza keystore. Il messaggio non stampa mai valori
// del keystore: solo quali chiavi mancano.
gradle.taskGraph.whenReady {
    val buildingRelease = allTasks.any { task ->
        task.name.contains("Release") &&
            listOf("assemble", "bundle", "package", "sign").any { task.name.startsWith(it) }
    }
    if (!buildingRelease) return@whenReady

    if (!hasReleaseKeystore) {
        throw GradleException(
            "Build release rifiutata: android/key.properties non trovato.\n" +
                "La firma debug NON e' un fallback valido per una release: " +
                "l'artefatto non sarebbe distribuibile ne' installabile sopra " +
                "una build firmata correttamente.\n" +
                "Crea android/key.properties (gitignorato) con keyAlias, " +
                "keyPassword, storeFile, storePassword."
        )
    }
    if (missingKeystoreKeys.isNotEmpty()) {
        throw GradleException(
            "Build release rifiutata: android/key.properties e' incompleto.\n" +
                "Chiavi mancanti: ${missingKeystoreKeys.joinToString(", ")}."
        )
    }
}

flutter {
    source = "../.."
}

dependencies {
    // Libreria di desugaring per le API java.time (vedi isCoreLibraryDesugaringEnabled).
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
