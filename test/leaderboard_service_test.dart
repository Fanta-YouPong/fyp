import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/features/leaderboard/services/leaderboard_service.dart';

/// Scrive [n] righe in `classifiche/generale/entries`, con pari merito a
/// coppie come fa il dense ranking (1,1,2,2,3,3...).
Future<FakeFirebaseFirestore> _classifica(int n) async {
  final db = FakeFirebaseFirestore();
  final col = db
      .collection('classifiche')
      .doc('generale')
      .collection('entries');
  for (var i = 0; i < n; i++) {
    await col.doc('u${i.toString().padLeft(4, '0')}').set({
      'rank': i ~/ 2 + 1,
      'punti': 1000 - (i ~/ 2),
      'teamName': 'Squadra $i',
      'username': 'mister$i',
    });
  }
  return db;
}

void main() {
  // Il 14/10/2026 la classifica aveva 54 squadre e l'ultima posizione era la
  // 40ª: l'app ne leggeva 50 righe, e le ultime squadre a pari merito non
  // comparivano.
  test('legge tutte le righe, oltre le prime 50', () async {
    final db = await _classifica(54);
    final r = await LeaderboardService(
      firestore: db,
    ).getClassifica('generale', 'u0053');

    expect(r, isNotNull);
    expect(r!.entries, hasLength(54));
    expect(r.troncata, isFalse);
    expect(r.mia, isNull, reason: 'la propria riga e\' gia\' in lista');
    expect(r.entries.last.rank, 27);
  });

  test(
    'pagine successive senza buchi ne\' doppioni fra i pari merito',
    () async {
      final db = await _classifica(kPaginaClassifica * 2 + 7);
      final r = await LeaderboardService(
        firestore: db,
      ).getClassifica('generale', 'nessuno');

      final uids = r!.entries.map((e) => e.uid).toList();
      expect(uids, hasLength(kPaginaClassifica * 2 + 7));
      expect(uids.toSet(), hasLength(uids.length));
      final ranks = r.entries.map((e) => e.rank).toList();
      expect(ranks, orderedEquals([...ranks]..sort()));
    },
  );

  test('oltre il tetto si ferma e la propria riga resta in fondo', () async {
    final db = await _classifica(kMaxRigheClassifica + 3);
    final r = await LeaderboardService(
      firestore: db,
    ).getClassifica('generale', 'u${kMaxRigheClassifica + 2}');

    expect(r!.entries, hasLength(kMaxRigheClassifica));
    expect(r.troncata, isTrue);
    expect(r.mia?.uid, 'u${kMaxRigheClassifica + 2}');
  });

  test('esattamente al tetto: non troncata', () async {
    final db = await _classifica(kMaxRigheClassifica);
    final r = await LeaderboardService(
      firestore: db,
    ).getClassifica('generale', 'nessuno');
    expect(r!.entries, hasLength(kMaxRigheClassifica));
    expect(r.troncata, isFalse);
  });

  test('nessuna pubblicazione: null', () async {
    final r = await LeaderboardService(
      firestore: FakeFirebaseFirestore(),
    ).getClassifica('generale', 'u1');
    expect(r, isNull);
  });
}
