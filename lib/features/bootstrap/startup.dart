import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show DeviceOrientation, SystemChrome;
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/app_check/app_check_config.dart';
import '../../core/constants/backend.dart';
import '../../core/constants/environment.dart';
import '../../firebase_options.dart';
import '../../firebase_options_beta.dart' as beta;

/// Con `--dart-define=USE_FIREBASE_EMULATORS=true` l'app punta agli emulatori
/// locali invece che alla produzione (gli emulatori si avviano dal repo
/// GestFYP, che possiede il backend). Host sovrascrivibile per i device
/// Android fisici/emulati: `--dart-define=FIREBASE_EMULATOR_HOST=10.0.2.2`.
const bool useFirebaseEmulators = bool.fromEnvironment(
  'USE_FIREBASE_EMULATORS',
);
const String firebaseEmulatorHost = String.fromEnvironment(
  'FIREBASE_EMULATOR_HOST',
  defaultValue: 'localhost',
);

/// Opzioni fittizie degli emulatori fuori da Android: un progetto `demo-`
/// non richiede chiavi vere, e non ne esistono da far trapelare. Le stesse
/// della console gestfyp.
const FirebaseOptions opzioniEmulatore = FirebaseOptions(
  apiKey: 'demo-api-key',
  appId: '1:000000000000:web:0000000000000000',
  messagingSenderId: '000000000000',
  projectId: kEmulatorProjectId,
  // Senza bucket `useStorageEmulator` fallisce con `no-bucket` e l'avvio si
  // ferma: la console non usa Storage e non ne ha bisogno, l'app sì.
  storageBucket: '$kEmulatorProjectId.appspot.com',
);

/// Tempo massimo concesso all'attivazione di App Check.
///
/// Generoso di proposito: in condizioni normali si conclude in poche centinaia
/// di millisecondi, e questo non è un budget di prestazioni ma una rete di
/// sicurezza contro un'attesa senza fine.
const Duration appCheckTimeout = Duration(seconds: 5);

/// Causa dell'avvio fallito, tradotta in un messaggio comprensibile.
///
/// Sono i soli tre casi che l'utente può distinguere e su cui può agire; non
/// esponiamo mai il codice d'errore né lo stack trace.
enum BootstrapFailure { network, timeout, initialization }

