import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import '../constants/environment.dart';

/// Se Crashlytics raccoglie in questa esecuzione. PURA.
///
/// ── LA DECISIONE ────────────────────────────────────────────────────────────
///
/// Il 2026-09-07 il titolare ha deciso di accendere Crashlytics **anche in
/// produzione** (decisione 6, issue #49; registrata in
/// `docs/release/crashlytics-produzione.md`). Fino a qui si attivava solo
/// nel flavor beta: un crash nell'app che gli iscritti usano davvero non
/// lasciava traccia da nessuna parte.
///
/// ── LE TRE ESCLUSIONI ───────────────────────────────────────────────────────
///
///   web     il plugin non lo supporta;
///   debug   `flutter run` sul telefono di chi sviluppa: ogni errore voluto o
///           a metà lavoro finirebbe mescolato ai crash veri, e in un progetto
///           di produzione. Profile e release invece raccolgono, perché sono
///           ciò che arriva a tester e utenti;
///   env     solo i due ambienti noti. Un valore imprevisto non raccoglie:
///           la guardia d'ambiente lo avrebbe già fermato, ma qui non si
///           presume.
bool crashlyticsDaAttivare({
  required String env,
  required bool web,
  required bool debug,
}) {
  if (web || debug) return false;
  return env == kEnvBeta || env == kEnvProd;
}

/// Accende (o spegne esplicitamente) Crashlytics e installa i due handler
/// globali degli errori.
///
/// ── PERCHE' ANCHE LO SPEGNIMENTO ESPLICITO ──────────────────────────────────
///
/// Il manifest Android e l'`Info.plist` tengono la raccolta spenta di default,
/// e resta cosi': e' il codice a decidere. Ma `setCrashlyticsCollectionEnabled`
/// e' PERSISTENTE sul dispositivo. Chi installa una build profile (che
/// raccoglie) e poi lancia `flutter run` in debug sullo stesso telefono si
/// ritroverebbe la raccolta accesa ereditata. Quindi nei casi esclusi si
/// spegne, invece di non toccare niente.
///
/// ── I DUE HANDLER ───────────────────────────────────────────────────────────
///
///   `FlutterError.onError`              gli errori del framework: build,
///                                       layout, gesture;
///   `PlatformDispatcher.instance.onError`  tutto il resto che nessuno ha
///                                       intercettato, compresi i `Future`
///                                       falliti senza `catch`.
///
/// Senza il secondo, un'eccezione in una callback asincrona non arriva a
/// Crashlytics: e' la parte che si perde piu' spesso.
///
/// [crashlytics] e' iniettabile solo per le prove.
Future<void> configuraCrashReporting({
  required String env,
  bool web = kIsWeb,
  bool debug = kDebugMode,
  FirebaseCrashlytics? crashlytics,
}) async {
  if (web) return;
  final istanza = crashlytics ?? FirebaseCrashlytics.instance;
  final attiva = crashlyticsDaAttivare(env: env, web: web, debug: debug);
  await istanza.setCrashlyticsCollectionEnabled(attiva);
  if (!attiva) return;

  FlutterError.onError = istanza.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (error, stack) {
    istanza.recordError(error, stack, fatal: true);
    return true;
  };
}
