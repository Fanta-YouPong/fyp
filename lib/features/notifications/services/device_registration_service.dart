import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'device_id_provider.dart';
import 'notification_permission_service.dart';

/// Registra e aggiorna il documento dispositivo `users/{uid}/devices/{deviceId}`.
///
/// Un utente può avere più dispositivi: il token da solo non basterebbe come
/// chiave (cambia), quindi la chiave è il [DeviceIdProvider] stabile. Il push
/// va poi a tutti i device attivi; la notifica interna è UNA per utente (la
/// scrive il backend).
class DeviceRegistrationService {
  DeviceRegistrationService({
    FirebaseFirestore? firestore,
    DeviceIdProvider? deviceIdProvider,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _deviceIdProvider = deviceIdProvider ?? DeviceIdProvider();

  final FirebaseFirestore _firestore;
  final DeviceIdProvider _deviceIdProvider;

  DocumentReference<Map<String, dynamic>> _doc(String uid, String deviceId) =>
      _firestore
          .collection('users')
          .doc(uid)
          .collection('devices')
          .doc(deviceId);

  /// Registra (o aggiorna) il device corrente. `createdAt` viene scritto solo
  /// alla prima registrazione, il resto a ogni chiamata.
  Future<void> registra({
    required String uid,
    required String token,
    required NotificationPermission permission,
    required bool notificationsEnabled,
  }) async {
    final deviceId = await _deviceIdProvider.get();
    final ref = _doc(uid, deviceId);
    final esiste = (await ref.get()).exists;

    await ref.set({
      'fcmToken': token,
      'platform': defaultTargetPlatform.name,
      'appVersion': await _appVersion(),
      'notificationsEnabled': notificationsEnabled,
      'permissionStatus': permission.name,
      'active': true,
      if (!esiste) 'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'lastActiveAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Aggiorna solo lo stato "abilitato" del device (toggle OFF senza cancellare
  /// il token, per una futura riattivazione).
  Future<void> aggiornaAbilitazione({
    required String uid,
    required bool notificationsEnabled,
  }) async {
    final deviceId = await _deviceIdProvider.get();
    await _doc(uid, deviceId).set({
      'notificationsEnabled': notificationsEnabled,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Disassocia il device al logout: `active=false` così il backend smette di
  /// inviargli push del vecchio account. Non cancella il token (riuso futuro).
  Future<void> disattiva(String uid) async {
    final deviceId = await _deviceIdProvider.get();
    await _doc(uid, deviceId).set({
      'active': false,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<String> _appVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return '${info.version}+${info.buildNumber}';
    } catch (_) {
      return 'sconosciuta';
    }
  }
}
