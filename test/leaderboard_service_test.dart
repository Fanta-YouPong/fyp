import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/features/leaderboard/services/leaderboard_service.dart';

/// Scrive [n] righe in `classifiche/generale/entries`, con pari merito a
/// coppie come fa il dense ranking (1,1,2,2,3,3...).
Future<FakeFirebaseFirestore> _classifica(int n, {bool pari = true}) async {
  final db = FakeFirebaseFirestore();
  final col = db
      .collection('classifiche')
      .doc('generale')
      .collection('entries');
  for (var i = 0; i < n; i++) {
    await col.doc('u${i.toString().padLeft(4, '0')}').set({
      'rank': pari ? i ~/ 2 + 1 : i + 1,
      'punti': 1000 - (pari ? i ~/ 2 : i + 1),
      'teamName': 'Squadra $i',
      'username': 'mister$i',
    });
  }
  return db;
}

void main() {
  test(
    'mostra solo le posizioni fino alla 50ª e conserva la posizione utente',
    () async {
      final db = FakeFirebaseFirestore();
      final col = db
          .collection('classifiche')
          .doc('generale')
          .collection('entries');
      for (var i = 1; i <= 54; i++) {
        await col.doc('u$i').set({
          'rank': i,
          'punti': 1000 - i,
          'teamName': 'Squadra $i',
          'username': 'mister$i',
        });
      }
      // Il 50° posto a pari merito include tutte le squadre con rank 50.
      await col.doc('pari50').set({
        'rank': 50,
        'punti': 950,
        'teamName': 'Pari 50',
        'username': 'pari50',
      });
      final r = await LeaderboardService(
        firestore: db,
      ).getClassifica('generale', 'u54');

      expect(r, isNotNull);
      expect(r!.entries.every((e) => e.rank <= 50), isTrue);
      expect(r.entries.any((e) => e.uid == 'pari50'), isTrue);
      expect(r.entries.any((e) => e.uid == 'u51'), isFalse);
      expect(r.troncata, isTrue);
      expect(r.mia?.uid, 'u54');
    },
  );

  test(
    'pagine successive si fermano al rank 50 senza spezzare i pari merito',
    () async {
      final db = await _classifica(kPaginaClassifica * 2 + 7);
      final r = await LeaderboardService(
        firestore: db,
      ).getClassifica('generale', 'nessuno');

      final uids = r!.entries.map((e) => e.uid).toList();
      expect(uids, hasLength(100));
      expect(uids.toSet(), hasLength(uids.length));
      final ranks = r.entries.map((e) => e.rank).toList();
      expect(ranks, orderedEquals([...ranks]..sort()));
      expect(ranks.last, 50);
      expect(r.troncata, isTrue);
    },
  );

  test('tutte le posizioni entro 50 non sono troncate', () async {
    final db = await _classifica(49, pari: false);
    final r = await LeaderboardService(
      firestore: db,
    ).getClassifica('generale', 'nessuno');

    expect(r!.entries, hasLength(49));
    expect(r.troncata, isFalse);
  });

  test('nessuna pubblicazione: null', () async {
    final r = await LeaderboardService(
      firestore: FakeFirebaseFirestore(),
    ).getClassifica('generale', 'u1');
    expect(r, isNull);
  });
}
