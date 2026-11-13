import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

const cupNames = {
  'autunno': 'Coppa d’Autunno',
  'inverno': 'Coppa d’Inverno',
  'primavera': 'Coppa di Primavera',
};

const cupRounds = {
  'autunno': 'G01–G05',
  'inverno': 'G06–G10',
  'primavera': 'G11–G20',
};

Stream<void> watchCup(String id) => FirebaseFirestore.instance
    .collection('coppe')
    .doc(id)
    .snapshots(includeMetadataChanges: true)
    .where((snapshot) => !snapshot.metadata.isFromCache)
    .map(
      (snapshot) => (
        snapshot.exists,
        snapshot.data()?['stato'],
        snapshot.data()?['aggiornataAt'],
      ),
    )
    .distinct()
    .map((_) {});

class CupEntry {
  const CupEntry(this.id, this.team, this.username, this.points, this.rank);

  final String id;
  final String team;
  final String username;
  final double points;
  final int rank;

  String get label => team.isNotEmpty
      ? team
      : username.isNotEmpty
      ? username
      : 'Squadra senza nome';
}

class CupResult {
  const CupResult(
    this.closed,
    this.played,
    this.total,
    this.winners,
    this.entries,
    this.uid,
  );

  final bool closed;
  final int played;
  final int total;
  final List<String> winners;
  final List<CupEntry> entries;
  final String? uid;

  bool get official {
    final leaders = entries
        .where((entry) => entry.rank == 1)
        .map((e) => e.id)
        .toSet();
    return closed &&
        total > 0 &&
        played == total &&
        leaders.isNotEmpty &&
        winners.toSet().length == winners.length &&
        leaders.length == winners.length &&
        leaders.containsAll(winners);
  }

  CupEntry? get personal {
    for (final entry in entries) {
      if (entry.id == uid) return entry;
    }
    return null;
  }
}

Future<CupResult> loadCup(String id, {bool podiumOnly = false}) async {
  final cup = FirebaseFirestore.instance.collection('coppe').doc(id);
  const server = GetOptions(source: Source.server);
  final before = await cup.get(server);
  final data = before.data();
  if (data == null) {
    return CupResult(
      false,
      0,
      0,
      const [],
      const [],
      FirebaseAuth.instance.currentUser?.uid,
    );
  }
  var entriesQuery = cup.collection('entries').orderBy('rank');
  if (podiumOnly) {
    entriesQuery = entriesQuery.where('rank', isLessThanOrEqualTo: 3);
  }
  final scores = await entriesQuery.get(server);
  final after = (await cup.get(server)).data();
  if (after == null ||
      [
        'stato',
        'aggiornataAt',
        'chiusaAt',
        'giornatePubblicate',
        'giornateTotali',
      ].any((key) => data[key] != after[key]) ||
      (data['vincitori'] as List?)?.join('|') !=
          (after['vincitori'] as List?)?.join('|')) {
    throw StateError('La classifica è in aggiornamento');
  }
  final entries = scores.docs
      .map((doc) {
        final row = doc.data();
        return CupEntry(
          doc.id,
          row['teamName'] as String? ?? '',
          row['username'] as String? ?? '',
          (row['punti'] as num).toDouble(),
          row['rank'] as int,
        );
      })
      .toList(growable: false);
  return CupResult(
    data['stato'] == 'chiusa' && data['chiusaAt'] is Timestamp,
    data['giornatePubblicate'] as int? ?? 0,
    data['giornateTotali'] as int? ?? 0,
    (data['vincitori'] as List?)?.whereType<String>().toList() ?? const [],
    entries,
    FirebaseAuth.instance.currentUser?.uid,
  );
}
