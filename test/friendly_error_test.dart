import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/utils/error_messages.dart';

/// #50, punto 7 — errori Firebase che arrivavano grezzi all'utente.
///
/// `AuthService` traduce i codici che conosce e per gli altri rilancia
/// «Errore Firebase (codice): messaggio». `friendlyError` doveva essere la
/// rete di sicurezza, ma cercava `firebase` in minuscolo: la frase con la F
/// maiuscola passava intatta, e chi sbagliava la password troppe volte leggeva
/// «Errore Firebase (too-many-requests): We have blocked all requests…».
const _fallback =
    'Si è verificato un errore. Controlla la connessione e riprova.';

void main() {
  group('friendlyError', () {
    test('«Errore Firebase (…)» non arriva grezzo, qualunque maiuscola', () {
      const grezzo =
          'Errore Firebase (too-many-requests): We have blocked all requests '
          'from this device due to unusual activity.';

      expect(friendlyError(Exception(grezzo)), _fallback);
      expect(friendlyError(grezzo), _fallback);
    });

    test('un messaggio gia\' leggibile resta com\'e\'', () {
      expect(
        friendlyError(Exception('Formato email non valido.')),
        'Formato email non valido.',
      );
    });
  });

  group('i codici di accesso che prima finivano nel ramo default', () {
    // `_handleAuthException` e' privato e `AuthService` usa
    // `FirebaseAuth.instance`: si verifica il sorgente, come per i codici
    // della politica di password in activation/password_setup_test.dart.
    final sorgente = File(
      'lib/core/services/auth_service.dart',
    ).readAsStringSync();

    for (final codice in [
      'too-many-requests',
      'user-disabled',
      'operation-not-allowed',
    ]) {
      test('$codice ha un messaggio suo', () {
        expect(sorgente.contains("case '$codice':"), isTrue, reason: codice);
      });
    }
  });
}