/// Inizializza Firebase e, se richiesto, aggancia gli emulatori.
///
/// Prima veniva eseguita dentro `main()` senza protezioni: un fallimento non
/// arrivava mai a `runApp` e l'app restava per sempre sullo splash nativo,
/// senza messaggio né possibilità di riprovare.
///
/// Restituisce l'ambiente risolto (`kEnvBeta` / `kEnvProd` / `kEnvEmulator`),
/// che serve al chiamante per decidere cosa attivare (es. Crashlytics, vedi
/// `configuraCrashReporting`).
Future<String> initializeFirebase({
  /// Iniettabile perche' il tempo massimo sia verificabile senza piattaforma:
  /// e' una rete di sicurezza contro un'attesa senza fine, e una rete che
  /// nessuno prova non si sa se regge.
  Future<void> Function() attivaAppCheck = activateAppCheck,
}) async {
  // Solo verticale. Il blocco vero è nativo (android:screenOrientation e
  // UISupportedInterfaceOrientations), perché questo agisce solo dopo l'avvio
  // del motore Flutter e da solo lascerebbe ruotare splash e primo frame.
  // Sta PRIMA della guardia d'ambiente e di Firebase: anche la schermata di
  // errore di una build incoerente deve restare in verticale.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  // BLK-02: il flavor Gradle e FYP_ENV erano indipendenti, quindi
  // `--flavor beta` senza define inizializzava PRODUZIONE da un'app marchiata
  // "FYP Beta". La verifica usa il packageName reale del binario (che deriva
  // da applicationIdSuffix, quindi non è falsificabile dal comando di build) e
  // gira PRIMA di Firebase.initializeApp: una combinazione incoerente muore
  // qui, senza aver aperto alcuna connessione.
  final packageInfo = await PackageInfo.fromPlatform();
  final env = resolveFypEnvironment(
    packageName: packageInfo.packageName,
    declaredEnv: kFypEnv,
    isAndroid: !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
    useEmulators: useFirebaseEmulators,
  );

  await Firebase.initializeApp(
    options: switch (env) {
      kEnvEmulator => opzioniEmulatore,
      kEnvBeta => beta.DefaultFirebaseOptions.currentPlatform,
      _ => DefaultFirebaseOptions.currentPlatform,
    },
  );

  // Difesa in profondità: se le FirebaseOptions venissero mai riconfigurate
  // (FlutterFire CLI rigenera questi file) l'app deve accorgersene invece di
  // parlare col progetto sbagliato in silenzio.
  final activeProjectId = Firebase.app().options.projectId;
  if (activeProjectId != expectedProjectId(env)) {
    throw EnvironmentMismatchError(
      'Firebase inizializzato su "$activeProjectId" ma l\'ambiente "$env" '
      'ammette solo "${expectedProjectId(env)}".',
    );
  }
  logBootstrap('ambiente=$env projectId=$activeProjectId');

  if (useFirebaseEmulators) {
    // Host visibile nel log: su device fisico DEVE essere 0.0.0.0 (via
    // adb reverse), non "localhost" che i plugin rimappano in 10.0.2.2.
    logBootstrap('emulatori Firebase attivi, host=$firebaseEmulatorHost');
    await FirebaseAuth.instance.useAuthEmulator(firebaseEmulatorHost, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(firebaseEmulatorHost, 8080);
    FirebaseFunctions.instanceFor(
      region: kFunctionsRegion,
    ).useFunctionsEmulator(firebaseEmulatorHost, 5001);
    await FirebaseStorage.instance.useStorageEmulator(
      firebaseEmulatorHost,
      9199,
    );
  } else {
    // App Check: livello AGGIUNTIVO (non sostituisce auth/rules/functions),
    // solo monitoring in questa fase; enforcement rinviato e coordinato col
    // backend condiviso. NON sotto emulatori (là non ha senso e ostacolerebbe
    // le call).
    //
    // In try/catch PERCHÉ È MONITORING. Su iOS il provider è App Attest, che
    // richiede una capability sull'App ID: se manca, o se il dispositivo non
    // la supporta, l'attivazione fallisce. Lasciata nuda, quell'eccezione
    // farebbe abortire il bootstrap e manderebbe l'app alla schermata di
    // errore d'avvio — cioè un livello di difesa opzionale impedirebbe di
    // usare l'app. L'ordine di importanza è l'opposto: prima l'app funziona,
    // poi il monitoring. Il guasto resta visibile nel log.
    //
    // E CON UN TEMPO MASSIMO, perché il `catch` protegge da un'eccezione, non
    // da un'attesa. Play Integrity e App Attest parlano con la rete: se la
    // chiamata non torna, `runApp` non viene mai raggiunto e il dispositivo
    // resta sullo splash NATIVO — senza messaggio, senza «Riprova» e senza
    // che il tempo massimo del gate d'avvio possa intervenire, perché quel
    // gate non è ancora stato costruito. È esattamente il guasto che il
    // docstring di questa funzione dichiara di aver risolto, rientrato da una
    // porta diversa. Scaduto il tempo si prosegue senza attestazione: un
    // livello di difesa aggiuntivo in meno vale infinitamente meno di un'app
    // che non parte.
    await attivaAppCheckSenzaBloccare(attivaAppCheck);
  }

  return env;
}

/// Attiva App Check e **non lascia che possa trattenere l'avvio**.
///
/// Estratta perche' sia verificabile da sola: `initializeFirebase` inizializza
/// Firebase per davvero e non gira in un unit test, quindi la rete di sicurezza
/// piu' importante dell'avvio sarebbe rimasta l'unica parte non provata.
///
/// Non rilancia mai: ne' l'eccezione ne' la scadenza. Il chiamante prosegue in
/// ogni caso.
Future<void> attivaAppCheckSenzaBloccare(Future<void> Function() attiva) async {
  try {
    await attiva().timeout(appCheckTimeout);
  } on TimeoutException {
    logBootstrap('App Check oltre il tempo massimo: proseguo senza');
  } catch (e) {
    logBootstrap('App Check non attivato: $e');
  }
}

/// Classifica un errore di avvio in una delle cause mostrabili all'utente.
BootstrapFailure classifyStartupError(Object error) {
  if (error is TimeoutException) return BootstrapFailure.timeout;
  if (error is FirebaseException) {
    switch (error.code) {
      case 'network-request-failed':
      case 'unavailable':
      case 'network-error':
        return BootstrapFailure.network;
    }
  }
  return BootstrapFailure.initialization;
}

String bootstrapFailureMessage(BootstrapFailure failure) => switch (failure) {
  BootstrapFailure.network =>
    'Nessuna connessione a internet.\nControlla la rete e riprova.',
  BootstrapFailure.timeout =>
    'Il caricamento sta impiegando troppo tempo.\nRiprova fra un istante.',
  BootstrapFailure.initialization =>
    'Non è stato possibile avviare l\'app.\nRiprova.',
};

/// Il progetto non ha un'infrastruttura di logging: ci limitiamo alla console,
/// così le build di release restano silenziose.
///
/// Attivo anche in profile mode, perché è lì che si misurano i tempi reali di
/// avvio: una build debug è troppo lenta per essere rappresentativa.
void logBootstrap(String message, [Object? error]) {
  if (kReleaseMode) return;
  debugPrint(
    error == null ? '[bootstrap] $message' : '[bootstrap] $message: $error',
  );
}
