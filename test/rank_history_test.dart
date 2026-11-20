import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/features/leaderboard/services/rank_history.dart';

void main() {
  test(
    'ordine, pari merito, ritiri e rettifiche usano la riga pubblicata',
    () async {
      final db = FakeFirebaseFirestore();
      final history = RankHistory(db);
      for (final n in [4, 2, 1, 3]) {
        await db.doc('fantagiornate/g$n').set({
          'numero': n,
          'stato': n == 3 ? 'aperta' : 'calcolata',
        });
      }
      await db.doc('classifiche/g1/entries/u').set({'rank': 3, 'punti': 49});
      await db.doc('classifiche/g1/entries/v').set({'rank': 3, 'punti': 49});
      await db.doc('classifiche/g4/entries/u').set({'rank': 1, 'punti': 90.5});
      final original = await history.load('u');
      expect(original.map((p) => p.round), [1, 2, 4]);
      expect(original.map((p) => p.rank), [3, null, 1]);
      expect(original.map((p) => p.runningPoints), [49, null, 139.5]);
      await db.doc('classifiche/g1/entries/u').update({'rank': 2, 'punti': 52});
      final corrected = await history.load('u');
      expect(corrected.map((p) => p.rank), [2, null, 1]);
      expect(corrected.last.runningPoints, 142.5);
      await db.doc('fantagiornate/g1').update({'statoPipeline': 'finalized'});
      final duringRevision = await history.load('u');
      expect(duringRevision.map((p) => p.rank), [null, null, 1]);
    },
  );
}
