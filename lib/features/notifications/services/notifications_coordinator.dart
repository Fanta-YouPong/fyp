import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';

import 'device_registration_service.dart';
import 'local_notification_service.dart';
import 'notification_permission_service.dart';
import 'push_notification_service.dart';

/// Colla di livello app fra i servizi notifiche: inizializza il push, registra
/// il device quando le notifiche sono attive, ri-registra al refresh del token,
/// disattiva il device al logout. NON contiene UI né conosce il router: la
/// navigazione al tap è delegata via [onTapMessage] (impostata da chi ha il
/// router, vedi main.dart / NotificationNavigationService).
///
/// Volutamente un coordinatore sottile: la logica specifica sta nei singoli
/// servizi, qui c'è solo l'orchestrazione.
class NotificationsCoordinator {
  NotificationsCoordinator({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    PushNotificationService? push,
    DeviceRegistrationService? deviceRegistration,
    NotificationPermissionService? permission,
    LocalNotificationService? local,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _firestore = firestore ?? FirebaseFirestore.instance,
       _local = local ?? LocalNotificationService(),
       _permission = permission ?? NotificationPermissionService() {
    _push = push ?? PushNotificationService(local: _local);
    _deviceRegistration = deviceRegistration ?? DeviceRegistrationService();
  }

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final LocalNotificationService _local;
  final NotificationPermissionService _permission;
  late final PushNotificationService _push;
  late final DeviceRegistrationService _deviceRegistration;

  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<User?>? _authSub;
  String? _ultimoUidRegistrato;

  /// Impostata da chi ha il router: riceve i `data` del messaggio toccato.
  set onTapMessage(void Function(Map<String, dynamic> data) handler) =>
      _push.onTapMessage = handler;

  NotificationPermissionService get permission => _permission;

  /// Inizializza la ricezione (foreground display + tap). Da chiamare una volta
  /// all'avvio. Non richiede permessi né registra token.
  Future<void> init() async {
    await _push.init();
    _tokenRefreshSub ??= _push.onTokenRefresh.listen(_onTokenRefresh);
    // Ri-registra il device a ogni login SE le notifiche sono già abilitate per
    // l'utente (es. rientro dopo un logout): copre il requisito di ripristino
    // multi-device senza far ricomparire il prompt.
    _authSub ??= _auth.authStateChanges().listen(_onAuthChanged);
  }

  /// Registra il device corrente per l'utente [uid], se il permesso lo consente.
  /// Idempotente: chiamabile all'avvio (se già abilitato) e all'attivazione del
  /// toggle.
  Future<void> registraDevice(String uid) async {
    final perm = await _permission.current();
    if (perm != NotificationPermission.concesso &&
        perm != NotificationPermission.provvisorio) {
      return;
    }
    final token = await _push.getToken();
    if (token == null) return;
    await _deviceRegistration.registra(
      uid: uid,
      token: token,
      permission: perm,
      notificationsEnabled: true,
    );
  }

  /// Marca il device come non abilitato (toggle OFF) senza cancellare il token.
  Future<void> disabilitaDevice(String uid) => _deviceRegistration
      .aggiornaAbilitazione(uid: uid, notificationsEnabled: false);

  /// Disattiva il device al logout. Best-effort: gli errori NON devono bloccare
  /// il logout (la gestione dell'ordine è in AuthService.signOut).
  Future<void> disattivaDeviceAlLogout(String uid) =>
      _deviceRegistration.disattiva(uid);

  void _onTokenRefresh(String token) {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    // Al refresh ri-registriamo solo se le notifiche sono già attive per questo
    // device: registraDevice ricontrolla il permesso.
    registraDevice(uid).catchError((Object e) {
      debugPrint('FYP notifiche: ri-registrazione al refresh fallita: $e');
    });
  }

  Future<void> _onAuthChanged(User? user) async {
    if (user == null) {
      _ultimoUidRegistrato = null;
      return;
    }
    // Evita doppioni: un solo tentativo di auto-registrazione per login.
    if (_ultimoUidRegistrato == user.uid) return;
    _ultimoUidRegistrato = user.uid;
    try {
      final doc = await _firestore.collection('users').doc(user.uid).get();
      final abilitato = doc.data()?['notificationsEnabled'] == true;
      if (abilitato) await registraDevice(user.uid);
    } catch (e) {
      debugPrint('FYP notifiche: auto-registrazione al login fallita: $e');
    }
  }

  void dispose() {
    _tokenRefreshSub?.cancel();
    _authSub?.cancel();
  }
}

/// Espone il [NotificationsCoordinator] all'albero dei widget (stesso stile di
/// AuthServiceScope), così il toggle nel Profilo lo raggiunge senza singleton.
class NotificationsScope extends InheritedWidget {
  const NotificationsScope({
    super.key,
    required this.coordinator,
    required super.child,
  });

  final NotificationsCoordinator coordinator;

  static NotificationsCoordinator of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<NotificationsScope>();
    assert(scope != null, 'NotificationsScope non trovato nel widget tree');
    return scope!.coordinator;
  }

  @override
  bool updateShouldNotify(NotificationsScope oldWidget) =>
      coordinator != oldWidget.coordinator;
}
