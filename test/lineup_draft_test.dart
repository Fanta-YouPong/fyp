import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/features/team/models/lineup_draft.dart';

PlayerModel _p(String id, int cat) => PlayerModel(
  id: id,
  nome: 'P$id',
  categoria: cat,
  rank: 1,
  prezzo: 10,
  punteggioMedio: 6.0,
  sesso: 'M',
  dataNascita: DateTime(2000, 1, 1),
  avatarUrl: '',
);

void main() {
  final cat1 = [_p('a0', 1), _p('a1', 1), _p('a2', 1)];
  final cat2 = List.generate(7, (i) => _p('b$i', 2));
  final cat3 = List.generate(10, (i) => _p('c$i', 3));
  final cat4 = List.generate(5, (i) => _p('d$i', 4));
  final roster = [...cat1, ...cat2, ...cat3, ...cat4]; // 25

  // Valida: 5 di 1ª/2ª (3 cat1 + 2 cat2) + 6 di 3ª/4ª (4 cat3 + 2 cat4)
  final titolariValidi = [
    ...cat1,
    ...cat2.take(2),
    ...cat3.take(4),
    ...cat4.take(2),
  ];
  // 5 in panchina dai restanti
  final panchinaValida = [...cat2.skip(2).take(3), ...cat3.skip(4).take(2)];

  group('LineupDraft', () {
    test('formazione valida: 5 (1ª/2ª) + 6 (3ª/4ª) + 5 panchina', () {
      final d = LineupDraft(
        roster: roster,
        titolari: titolariValidi,
        panchina: panchinaValida,
      );
      expect(d.titolari.length, 11);
      expect(d.titolariCat12, 5);
      expect(d.titolariCat34, 6);
      expect(d.panchina.length, 5);
      expect(d.isLineupValid, isTrue);
    });

    test('la 4ª categoria conta nei 6 di 3ª/4ª', () {
      // 5 cat1/2 + 6 di 3ª/4ª (3 cat4 + 3 cat3)
      final tit = [...cat1, ...cat2.take(2), ...cat4.take(3), ...cat3.take(3)];
      final d = LineupDraft(
        roster: roster,
        titolari: tit,
        panchina: panchinaValida,
      );
      expect(d.titolariCat34, 6);
      expect(d.isLineupValid, isTrue);
    });

    test('regressione B1: vecchia regola 6+5 (cat4 ignorata) NON valida', () {
      final tit = [
        ...cat1,
        ...cat2.take(3),
        ...cat3.take(5),
      ]; // 6 cat1/2 + 5 cat3
      final d = LineupDraft(
        roster: roster,
        titolari: tit,
        panchina: panchinaValida,
      );
      expect(d.titolariCat12, 6);
      expect(d.isLineupValid, isFalse);
    });

    test('panchina diversa da 5 => non valida', () {
      final d = LineupDraft(
        roster: roster,
        titolari: titolariValidi,
        panchina: panchinaValida.take(4).toList(),
      );
      expect(d.isLineupValid, isFalse);
    });

    test('titolari diversi da 11 => non valida', () {
      final d = LineupDraft(
        roster: roster,
        titolari: titolariValidi.take(10).toList(),
        panchina: panchinaValida,
      );
      expect(d.isLineupValid, isFalse);
    });

    test('getter di completamento: slot liberi e flag', () {
      final vuoto = LineupDraft(roster: roster);
      expect(vuoto.slotLiberiCat12, 5);
      expect(vuoto.slotLiberiCat34, 6);
      expect(vuoto.isTitolariCompleti, isFalse);
      expect(vuoto.isPanchinaCompleta, isFalse);

      final completo = LineupDraft(
        roster: roster,
        titolari: titolariValidi,
        panchina: panchinaValida,
      );
      expect(completo.slotLiberiCat12, 0);
      expect(completo.slotLiberiCat34, 0);
      expect(completo.isTitolariCompleti, isTrue);
      expect(completo.isPanchinaCompleta, isTrue);
    });

    test('slot liberi parziali coerenti coi conteggi', () {
      final tit = [...cat1, ...cat3.take(2)]; // 3 di 1ª/2ª + 2 di 3ª/4ª
      final d = LineupDraft(roster: roster, titolari: tit);
      expect(d.slotLiberiCat12, 2);
      expect(d.slotLiberiCat34, 4);
    });

    test('slot liberi mai negativi oltre il limite di categoria', () {
      // 6 di 1ª/2ª è possibile: la guardia del bloc limita solo il totale.
      final tit = [...cat1, ...cat2.take(3)];
      final d = LineupDraft(roster: roster, titolari: tit);
      expect(d.slotLiberiCat12, 0);
    });

    test('riserve = rosa - titolari - panchina', () {
      final d = LineupDraft(
        roster: roster,
        titolari: titolariValidi,
        panchina: panchinaValida,
      );
      expect(d.riserve.length, 25 - 11 - 5);
      for (final pl in titolariValidi) {
        expect(d.riserve.contains(pl), isFalse);
      }
      for (final pl in panchinaValida) {
        expect(d.riserve.contains(pl), isFalse);
      }
    });
  });
}
