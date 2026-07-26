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
  ///
  /// Se il device non è mai stato registrato non crea nulla: vedi [_aggiorna].
  Future<void> aggiornaAbilitazione({
    required String uid,
    required bool notificationsEnabled,
  }) async {
    await _aggiorna(uid, {'notificationsEnabled': notificationsEnabled});
  }

  /// Disassocia il device al logout: `active=false` così il backend smette di
  /// inviargli push del vecchio account. Non cancella il token (riuso futuro).
  ///
  /// Se il device non è mai stato registrato non crea nulla: vedi [_aggiorna].
  Future<void> disattiva(String uid) async {
    await _aggiorna(uid, {'active': false});
  }

  /// Aggiorna il documento del device SOLO se esiste già.
  ///
  /// Qui serve `update()`, non `set(merge: true)`: quest'ultimo CREA il
  /// documento quando manca, e al logout di un utente che non ha mai
  /// registrato il device (permesso negato, oppure toggle mai attivato)
  /// lasciava un device fantasma con il solo `active:false`, senza
  /// `fcmToken`/`platform`/`createdAt`. `update()` fallisce invece di creare.
  ///
  /// `not-found` è quindi l'esito atteso e non un errore: nessun documento da
  /// aggiornare significa che non c'è nulla da disattivare.
  Future<void> _aggiorna(String uid, Map<String, Object?> campi) async {
    final deviceId = await _deviceIdProvider.get();
    try {
      await _doc(
        uid,
        deviceId,
      ).update({...campi, 'updatedAt': FieldValue.serverTimestamp()});
    } on FirebaseException catch (e) {
      if (e.code == 'not-found') return;
      rethrow;
    }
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
