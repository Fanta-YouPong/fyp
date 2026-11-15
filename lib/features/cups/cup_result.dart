import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

const _server = GetOptions(source: Source.server);

const cupDefinitions = {
  'autunno': (name: 'Coppa d’Autunno', start: 1, end: 5),
  'inverno': (name: 'Coppa d’Inverno', start: 6, end: 10),
  'primavera': (name: 'Coppa di Primavera', start: 11, end: 20),
};

String cupRoundLabel(String id) {
  final cup = cupDefinitions[id]!;
  return 'G${cup.start.toString().padLeft(2, '0')}–G${cup.end.toString().padLeft(2, '0')}';
}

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
        snapshot.data()?['revisioneClassifica'],
        snapshot.data()?['proiezioneLegacyInAggiornamento'],
      ),
    )
    .distinct()
    .map((_) {});

class CupEntry {
  const CupEntry(
    this.id,
    this.team,
    this.username,
    this.points,
    this.rank, {
    this.anonymous = false,
  });

  final String id;
  final String team;
  final String username;
  final double points;
  final int rank;
  final bool anonymous;

  String get label => anonymous
      ? 'Squadra anonimizzata'
      : team.isNotEmpty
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
    this.uid, {
    this.revision,
    this.updatedAt,
  });

  final bool closed;
  final int played;
  final int total;
  final List<String> winners;
  final List<CupEntry> entries;
  final String? uid;
  final String? revision;
  final Timestamp? updatedAt;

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

class CupUpdating implements Exception {
  const CupUpdating();
}

CupEntry _entry(DocumentSnapshot<Map<String, dynamic>> doc) {
  final row = doc.data();
  final points = row?['punti'];
  final rank = row?['rank'];
  if (points is! num || !points.isFinite || rank is! int || rank < 1) {
    throw const CupUpdating();
  }
  return CupEntry(
    doc.id,
    row?['teamName'] is String ? row!['teamName'] as String : '',
    row?['username'] is String ? row!['username'] as String : '',
    points.toDouble(),
    rank,
    anonymous: row?['anonima'] == true,
  );
}

CollectionReference<Map<String, dynamic>> _entries(
  DocumentReference<Map<String, dynamic>> cup,
  String? revision,
) => revision == null
    ? cup.collection('entries')
    : cup.collection('revisioni').doc(revision).collection('entries');

Future<CupResult> loadCup(
  String id, {
  bool podiumOnly = false,
  bool summary = false,
}) async {
  final cup = FirebaseFirestore.instance.collection('coppe').doc(id);
  final uid = FirebaseAuth.instance.currentUser?.uid;
  final before = await cup.get(_server);
  final data = before.data();
  if (data == null) {
    return CupResult(false, 0, 0, const [], const [], uid);
  }
  final revision = data['revisioneClassifica'] as String?;
  final entriesRef = _entries(cup, revision);
  final closed = data['stato'] == 'chiusa' && data['chiusaAt'] is Timestamp;
  if (revision == null && data['proiezioneLegacyInAggiornamento'] == true) {
    throw const CupUpdating();
  }
  var entriesQuery = entriesRef.orderBy('rank');
  if (podiumOnly || summary) {
    entriesQuery = entriesQuery.where('rank', isLessThanOrEqualTo: 3);
  }
  final entries = <CupEntry>[];
  final needsPodium = !summary || closed;
  final readEntries = needsPodium ? entriesQuery.get(_server) : null;
  final personal = summary && uid != null
      ? entriesRef.doc(uid).get(_server)
      : null;
  await Future.wait([
    if (readEntries != null) readEntries,
    if (personal != null) personal,
  ]);
  if (readEntries != null) {
    entries.addAll((await readEntries).docs.map(_entry));
  }
  if (personal != null && !entries.any((entry) => entry.id == uid)) {
    final row = await personal;
    if (row.exists) entries.add(_entry(row));
  }
  final after = (await cup.get(_server)).data();
  if (after == null ||
      [
        'stato',
        'aggiornataAt',
        'chiusaAt',
        'giornatePubblicate',
        'giornateTotali',
        'revisioneClassifica',
        'proiezioneLegacyInAggiornamento',
      ].any((key) => data[key] != after[key]) ||
      (data['vincitori'] as List?)?.join('|') !=
          (after['vincitori'] as List?)?.join('|')) {
    throw const CupUpdating();
  }
  return CupResult(
    closed,
    data['giornatePubblicate'] as int? ?? 0,
    data['giornateTotali'] as int? ?? 0,
    (data['vincitori'] as List?)?.whereType<String>().toList() ?? const [],
    entries,
    uid,
    revision: revision,
    updatedAt: data['aggiornataAt'] as Timestamp?,
  );
}

const cupPageSize = 50;

Future<CupEntry?> loadCupAwardEntry(
  String id,
  String revision,
  String uid,
) async {
  final cup = FirebaseFirestore.instance.collection('coppe').doc(id);
  final row = await _whileCurrent(
    cup,
    (meta) => meta?['revisioneClassifica'] == revision,
    () => _entries(cup, revision).doc(uid).get(_server),
    recheck: false,
  );
  if (!row.exists) return null;
  final entry = _entry(row);
  return entry.rank <= 3 ? entry : null;
}

bool _isCurrent(Map<String, dynamic>? meta, CupResult result) =>
    meta != null &&
    meta['revisioneClassifica'] == result.revision &&
    meta['aggiornataAt'] == result.updatedAt &&
    (result.revision != null ||
        meta['proiezioneLegacyInAggiornamento'] != true);

Stream<bool> watchCupRevision(String id, CupResult result) => FirebaseFirestore
    .instance
    .collection('coppe')
    .doc(id)
    .snapshots(includeMetadataChanges: true)
    .where((snapshot) => !snapshot.metadata.isFromCache)
    .map((snapshot) => _isCurrent(snapshot.data(), result))
    .distinct();

Future<T> _whileCurrent<T>(
  DocumentReference<Map<String, dynamic>> cup,
  bool Function(Map<String, dynamic>?) isCurrent,
  Future<T> Function() read, {
  bool recheck = true,
}) async {
  Future<void> verify() async {
    if (!isCurrent((await cup.get(_server)).data())) throw const CupUpdating();
  }

  final T value;
  try {
    value = await read();
  } on FirebaseException catch (error) {
    if (error.code == 'permission-denied') await verify();
    rethrow;
  }
  if (recheck) await verify();
  return value;
}

Future<List<CupEntry>> loadCupPage(
  String id,
  CupResult result,
  CupEntry? after,
) async {
  final cup = FirebaseFirestore.instance.collection('coppe').doc(id);
  var query = _entries(
    cup,
    result.revision,
  ).orderBy('rank').orderBy(FieldPath.documentId).limit(cupPageSize);
  if (after != null) query = query.startAfter([after.rank, after.id]);
  final rows = await _whileCurrent(
    cup,
    (meta) => _isCurrent(meta, result),
    () => query.get(_server),
  );
  return rows.docs.map(_entry).toList(growable: false);
}
