import 'package:cloud_firestore/cloud_firestore.dart';

typedef RankPoint = ({
  int round,
  int? rank,
  double? points,
  double? runningPoints,
  int? delta,
});

typedef _PublishedRound = ({
  String id,
  int number,
  String? phase,
  Timestamp? publishedAt,
});

class RankHistory {
  RankHistory([FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const _server = GetOptions(source: Source.server);

  Future<List<_PublishedRound>> _calendar() async {
    final response = await _db
        .collection('fantagiornate')
        .where('stato', isEqualTo: 'calcolata')
        .get(_server);
    final published = <_PublishedRound>[];
    for (final doc in response.docs) {
      final data = doc.data();
      final number = data['numero'];
      if (number is! int || number < 1) continue;
      published.add((
        id: doc.id,
        number: number,
        phase: data['statoPipeline'] as String?,
        publishedAt: data['pubblicataAt'] as Timestamp?,
      ));
    }
    return published..sort((a, b) => a.number.compareTo(b.number));
  }

  Future<List<RankPoint>> load(String uid) async {
    if (uid.isEmpty) return const [];
    final published = await _calendar();
    final rows = await Future.wait([
      for (final round in published)
        if (round.phase == null || round.phase == 'published')
          _db
              .collection('classifiche')
              .doc(round.id)
              .collection('entries')
              .doc(uid)
              .get(_server)
        else
          Future<DocumentSnapshot<Map<String, dynamic>>?>.value(),
    ]);
    final latest = await _calendar();
    if (latest.length != published.length ||
        latest.indexed.any((item) => item.$2 != published[item.$1])) {
      throw StateError('La pubblicazione delle classifiche è in corso');
    }
    var accumulated = 0.0;
    int? previousRank;
    int? previousRound;
    final points = <RankPoint>[];
    for (final (index, snapshot) in rows.indexed) {
      final row = snapshot?.data();
      final round = published[index].number;
      final rawRank = row?['rank'];
      final rawPoints = row?['punti'];
      final rank = rawRank is int && rawRank > 0 ? rawRank : null;
      final score = rawPoints is num && rawPoints.isFinite
          ? rawPoints.toDouble()
          : null;
      if (score != null) accumulated += score;
      points.add((
        round: round,
        rank: rank,
        points: score,
        runningPoints: score == null ? null : accumulated,
        delta:
            rank == null || previousRank == null || previousRound != round - 1
            ? null
            : previousRank - rank,
      ));
      previousRank = rank;
      previousRound = round;
    }
    return points;
  }
}
