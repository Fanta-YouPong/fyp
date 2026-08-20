import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/utils/score_format.dart';

/// I numeri di FantaYouPong si scrivono all'italiana.
///
/// È una regola di CONTENUTO del design system, non una preferenza estetica:
/// virgola per i decimali, punto per le migliaia. Un punteggio che stampa
/// `1204.5` sembra scritto da un'altra app.
void main() {
  group('formattaPunti', () {
    test('niente decimale quando non serve', () {
      // I voti si muovono a passi di 0,5: la somma degli 11 slot è intera o
      // mezza. Uno zero fisso sarebbe sempre superfluo.
      expect(formattaPunti(125), '125');
      expect(formattaPunti(57), '57');
      expect(formattaPunti(0), '0');
    });

    test('il mezzo punto si scrive con la VIRGOLA, non col punto', () {
      expect(formattaPunti(125.5), '125,5');
      expect(formattaPunti(57.5), '57,5');
      expect(formattaPunti(0.5), '0,5');
    });

    test('le migliaia si separano col PUNTO', () {
      expect(formattaPunti(1204), '1.204');
      expect(formattaPunti(1204.5), '1.204,5');
      expect(formattaPunti(12345.5), '12.345,5');
      expect(formattaPunti(1000000), '1.000.000');
    });

    test('sotto le mille non si separa niente', () {
      // Il separatore va DENTRO il numero: `204` non diventa `.204`.
      expect(formattaPunti(204), '204');
      expect(formattaPunti(999), '999');
      expect(formattaPunti(1000), '1.000');
    });

    test('i punteggi negativi restano leggibili', () {
      // Un punteggio può essere negativo: i malus esistono.
      expect(formattaPunti(-9.5), '-9,5');
      expect(formattaPunti(-1204), '-1.204');
    });

    test('nessun output contiene un punto decimale', () {
      // Tripwire: se qualcuno rimette toStringAsFixed grezzo, qui si vede.
      for (final v in [1.5, 12.5, 123.5, 1234.5, 12345.5]) {
        final out = formattaPunti(v);
        expect(
          out.split(',').first,
          isNot(contains(RegExp(r'\.\d$'))),
          reason: '$v formattato come "$out": il decimale usa la virgola',
        );
        expect(out, contains(','), reason: '$v ha perso il decimale');
      }
    });
  });
}
