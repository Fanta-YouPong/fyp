import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import '../../core/constants/backend.dart';
import '../../firebase_options.dart';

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
Future<void> initializeFirebase() async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  if (!useFirebaseEmulators) return;

  await FirebaseAuth.instance.useAuthEmulator(firebaseEmulatorHost, 9099);
  FirebaseFirestore.instance.useFirestoreEmulator(firebaseEmulatorHost, 8080);
  FirebaseFunctions.instanceFor(
    region: kFunctionsRegion,
  ).useFunctionsEmulator(firebaseEmulatorHost, 5001);
  await FirebaseStorage.instance.useStorageEmulator(firebaseEmulatorHost, 9199);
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
