import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/utils/error_messages.dart';

void main() {
  group('friendlyError', () {
    test('toglie il prefisso "Exception: "', () {
      expect(
        friendlyError(Exception('Server non raggiungibile.')),
        'Server non raggiungibile.',
      );
    });

    test('lascia intatti i messaggi già leggibili', () {
      expect(
        friendlyError('Credenziali non valide.'),
        'Credenziali non valide.',
      );
    });

    test('neutralizza i dump tecnici firebase', () {
      expect(
        friendlyError('[cloud_firestore/permission-denied] Missing rights'),
        'Si è verificato un errore. Controlla la connessione e riprova.',
      );
    });

    test('neutralizza i messaggi chilometrici', () {
      final lungo = 'x' * 300;
      expect(
        friendlyError(lungo),
        'Si è verificato un errore. Controlla la connessione e riprova.',
      );
    });
  });
}
