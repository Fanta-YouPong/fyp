import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/services/scores_repository.dart';
import 'package:fyp/features/leaderboard/services/user_giornata_repository.dart';
import 'package:fyp/features/team/services/lineup_service.dart';

/// `LineupService` legge `FirebaseFirestore.instance` nel suo inizializzatore:
/// nei test si sostituisce con un finto che risponde solo alla lettura dello
/// snapshot, l'unica che il repository usa. Qui `lineups/{gid}` non esiste
/// mai: è proprio il caso in esame.
class _LineupFinto implements LineupService {
  final letture = <String>[];

  @override
  Future<({List<String> titolari, List<String> panchina})?> snapshotLineup(
    String uid,
    String gid,
  ) async {
    letture.add(gid);
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<FakeFirebaseFirestore> _db({
  required String tipo,
  required Map<String, dynamic> entry,
}) async {
  final db = FakeFirebaseFirestore();
  await db.collection('fantagiornate').doc('g06').set({
    'numero': 6,
    'tipo': tipo,
    'stato': 'calcolata',
  });
  await db
      .collection('classifiche')
      .doc('g06')
      .collection('entries')
      .doc('u2')
      .set(entry);
  return db;
}

UserGiornataRepository _repo(FakeFirebaseFirestore db, _LineupFinto lineup) =>
    UserGiornataRepository(
      firestore: db,
      scores: ScoresRepository(firestore: db),
      lineup: lineup,
    );

void main() {
  // #105: senza `lineups/{gid}` il repository concludeva «d'ufficio». Ma una
  // Fantagiornata Torneo non ha MAI quello snapshot (gestfyp snapshot.js
  // congela la scheda di pronostici), quindi 72 punti di pronostici
  // comparivano in classifica come voto d'ufficio.
  test(
    'torneo senza snapshot di formazione e ufficio:false ⇒ non ufficio',
    () async {
      final db = await _db(
        tipo: 'torneo',
        entry: {'punti': 72, 'ufficio': false},
      );
      final lineup = _LineupFinto();

      final d = await _repo(db, lineup).load('u2', 'g06');

      expect(d.ufficio, isFalse);
      expect(d.aPronostici, isTrue);
      expect(d.totale, 72);
      expect(d.assente, isFalse);
      expect(
        lineup.letture,
        isEmpty,
        reason: 'nelle giornate a pronostici la formazione non c\'entra',
      );
    },
  );

  test('anche i Campionati Italiani (ci) si giocano a pronostici', () async {
    final db = await _db(tipo: 'ci', entry: {'punti': 65, 'ufficio': false});

    final d = await _repo(db, _LineupFinto()).load('u2', 'g06');

    expect(d.ufficio, isFalse);
    expect(d.aPronostici, isTrue);
  });

  test('torneo con ufficio:true resta d\'ufficio: decide il flag', () async {
    final db = await _db(tipo: 'torneo', entry: {'punti': 44, 'ufficio': true});

    final d = await _repo(db, _LineupFinto()).load('u2', 'g06');

    expect(d.ufficio, isTrue);
    expect(d.totale, 44);
  });

  test(
    'campionato senza snapshot resta d\'ufficio (Fase A invariata)',
    () async {
      final db = await _db(
        tipo: 'campionato',
        entry: {'punti': 44, 'ufficio': false},
      );

      final d = await _repo(db, _LineupFinto()).load('u2', 'g06');

      expect(d.ufficio, isTrue);
      expect(d.aPronostici, isFalse);
    },
  );
}
