import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../../core/constants/backend.dart';
import '../../../core/constants/environment.dart';
import '../../../firebase_options.dart';
import '../../../firebase_options_beta.dart' as beta;

/// Handler dei messaggi FCM quando l'app è in background o terminata.
///
/// Gira in un ISOLATE separato: deve essere top-level, marcato
/// `@pragma('vm:entry-point')`, e NON può toccare BuildContext, BLoC, router o
/// servizi UI (non esistono in questo isolate).
///
/// Inizializza Firebase con le opzioni del flavor corretto usando `kFypEnv`
/// (costante di compile-time da `--dart-define`), NON il packageName a runtime:
/// leggere il packageName richiederebbe un platform channel, fragile in un
/// isolate appena avviato. La beta è compilata con `FYP_ENV=beta`, quindi la
/// costante è affidabile qui.
///
/// Deliberatamente NON mostra notifiche: i messaggi che portano un blocco
/// `notification` sono già visualizzati dal sistema (mostrarne un'altra sarebbe
/// il doppio avviso). I messaggi data-only in background sono silenziosi per
/// scelta di prodotto. La notifica interna è scritta dal backend, non da qui.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp(
      options: kFypEnv == kEnvBeta
          ? beta.DefaultFirebaseOptions.currentPlatform
          : DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    // Un errore qui non deve propagarsi: l'app non è viva, non c'è UI da
    // avvisare. Il sistema ha comunque già mostrato la notifica se presente.
    debugPrint('FYP notifiche (bg): init fallita: $e');
  }
}
