import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/features/notifications/services/device_id_provider.dart';
import 'package:fyp/features/notifications/services/device_registration_service.dart';
import 'package:fyp/features/notifications/services/notification_permission_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Il device fantasma nasceva da `set(..., merge: true)` in `disattiva` e
/// `aggiornaAbilitazione`: creava il documento anche quando non esisteva.
/// Questi test difendono la regola "non creare mai un device disattivandolo".
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const uid = 'utente-1';

  late FakeFirebaseFirestore firestore;
  late DeviceRegistrationService service;
  late String deviceId;

  CollectionReference<Map<String, dynamic>> devices() =>
      firestore.collection('users').doc(uid).collection('devices');

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final provider = DeviceIdProvider(prefs: prefs, random: Random(1));
    deviceId = await provider.get();
    firestore = FakeFirebaseFirestore();
    service = DeviceRegistrationService(
      firestore: firestore,
      deviceIdProvider: provider,
    );
  });

  /// Il fake deve riprodurre la semantica reale di Firestore, altrimenti i
  /// test sotto non proverebbero nulla: `update()` su un documento assente
  /// fallisce con `not-found`, mentre `set(merge: true)` lo creerebbe.
  test('presupposto: update() su documento assente fallisce con not-found', () {
    expect(
      () => devices().doc(deviceId).update({'active': false}),
      throwsA(
        isA<FirebaseException>().having((e) => e.code, 'code', 'not-found'),
      ),
    );
  });

  test('disattiva porta active a false conservando gli altri campi', () async {
    await service.registra(
      uid: uid,
      token: 'token-abc',
      permission: NotificationPermission.concesso,
      notificationsEnabled: true,
    );
    final creato = await devices().doc(deviceId).get();
    final createdAt = creato.data()!['createdAt'];

    await service.disattiva(uid);

    final dopo = (await devices().doc(deviceId).get()).data()!;
    expect(dopo['active'], isFalse);
    expect(dopo['fcmToken'], 'token-abc');
    expect(dopo['platform'], isNotNull);
    expect(dopo['createdAt'], createdAt, reason: 'createdAt non va riscritto');
  });

  test(
    'disattiva NON crea il device se non esiste (niente fantasmi)',
    () async {
      expect((await devices().get()).docs, isEmpty);

      await service.disattiva(uid);

      expect(
        (await devices().get()).docs,
        isEmpty,
        reason: 'un logout senza device registrato non deve creare documenti',
      );
    },
  );

  test('aggiornaAbilitazione NON crea il device se non esiste', () async {
    // Percorso reale: toggle OFF quando il permesso è negato, quindi
    // `registraDevice` esce prima di scrivere e non esiste alcun documento.
    await service.aggiornaAbilitazione(uid: uid, notificationsEnabled: false);

    expect((await devices().get()).docs, isEmpty);
  });

  test('aggiornaAbilitazione aggiorna il device esistente', () async {
    await service.registra(
      uid: uid,
      token: 'token-abc',
      permission: NotificationPermission.concesso,
      notificationsEnabled: true,
    );

    await service.aggiornaAbilitazione(uid: uid, notificationsEnabled: false);

    final dopo = (await devices().doc(deviceId).get()).data()!;
    expect(dopo['notificationsEnabled'], isFalse);
    expect(
      dopo['fcmToken'],
      'token-abc',
      reason: 'il token resta per il riuso',
    );
    expect(dopo['active'], isTrue, reason: 'il toggle non disattiva il device');
  });

  test('un errore inatteso in disattiva NON viene inghiottito qui', () async {
    // La disattivazione è best-effort, ma il "best-effort" è responsabilità di
    // AuthService.signOut (try/catch attorno a onBeforeSignOut): il servizio
    // deve propagare gli errori veri, altrimenti un permission-denied
    // resterebbe invisibile. Solo `not-found` è un esito atteso.
    final rotto = DeviceRegistrationService(
      firestore: firestore,
      deviceIdProvider: _DeviceIdProviderRotto(),
    );

    expect(rotto.disattiva(uid), throwsA(isA<StateError>()));
  });

  test('registra resta idempotente e non regredisce', () async {
    await service.registra(
      uid: uid,
      token: 'token-1',
      permission: NotificationPermission.concesso,
      notificationsEnabled: true,
    );
    final primo = (await devices().doc(deviceId).get()).data()!['createdAt'];

    await service.registra(
      uid: uid,
      token: 'token-2',
      permission: NotificationPermission.concesso,
      notificationsEnabled: true,
    );

    final dopo = (await devices().doc(deviceId).get()).data()!;
    expect((await devices().get()).docs, hasLength(1));
    expect(dopo['fcmToken'], 'token-2');
    expect(dopo['active'], isTrue);
    expect(dopo['createdAt'], primo, reason: 'createdAt solo alla prima volta');
  });
}

/// Simula un guasto a monte della scrittura (es. storage locale inaccessibile).
class _DeviceIdProviderRotto extends DeviceIdProvider {
  @override
  Future<String> get() async => throw StateError('deviceId non disponibile');
}
