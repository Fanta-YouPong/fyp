import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/services/season_service.dart';
import 'cup_result.dart';

const cupStarts = {'autunno': 1, 'inverno': 6, 'primavera': 11};

bool cupVisible(DateTime? start, DateTime now, {required bool hasResults}) =>
    hasResults ||
    (start != null && !now.isBefore(start.subtract(const Duration(days: 7))));

Stream<Map<String, DateTime>> watchCupDates() =>
    SeasonService().giornateStream.map(
      (days) => {
        for (final cup in cupStarts.entries)
          for (final day in days)
            if (day.numero == cup.value && day.dataInizio != null)
              cup.key: day.dataInizio!,
      },
    );

typedef CupAward = ({String cup, int rank});

Stream<List<String>> watchClosedCups() => FirebaseFirestore.instance
    .collection('coppe')
    .where('stato', isEqualTo: 'chiusa')
    .snapshots(includeMetadataChanges: true)
    .where((snapshot) => !snapshot.metadata.isFromCache)
    .map((snapshot) {
      final closed = snapshot.docs
          .where((doc) => doc.data()['chiusaAt'] is Timestamp)
          .map((doc) => doc.id)
          .toSet();
      return cupNames.keys.where(closed.contains).toList();
    });

Future<Map<String, CupAward>> loadLatestAwards(List<String> closed) async {
  for (final id in closed.reversed) {
    final result = await loadCup(id, podiumOnly: true);
    if (result.official) {
      return {
        for (final entry in result.entries)
          entry.id: (cup: id, rank: entry.rank),
      };
    }
  }
  return const {};
}

Future<List<CupAward>> loadCupAwards(String uid) async {
  final closed = await watchClosedCups().first.timeout(
    const Duration(seconds: 10),
  );
  final results = await Future.wait(
    closed.reversed.map(
      (id) async => (id, await loadCup(id, podiumOnly: true)),
    ),
  );
  return [
    for (final (id, result) in results)
      if (result.official)
        for (final entry in result.entries)
          if (entry.id == uid) (cup: id, rank: entry.rank),
  ];
}

Stream<Set<String>> watchCupsWithResults() => FirebaseFirestore.instance
    .collection('coppe')
    .snapshots()
    .map(
      (snapshot) => {
        for (final doc in snapshot.docs)
          if ((doc.data()['giornatePubblicate'] as num? ?? 0) > 0 ||
              doc.data()['stato'] == 'chiusa')
            doc.id,
      },
    );
