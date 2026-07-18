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

  group('topPlayers (voto > 6, altrimenti primi 3)', () {
    test('più di 3 sopra il 6 ⇒ tutti quelli sopra il 6', () {
      final r = topPlayers(_score([
        _slot('a', 9),
        _slot('b', 8),
        _slot('c', 7),
        _slot('d', 6.5),
        _slot('e', 5),
      ]));
      expect(r.map((s) => s.playerId), ['a', 'b', 'c', 'd']);
    });

    test('3 o meno sopra il 6 ⇒ si amplia ai primi 3 per voto', () {
      final r = topPlayers(_score([
        _slot('a', 9),
        _slot('b', 6.5),
        _slot('c', 6),
        _slot('d', 5),
      ]));
      // Sopra il 6 sono 2 (a,b) ≤3 ⇒ primi 3: a, b, c.
      expect(r.map((s) => s.playerId), ['a', 'b', 'c']);
    });

    test('tutti sotto il 6 ⇒ comunque i primi 3', () {
      final r = topPlayers(_score([
        _slot('a', 5.5),
        _slot('b', 4),
        _slot('c', 3),
        _slot('d', 2),
      ]));
      expect(r.map((s) => s.playerId), ['a', 'b', 'c']);
    });

    test('meno di 3 votati ⇒ mostra quelli disponibili', () {
      final r = topPlayers(_score([_slot('a', 8), _slot('b', 7)]));
      expect(r.map((s) => s.playerId), ['a', 'b']);
    });

    test('nessun voto reale ⇒ vuoto (sezione nascosta)', () {
      final r = topPlayers(_score([_slot('a', 4, politico: true)]));
      expect(r, isEmpty);
    });

    test('caso d\'ufficio ⇒ vuoto', () {
      expect(topPlayers(_score(const [], ufficio: true)), isEmpty);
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
