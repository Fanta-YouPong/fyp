import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/services/auth_service.dart';

class _PhotoReference implements Reference {
  _PhotoReference([this.errorCode]);

  final String? errorCode;

  @override
  Future<void> delete() async {
    if (errorCode case final code?) {
      throw FirebaseException(plugin: 'firebase_storage', code: code);
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const url = 'https://example.test/photo.jpg';

  test('un errore Storage conserva il riferimento al file', () async {
    final profile = FakeFirebaseFirestore().collection('users').doc('u1');
    await profile.set({'profileImageUrl': url});

    await expectLater(
      AuthService.eliminaFotoDaStorageEProfilo(
        _PhotoReference('unauthorized'),
        profile,
      ),
      throwsA(
        isA<FirebaseException>().having(
          (error) => error.code,
          'code',
          'unauthorized',
        ),
      ),
    );
    expect((await profile.get()).data()?['profileImageUrl'], url);
  });

  for (final code in [null, 'object-not-found']) {
    test('rimuove il riferimento quando il file è assente ($code)', () async {
      final profile = FakeFirebaseFirestore().collection('users').doc('u1');
      await profile.set({'profileImageUrl': url});

      await AuthService.eliminaFotoDaStorageEProfilo(
        _PhotoReference(code),
        profile,
      );

      expect(
        (await profile.get()).data()?.containsKey('profileImageUrl'),
        false,
      );
    });
  }
}
