import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/features/team/models/rimossi_dalla_rosa.dart';

/// #126 — un atleta che non è più in rosa esce dalla formazione, e l'utente
/// lo viene a sapere. Qui la parte pura: la lettura tollerante del campo
/// `rimossiDallaRosa` scritto dal backend (gestfyp#234) e la riconciliazione
/// lato client, che copre le formazioni salvate prima del deploy.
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
  group('RimossiDallaRosa.daFirestore', () {
    test('campo assente o non mappa ⇒ null (documenti vecchi)', () {
      expect(RimossiDallaRosa.daFirestore(null), isNull);
      expect(RimossiDallaRosa.daFirestore('x'), isNull);
      expect(RimossiDallaRosa.daFirestore(const <String, dynamic>{}), isNull);
    });

    test('liste vuote ⇒ null: non c\'è niente da dire', () {
      expect(
        RimossiDallaRosa.daFirestore({
          'titolari': <String>[],
          'panchina': <String>[],
          'at': Timestamp.fromMillisecondsSinceEpoch(1000),
        }),
        isNull,
      );
    });

    test('legge titolari, panchina e at; scarta i valori non stringa', () {
      final r = RimossiDallaRosa.daFirestore({
        'titolari': ['a', 3, null, 'b'],
        'panchina': 'non una lista',
        'at': Timestamp.fromMillisecondsSinceEpoch(1759827600000),
      });
      expect(r, isNotNull);
      expect(r!.titolari, ['a', 'b']);
      expect(r.panchina, isEmpty);
      expect(r.at, DateTime.fromMillisecondsSinceEpoch(1759827600000));
    });

    test('at mancante o di tipo inatteso ⇒ at null, gli id restano', () {
      final r = RimossiDallaRosa.daFirestore({
        'panchina': ['x'],
        'at': 'ieri',
      });
      expect(r!.panchina, ['x']);
      expect(r.at, isNull);
    });
  });

  group('riconciliaFormazione', () {
    final roster = [_p('a', 1), _p('b', 2), _p('c', 3), _p('d', 4)];

    test('scarta gli id fuori rosa e li segnala anche senza il campo', () {
      final r = riconciliaFormazione(
        roster: roster,
        titolariIds: ['a', 'x', 'c'],
        panchinaIds: ['y', 'd'],
        dalServer: null,
      );
      expect(r.titolari.map((p) => p.id), ['a', 'c']);
      expect(r.panchina.map((p) => p.id), ['d']);
      expect(r.rimossi, isNotNull);
      expect(r.rimossi!.titolari, ['x']);
      expect(r.rimossi!.panchina, ['y']);
      expect(r.rimossi!.at, isNull);
    });

    test('formazione coerente e nessun campo ⇒ nessun avviso', () {
      final r = riconciliaFormazione(
        roster: roster,
        titolariIds: ['a', 'b'],
        panchinaIds: ['c'],
        dalServer: null,
      );
      expect(r.titolari.length, 2);
      expect(r.rimossi, isNull);
    });

    test('unisce il campo del server agli scarti locali, senza doppioni', () {
      final at = DateTime(2026, 10, 7, 10);
      final r = riconciliaFormazione(
        roster: roster,
        titolariIds: ['a', 'x'],
        panchinaIds: ['d'],
        dalServer: RimossiDallaRosa(
          titolari: ['x', 'z'],
          panchina: ['w'],
          at: at,
        ),
      );
      expect(r.rimossi!.titolari, ['x', 'z']);
      expect(r.rimossi!.panchina, ['w']);
      expect(r.rimossi!.at, at);
    });

    test('un id del server tornato in rosa non viene segnalato', () {
      final r = riconciliaFormazione(
        roster: roster,
        titolariIds: ['a'],
        panchinaIds: const [],
        dalServer: const RimossiDallaRosa(titolari: ['b']),
      );
      expect(r.rimossi, isNull);
    });
  });

  group('chiave del «già visto»', () {
    test('con at: dipende solo dall\'istante del server', () {
      final at = DateTime.fromMillisecondsSinceEpoch(42);
      expect(
        RimossiDallaRosa(titolari: const ['b', 'a'], at: at).chiave,
        RimossiDallaRosa(panchina: const ['c'], at: at).chiave,
      );
    });

    test('senza at: stessi id in qualunque ordine ⇒ stessa chiave', () {
      expect(
        const RimossiDallaRosa(titolari: ['b', 'a'], panchina: ['c']).chiave,
        const RimossiDallaRosa(titolari: ['a', 'b'], panchina: ['c']).chiave,
      );
      expect(
        const RimossiDallaRosa(titolari: ['a']).chiave,
        isNot(const RimossiDallaRosa(titolari: ['b']).chiave),
      );
    });
  });
}
