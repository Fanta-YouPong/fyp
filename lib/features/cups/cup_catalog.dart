import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../core/services/season_service.dart';
import 'cup_result.dart';

bool cupVisible(DateTime? start, DateTime now, {required bool hasResults}) =>
    hasResults ||
    (start != null && !now.isBefore(start.subtract(const Duration(days: 7))));

Stream<Map<String, DateTime>> watchCupDates() =>
    SeasonService().giornateStream.map(
      (days) => {
        for (final cup in cupDefinitions.entries)
          for (final day in days)
            if (day.numero == cup.value.start && day.dataInizio != null)
              cup.key: day.dataInizio!,
      },
    );

typedef CupAward = ({String cup, int rank});

typedef CupStatus = ({
  bool closed,
  bool played,
  String? revision,
  Timestamp? updatedAt,
});

Stream<Map<String, CupStatus>> watchCupStatuses({bool serverOnly = false}) =>
    FirebaseFirestore.instance
        .collection('coppe')
        .snapshots(includeMetadataChanges: serverOnly)
        .where((snapshot) => !serverOnly || !snapshot.metadata.isFromCache)
        .map((snapshot) {
          return {
            for (final doc in snapshot.docs)
              if (cupDefinitions.containsKey(doc.id))
                doc.id: _status(doc.data()),
          };
        })
        .distinct(mapEquals);

CupStatus _status(Map<String, dynamic> data) {
  final played = data['giornatePubblicate'];
  final total = data['giornateTotali'];
  final winners = data['vincitori'];
  final revision = data['revisioneClassifica'];
  final updatedAt = data['aggiornataAt'];
  return (
    closed:
        data['stato'] == 'chiusa' &&
        data['chiusaAt'] is Timestamp &&
        total is int &&
        total > 0 &&
        played == total &&
        winners is List &&
        winners.isNotEmpty,
    played: (played is num && played > 0) || data['stato'] == 'chiusa',
    revision: revision is String ? revision : null,
    updatedAt: updatedAt is Timestamp ? updatedAt : null,
  );
}

Map<String, CupStatus> _closed(Map<String, CupStatus> statuses) => {
  for (final id in cupDefinitions.keys)
    if (statuses[id]?.closed ?? false) id: statuses[id]!,
};

Stream<Map<String, CupStatus>> watchClosedCups() =>
    watchCupStatuses(serverOnly: true).map(_closed).distinct(mapEquals);

Future<Map<String, CupAward>> loadLatestAwards(
  Map<String, CupStatus> closed,
) async {
  for (final id in closed.keys.toList().reversed) {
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
  try {
    return await _readCupAwards(uid).timeout(const Duration(seconds: 10));
  } on CupUpdating {
    return _readCupAwards(uid).timeout(const Duration(seconds: 10));
  }
}

Future<List<CupAward>> _readCupAwards(String uid) async {
  final closed = await watchClosedCups().first.timeout(
    const Duration(seconds: 10),
  );
  final results = await Future.wait(
    closed.entries.toList().reversed.map((item) async {
      final id = item.key;
      final revision = item.value.revision;
      if (revision != null) {
        final row = await loadCupAwardEntry(id, revision, uid);
        return row == null ? null : (cup: id, rank: row.rank);
      }
      final result = await loadCup(id, podiumOnly: true);
      if (!result.official) return null;
      for (final row in result.entries) {
        if (row.id == uid) return (cup: id, rank: row.rank);
      }
      return null;
    }),
  );
  return results.whereType<CupAward>().toList();
}
