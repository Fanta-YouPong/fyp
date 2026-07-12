import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/giornata_score_model.dart';
import 'package:fyp/features/scores/pagelle_logic.dart';

ScoreDetail _slot(String id, double voto,
        {bool politico = false, bool sostituito = false}) =>
    ScoreDetail(
      playerId: id,
      votoFinale: voto,
      votoPolitico: politico,
      sostituito: sostituito,
    );

GiornataScoreModel _score(List<ScoreDetail> d,
        {bool ufficio = false, double punti = 0}) =>
    GiornataScoreModel(
        giornataId: 'g01', punti: punti, dettaglio: d, ufficio: ufficio);

void main() {
  group('pagelleOrdinate', () {
    test('caso d\'ufficio ⇒ nessuno slot (mai 11 voti da 4)', () {
      final r = pagelleOrdinate(_score(const [], ufficio: true, punti: 44));
      expect(r, isEmpty);
    });

    test('esclude i voti politici, tiene i voti reali', () {
      final r = pagelleOrdinate(_score([
        _slot('a', 8),
        _slot('b', 4, politico: true),
        _slot('c', 6.5),
      ]));
      expect(r.map((s) => s.playerId), ['a', 'c']);
    });

    test('ordina dal voto più alto al più basso', () {
      final r = pagelleOrdinate(_score([
        _slot('a', 6),
        _slot('b', 9),
        _slot('c', 7.5),
      ]));
      expect(r.map((s) => s.playerId), ['b', 'c', 'a']);
    });

    test('include i subentrati (voto reale del subentrato)', () {
      final r = pagelleOrdinate(_score([
        _slot('sub', 7, sostituito: true),
        _slot('tit', 5),
      ]));
      expect(r.map((s) => s.playerId), ['sub', 'tit']);
    });

    test('nessun voto reale ⇒ vuoto (sezione nascosta)', () {
      final r = pagelleOrdinate(_score([
        _slot('a', 4, politico: true),
        _slot('b', 4, politico: true),
      ]));
      expect(r, isEmpty);
    });
  });

  group('slotHaVotoReale', () {
    test('politico = non reale, gli altri reali', () {
      expect(slotHaVotoReale(_slot('a', 8)), isTrue);
      expect(slotHaVotoReale(_slot('a', 7, sostituito: true)), isTrue);
      expect(slotHaVotoReale(_slot('a', 4, politico: true)), isFalse);
    });
  });

  group('etichettaGiornata', () {
    test('estrae il numero dall\'id', () {
      expect(etichettaGiornata('g01'), 'Giornata 1');
      expect(etichettaGiornata('g12'), 'Giornata 12');
    });
    test('id senza cifre ⇒ fallback maiuscolo', () {
      expect(etichettaGiornata('speciale'), 'Giornata SPECIALE');
    });
  });
}
