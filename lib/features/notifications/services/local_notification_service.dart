import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Mostra le notifiche locali. È l'UNICO canale di visualizzazione in
/// foreground: quando un messaggio FCM arriva con l'app aperta il sistema non
/// mostra nulla da solo, quindi qui compare esattamente una notifica, senza
/// affiancarle snackbar/banner/dialog per lo stesso evento.
///
/// In background/terminata NON usiamo questo servizio: i messaggi che portano
/// un blocco `notification` sono mostrati dal sistema (evita il doppio avviso).
class LocalNotificationService {
  LocalNotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  /// Deve combaciare con `default_notification_channel_id` nel manifest.
  static const channelId = 'fyp_generale';
  static const _channelName = 'Notifiche FantaYouPong';
  static const _channelDescription =
      'Mercato, formazione, punteggi, classifica e comunicazioni della lega.';

  /// Invocata al tap su una notifica locale, con i `data` del messaggio.
  void Function(Map<String, dynamic> data)? onTap;

  bool _inizializzato = false;

  Future<void> init() async {
    if (_inizializzato) return;

    const androidInit = AndroidInitializationSettings('ic_stat_notify');
    const initSettings = InitializationSettings(android: androidInit);

    await _plugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onResponse,
    );

    // Canale creato esplicitamente (richiesto Android 8+): stessa id del
    // manifest, così foreground e background usano lo stesso canale.
    const channel = AndroidNotificationChannel(
      channelId,
      _channelName,
      description: _channelDescription,
      importance: Importance.high,
    );
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(channel);

    _inizializzato = true;
  }

  /// Mostra una notifica in foreground. Il [data] viene serializzato nel payload
  /// per poter navigare al tap.
  Future<void> mostra({
    required String title,
    required String body,
    required Map<String, dynamic> data,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      icon: 'ic_stat_notify',
    );
    // id deterministico dall'id notifica se presente (evita che due consegne
    // dello stesso evento impilino due heads-up); altrimenti dal timestamp.
    final id =
        (data['id']?.toString().hashCode ??
            DateTime.now().millisecondsSinceEpoch) &
        0x7fffffff;
    await _plugin.show(
      id,
      title,
      body,
      const NotificationDetails(android: androidDetails),
      payload: jsonEncode(data),
    );
  }

  void _onResponse(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map) {
        onTap?.call(Map<String, dynamic>.from(decoded));
      }
    } catch (e) {
      // Payload non valido: non navighiamo, non crashiamo.
      debugPrint('FYP notifiche: payload local notification non valido: $e');
    }
  }
}
