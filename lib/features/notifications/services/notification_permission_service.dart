import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stato del permesso di sistema, con la granularità che serve alla UI per
/// distinguere i casi (il toggle in-app NON può revocare il permesso di
/// sistema, quindi deve raccontare la verità del sistema operativo).
enum NotificationPermission {
  /// Mai richiesto: si può mostrare la spiegazione contestuale e chiedere.
  nonRichiesto,

  /// Concesso: si può registrare il device.
  concesso,

  /// Provvisorio (iOS): consegna silenziosa. Trattato come concesso-debole.
  provvisorio,

  /// Negato ma ancora richiedibile.
  negato,

  /// Negato in modo definitivo: il prompt non ricompare, l'unica via sono le
  /// impostazioni di sistema.
  negatoDefinitivo,
}

/// Gestisce esclusivamente il permesso notifiche di sistema. Nessuna logica
/// FCM/token/UI qui.
class NotificationPermissionService {
  NotificationPermissionService({
    FirebaseMessaging? messaging,
    SharedPreferences? prefs,
  }) : _messaging = messaging ?? FirebaseMessaging.instance,
       _prefsOverride = prefs;

  static const _channel = MethodChannel('fyp/notifications');
  static const _richiestoKey = 'fyp.notifications.permessoRichiesto';

  final FirebaseMessaging _messaging;
  final SharedPreferences? _prefsOverride;

  Future<SharedPreferences> get _prefs async =>
      _prefsOverride ?? await SharedPreferences.getInstance();

  /// Stato corrente. Android non espone nativamente "non richiesto" via questa
  /// API, quindi lo deduciamo da un flag locale: finché non abbiamo mai chiesto,
  /// consideriamo lo stato come [nonRichiesto] (così mostriamo la spiegazione e
  /// possiamo lanciare il prompt), evitando di scambiare per "negato" un
  /// permesso semplicemente mai concesso.
  Future<NotificationPermission> current() async {
    final settings = await _messaging.getNotificationSettings();
    final giaRichiesto = (await _prefs).getBool(_richiestoKey) ?? false;
    return _map(settings.authorizationStatus, giaRichiesto);
  }

  /// Richiede il permesso nativo. Segna che è stato richiesto, così una
  /// successiva negazione viene riconosciuta come definitiva (su Android il
  /// prompt non si ripete). Non va invocato all'avvio: solo su azione utente.
  Future<NotificationPermission> request() async {
    final settings = await _messaging.requestPermission();
    await (await _prefs).setBool(_richiestoKey, true);
    return _map(settings.authorizationStatus, true);
  }

  /// Apre le impostazioni notifiche di sistema dell'app (per il caso negato
  /// definitivo). Non forziamo mai questa apertura: la offriamo come azione.
  Future<bool> openSystemSettings() async {
    try {
      final ok = await _channel.invokeMethod<bool>('openNotificationSettings');
      return ok ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  NotificationPermission _map(AuthorizationStatus status, bool giaRichiesto) {
    switch (status) {
      case AuthorizationStatus.authorized:
        return NotificationPermission.concesso;
      case AuthorizationStatus.provisional:
        return NotificationPermission.provvisorio;
      case AuthorizationStatus.notDetermined:
        return NotificationPermission.nonRichiesto;
      case AuthorizationStatus.denied:
        // Prima di aver chiesto, un "denied" Android significa solo "non ancora
        // concesso": lo trattiamo come non richiesto. Dopo la richiesta, un
        // denied è definitivo (il prompt non ricompare).
        return giaRichiesto
            ? NotificationPermission.negatoDefinitivo
            : NotificationPermission.nonRichiesto;
    }
  }
}
