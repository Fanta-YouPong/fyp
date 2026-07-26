// I tipi Firestore sono `sealed` per impedire di estenderli nel codice di
// PRODUZIONE, dove un aggiornamento del package romperebbe le sottoclassi.
// Qui servono tre gusci di test per far fallire una `update()`, cosa che
// `fake_cloud_firestore` non sa fare: la soppressione è limitata a questo file
// e non tocca `lib/`. È l'unica del repo; se un domani il fake supportasse
// l'iniezione di guasti, va rimossa.
// ignore_for_file: subtype_of_sealed_class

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

  test('un permission-denied dalla scrittura viene ri-propagato', () async {
    // La disattivazione è best-effort, ma il "best-effort" è responsabilità di
    // AuthService.signOut (try/catch + timeout attorno a onBeforeSignOut): il
    // servizio deve propagare gli errori veri, altrimenti un permission-denied
    // resterebbe invisibile. Solo `not-found` è un esito atteso.
    //
    // Serve un fake che faccia fallire la `update()` stessa: iniettare un
    // errore nel DeviceIdProvider non proverebbe nulla, perché quella chiamata
    // avviene PRIMA del try/catch e non tocca il ramo di rethrow.
    final servizio = DeviceRegistrationService(
      firestore: _FirestoreCheFallisce('permission-denied'),
      deviceIdProvider: DeviceIdProvider(
        prefs: await SharedPreferences.getInstance(),
        random: Random(1),
      ),
    );

    await expectLater(
      servizio.disattiva(uid),
      throwsA(
        isA<FirebaseException>().having(
          (e) => e.code,
          'code',
          'permission-denied',
        ),
      ),
    );
  });

  test('un not-found dalla scrittura viene invece assorbito', () async {
    // Controprova del test precedente: stesso percorso, codice diverso.
    final servizio = DeviceRegistrationService(
      firestore: _FirestoreCheFallisce('not-found'),
      deviceIdProvider: DeviceIdProvider(
        prefs: await SharedPreferences.getInstance(),
        random: Random(1),
      ),
    );

    await servizio.disattiva(uid); // non deve lanciare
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

/// Firestore che fa fallire ogni `update()` con il codice richiesto.
///
/// `fake_cloud_firestore` non sa iniettare guasti, e questi tre gusci sono il
/// minimo per raggiungere il ramo di gestione errori di `_aggiorna`: il
/// percorso reale è `collection('users').doc(uid).collection('devices')
/// .doc(deviceId).update(...)`.
class _FirestoreCheFallisce implements FirebaseFirestore {
  _FirestoreCheFallisce(this.codice);

  final String codice;

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _CollezioneCheFallisce(codice);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _CollezioneCheFallisce
    implements CollectionReference<Map<String, dynamic>> {
  _CollezioneCheFallisce(this.codice);

  final String codice;

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) =>
      _DocumentoCheFallisce(codice);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DocumentoCheFallisce implements DocumentReference<Map<String, dynamic>> {
  _DocumentoCheFallisce(this.codice);

  final String codice;

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _CollezioneCheFallisce(codice);

  @override
  Future<void> update(Map<Object, Object?> data) async {
    throw FirebaseException(plugin: 'cloud_firestore', code: codice);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
