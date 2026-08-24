import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'local_notification_service.dart';

/// Orchestra la ricezione FCM lato foreground e i tap, e fornisce il token.
///
/// Contratto col backend (per evitare il doppio avviso):
/// - le notifiche rivolte all'utente arrivano con blocco `notification` + `data`
///   (i campi per il deep-link);
/// - in FOREGROUND il sistema non le mostra da solo: qui compare UNA local
///   notification (via [LocalNotificationService]);
/// - in BACKGROUND/TERMINATA il sistema mostra il blocco `notification`; noi non
///   ne mostriamo un'altra (vedi push_background_handler);
/// - i messaggi solo-`data` sono silenziosi (aggiornamenti), nessun avviso.
///
/// La navigazione al tap è delegata via [onTapMessage] a chi ha il router
/// (questo servizio non conosce BuildContext).
class PushNotificationService {
  PushNotificationService({
    FirebaseMessaging? messaging,
    required LocalNotificationService local,
  }) : _messaging = messaging ?? FirebaseMessaging.instance,
       _local = local;

  final FirebaseMessaging _messaging;
  final LocalNotificationService _local;

  /// Invocata quando l'utente tocca una notifica (locale in foreground, oppure
  /// di sistema in background/terminata). Riceve i `data` del messaggio.
  void Function(Map<String, dynamic> data)? onTapMessage;

  bool _inizializzato = false;

  Future<void> init() async {
    if (_inizializzato) return;

    _local.onTap = (data) => onTapMessage?.call(data);
    await _local.init();

    // In foreground non deleghiamo la visualizzazione al sistema (eviterebbe il
    // nostro controllo e su iOS causerebbe il doppio avviso): la gestiamo noi.
    await _messaging.setForegroundNotificationPresentationOptions(
      alert: false,
      badge: false,
      sound: false,
    );

    FirebaseMessaging.onMessage.listen(_onForeground);
    FirebaseMessaging.onMessageOpenedApp.listen(_onOpened);

    // App aperta da stato terminato tramite tap sulla notifica.
    final iniziale = await _messaging.getInitialMessage();
    if (iniziale != null) _onOpened(iniziale);

    // La sentinella si alza SOLO a inizializzazione riuscita. Prima stava in
    // cima: se qualcosa più sopra lanciava — ed è quello che faceva
    // `_local.init()` su iOS senza le impostazioni Darwin — un secondo
    // tentativo usciva subito credendo di aver già fatto il lavoro, e il
    // guasto diventava permanente per la vita del processo.
    _inizializzato = true;
  }

  /// Token FCM del dispositivo, o `null` se non c'è nulla da registrare.
  ///
  /// **Su iOS c'è un passaggio in più che su Android non esiste.** FCM non
  /// emette un token finché APNs non gli ha consegnato il proprio: se manca
  /// l'entitlement `aps-environment`, o la rete APNs non risponde, o l'utente
  /// è su simulatore, `getToken()` fallisce con un errore generico che risale
  /// fino all'utente come «Riprova» — un consiglio inutile, perché riprovare
  /// non cambia nulla.
  ///
  /// Qui la causa si distingue: [PushTokenIndisponibile] dice che il
  /// dispositivo non è registrabile ORA e perché, invece di far finta che sia
  /// un guasto passeggero.
  Future<String?> getToken() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      final apns = await _messaging.getAPNSToken();
      if (apns == null) {
        throw const PushTokenIndisponibile(
          'Il dispositivo non ha ancora ricevuto il token APNs di Apple.',
        );
      }
    }
    return _messaging.getToken();
  }

  Stream<String> get onTokenRefresh => _messaging.onTokenRefresh;

  Future<void> deleteToken() => _messaging.deleteToken();

  void _onForeground(RemoteMessage message) {
    final data = _dataOf(message);
    // Verifica del payload: titolo/corpo dal blocco notification, altrimenti dai
    // data. Se non c'è nulla da mostrare, è un messaggio silenzioso: niente
    // avviso (nessun banner vuoto).
    final title =
        message.notification?.title ?? data['title']?.toString() ?? '';
    final body = message.notification?.body ?? data['body']?.toString() ?? '';
    if (title.isEmpty && body.isEmpty) return;
    _local.mostra(title: title, body: body, data: data);
  }

  void _onOpened(RemoteMessage message) {
    onTapMessage?.call(_dataOf(message));
  }

  Map<String, dynamic> _dataOf(RemoteMessage message) {
    try {
      return Map<String, dynamic>.from(message.data);
    } catch (e) {
      debugPrint('FYP notifiche: data messaggio non leggibile: $e');
      return const {};
    }
  }
}

/// Il dispositivo non può essere registrato per le notifiche in questo momento.
///
/// Non è un errore di rete e non è un permesso negato: è la terza causa, che
/// prima si confondeva con le altre due. Su iOS significa quasi sempre che la
/// build non porta l'entitlement `aps-environment`, oppure che è un simulatore.
class PushTokenIndisponibile implements Exception {
  const PushTokenIndisponibile(this.motivo);

  final String motivo;

  @override
  String toString() => 'PushTokenIndisponibile: $motivo';
}
