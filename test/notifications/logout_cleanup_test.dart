import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/services/auth_service.dart';

/// Il logout non deve MAI restare appeso alla pulizia pre-logout.
///
/// Osservato su device (OnePlus Nord, 2026-07-26): con la sessione Firebase
/// scaduta (`INVALID_REFRESH_TOKEN`) il comando Logout non reagiva. La
/// scrittura Firestore dentro l'hook non si risolve finché il server non la
/// conferma, quindi la Future restava pendente: il try/catch intercettava gli
/// errori, ma non il blocco.
void main() {
  test('un hook che non risponde non impedisce il logout', () async {
    final completer = Completer<void>();
    addTearDown(() {
      if (!completer.isCompleted) completer.complete();
    });

    await AuthService.eseguiPuliziaPreLogout(
      (_) => completer.future, // non si completa mai
      'utente-1',
      timeout: const Duration(milliseconds: 50),
    ).timeout(
      const Duration(seconds: 2),
      onTimeout: () => fail('il logout è rimasto bloccato sulla pulizia'),
    );
  });

  test('un hook che fallisce non impedisce il logout', () async {
    await AuthService.eseguiPuliziaPreLogout(
      (_) => Future.error(StateError('permission-denied')),
      'utente-1',
    );
  });

  test('un hook che riesce viene atteso e riceve lo uid', () async {
    String? visto;
    await AuthService.eseguiPuliziaPreLogout((uid) async {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      visto = uid;
    }, 'utente-1');

    expect(
      visto,
      'utente-1',
      reason: 'il caso normale deve comunque completare la pulizia',
    );
  });
}
