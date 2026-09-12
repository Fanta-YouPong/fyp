// I REQUISITI DELLA PASSWORD: una lista sola, e chi la usa non puo' divergere.
//
// La regola viveva in una frase (`kRequisitiPasswordTesto`) che nessuno
// verificava: il campo prometteva «almeno 6 caratteri» mentre il server ne
// pretendeva 8 con una maiuscola, e se ne accorse un utente. Ora la frase,
// l'elenco spuntabile e il controllo prima della rete leggono la STESSA lista,
// e queste prove fissano che continuino a farlo.

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/services/auth_service.dart';

void main() {
  group('kRequisitiPassword', () {
    test('ogni requisito e’ verificabile da solo', () {
      final etichette = kRequisitiPassword.map((r) => r.etichetta).toList();
      expect(etichette, hasLength(4));
      expect(etichette.toSet(), hasLength(4), reason: 'nessun doppione');
    });

    test('la password vuota non soddisfa niente', () {
      for (final r in kRequisitiPassword) {
        expect(r.soddisfattoDa(''), isFalse, reason: r.etichetta);
      }
    });

    test('una password conforme le soddisfa tutte', () {
      for (final r in kRequisitiPassword) {
        expect(r.soddisfattoDa('Segreta1!'), isTrue, reason: r.etichetta);
      }
      expect(passwordRispettaRequisiti('Segreta1!'), isTrue);
    });

    test('manca UNA regola alla volta: la password non passa', () {
      // Ogni riga toglie esattamente un requisito e tiene gli altri tre.
      const casi = <String, String>{
        'Sgrt1!': 'troppo corta',
        'segreta1!': 'nessuna maiuscola',
        'Segretaa!': 'nessuna cifra',
        'Segreta11': 'nessun carattere speciale',
      };
      casi.forEach((password, perche) {
        expect(passwordRispettaRequisiti(password), isFalse, reason: perche);
      });
    });

    test('«speciale» non e’ un elenco chiuso di simboli', () {
      // Elencare i simboli ammessi vuol dire rifiutare quelli dimenticati.
      for (final simbolo in ['!', '@', '#', '_', '-', '.', ' ', 'é', '€']) {
        expect(
          passwordRispettaRequisiti('Segreta1$simbolo'),
          isTrue,
          reason: 'simbolo $simbolo',
        );
      }
    });
  });

  group('kRequisitiPasswordTesto', () {
    test('nomina la lunghezza minima', () {
      expect(kRequisitiPasswordTesto, contains('$kPasswordLunghezzaMinima'));
    });

    test('nomina ogni requisito dell’elenco', () {
      // E' scritta a mano perche' si legga bene; questa prova e' il prezzo.
      final frase = kRequisitiPasswordTesto.toLowerCase();
      for (final parola in ['maiuscola', 'numero', 'speciale']) {
        expect(frase, contains(parola), reason: parola);
      }
    });
  });
}
