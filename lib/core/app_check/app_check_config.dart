import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';

/// Chiave del sito reCAPTCHA Enterprise per App Check sul WEB.
///
/// È una chiave PUBBLICA (viaggia nel client), NON un segreto — ma NON è
/// hardcodata: si passa al build con
///   --dart-define=APP_CHECK_RECAPTCHA_SITE_KEY=LA_CHIAVE (dalla Console)
/// Vuota di default: in sviluppo si usa il provider di debug.
const String kAppCheckRecaptchaSiteKey = String.fromEnvironment(
  'APP_CHECK_RECAPTCHA_SITE_KEY',
  defaultValue: '',
);

/// Piano PURO dei provider App Check, deciso da ambiente e presenza di chiave.
/// Isolato per essere testabile senza il plugin.
@immutable
class AppCheckPlan {
  const AppCheckPlan({required this.useDebug, required this.webKeyMancante});

  /// Provider di DEBUG (sviluppo): i token vengono stampati e vanno registrati
  /// in Firebase Console. Nessun token committato.
  final bool useDebug;

  /// Release su web SENZA site key: App Check web non è attivabile (non si
  /// inventa una chiave). Su Android/iOS è irrilevante.
  final bool webKeyMancante;
}

/// Decisione pura: in debug → provider di debug; in release → provider reali,
/// segnalando se manca la chiave web.
AppCheckPlan appCheckPlanFor({
  required bool isDebug,
  required String webSiteKey,
}) {
  if (isDebug) {
    return const AppCheckPlan(useDebug: true, webKeyMancante: false);
  }
  return AppCheckPlan(useDebug: false, webKeyMancante: webSiteKey.isEmpty);
}

/// Attiva App Check per il MONITORING (livello AGGIUNTIVO: non sostituisce
/// Auth/Custom Claims/Security Rules/Cloud Functions).
///
/// I token fluiscono così che la Console mostri le metriche; l'ENFORCEMENT è un
/// passo separato coordinato col backend condiviso (gestfyp), MAI in produzione
/// in questa fase. Da NON chiamare sotto emulatori.
///
/// - Debug: provider di debug (token da registrare in Console).
/// - Release: Play Integrity (Android), App Attest (iOS), reCAPTCHA Enterprise
///   (web, chiave da dart-define). Senza chiave, su web NON si attiva.
Future<void> activateAppCheck({
  bool isDebug = kDebugMode,
  bool isWeb = kIsWeb,
  String webSiteKey = kAppCheckRecaptchaSiteKey,
}) async {
  final plan = appCheckPlanFor(isDebug: isDebug, webSiteKey: webSiteKey);

  if (plan.useDebug) {
    await FirebaseAppCheck.instance.activate(
      providerWeb: ReCaptchaV3Provider(
        webSiteKey.isEmpty ? 'debug' : webSiteKey,
      ),
      providerAndroid: const AndroidDebugProvider(),
      providerApple: const AppleDebugProvider(),
    );
    return;
  }

  if (isWeb && plan.webKeyMancante) {
    debugPrint(
      'App Check web non attivato: manca '
      'APP_CHECK_RECAPTCHA_SITE_KEY (build con --dart-define).',
    );
    return;
  }

  await FirebaseAppCheck.instance.activate(
    providerWeb: ReCaptchaEnterpriseProvider(webSiteKey),
    providerAndroid: const AndroidPlayIntegrityProvider(),
    providerApple: const AppleAppAttestProvider(),
  );
}
