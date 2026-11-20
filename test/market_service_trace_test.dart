import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/diagnostics/market_load_trace.dart';
import 'package:fyp/core/services/market_service.dart';

const _uid = 'uid-sentinel@example.invalid';
const _email = 'email-sentinel@example.invalid';
const _token = 'token-sentinel';
const _playerId = 'player-id-sentinel';
const _playerName = 'player-name-sentinel';

MarketLoadTrace _trace(List<String> lines) => MarketLoadTrace.enabledForTest(
  runId: 'trace-test',
  nowMicros: () => 0,
  writeLine: lines.add,
);

List<Map<String, dynamic>> _records(List<String> lines) => lines
    .map(
      (line) =>
          jsonDecode(line.substring('[market-trace] '.length))
              as Map<String, dynamic>,
    )
    .toList();

Map<String, dynamic> _playerData(String name) => {
  'nome': name,
  'categoria': 1,
  'rank': 1,
  'prezzo': 1,
  'punteggioMedio': 1.0,
  'sesso': 'M',
  'dataNascita': Timestamp.fromDate(DateTime(2000)),
  'isActive': true,
  'avatarUrl': 'https://example.invalid/avatar.png',
};

Iterable<Map<String, dynamic>> _withOperation(
  List<Map<String, dynamic>> records,
  String operation,
) => records.where((record) => record['operation'] == operation);

class _NetworkToggleFirestore implements FirebaseFirestore {
  final server = FakeFirebaseFirestore();
  final partialCache = FakeFirebaseFirestore();
  bool offline = true;

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _NetworkToggleQuery(this, (db) => db.collection(path));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// Test double for an SDK fallback that FakeFirebaseFirestore cannot emulate.
// ignore: subtype_of_sealed_class
class _NetworkToggleQuery implements CollectionReference<Map<String, dynamic>> {
  _NetworkToggleQuery(this.firestore, this._build);

  @override
  final _NetworkToggleFirestore firestore;
  final Query<Map<String, dynamic>> Function(FirebaseFirestore) _build;

  @override
  Future<QuerySnapshot<Map<String, dynamic>>> get([GetOptions? options]) async {
    if (!firestore.offline) return _build(firestore.server).get(options);
    if (options?.source == Source.server) {
      throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
    }
    return _build(
      firestore.partialCache,
    ).get(const GetOptions(source: Source.cache));
  }

  @override
  Query<Map<String, dynamic>> startAfterDocument(DocumentSnapshot snapshot) =>
      _NetworkToggleQuery(
        firestore,
        (db) => _build(db).startAfterDocument(snapshot),
      );

  @override
  Query<Map<String, dynamic>> limit(int limit) =>
      _NetworkToggleQuery(firestore, (db) => _build(db).limit(limit));

  @override
  Query<Map<String, dynamic>> orderBy(
    Object field, {
    bool descending = false,
  }) => _NetworkToggleQuery(
    firestore,
    (db) => _build(db).orderBy(field, descending: descending),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #where &&
        invocation.namedArguments.entries.every(
          (arg) => arg.key == #isEqualTo || arg.value == null,
        )) {
      final field = invocation.positionalArguments.single as Object;
      final value = invocation.namedArguments[#isEqualTo];
      return _NetworkToggleQuery(
        firestore,
        (db) => _build(db).where(field, isEqualTo: value),
      );
    }
    return super.noSuchMethod(invocation);
  }
}

void main() {
  setUp(MarketService.resetCatalogCacheForTest);

  test(
    'una cache offline parziale non blocca il recupero del listino',
    () async {
      final firestore = _NetworkToggleFirestore();
      await firestore.partialCache
          .collection('players')
          .doc('cached')
          .set(_playerData('cached'));
      for (final id in ['cached', 'remote']) {
        await firestore.server
            .collection('players')
            .doc(id)
            .set(_playerData(id));
      }
      final market = MarketService(firestore: firestore);

      await expectLater(
        market.getAllActivePlayers(),
        throwsA(
          isA<FirebaseException>().having(
            (error) => error.code,
            'code',
            'unavailable',
          ),
        ),
      );

      firestore.offline = false;
      final catalog = await market.getAllActivePlayers();
      expect(catalog.map((player) => player.id), ['cached', 'remote']);
      firestore.offline = true;
      expect(await market.getAllActivePlayers(), same(catalog));
    },
  );

  test(
    'il cursore mantiene tutti gli attivi tra due pagine di categoria',
    () async {
      final firestore = FakeFirebaseFirestore();
      final players = firestore.collection('players');
      final ids = List.generate(
        205,
        (i) => 'a-${i.toString().padLeft(3, '0')}',
      );
      for (final id in ids) {
        await players.doc(id).set(_playerData(id));
      }
      await players.doc('a-199-inactive').set({
        ..._playerData('inattivo'),
        'isActive': false,
      });
      await players
          .doc('legacy')
          .set(_playerData('senza flag')..remove('isActive'));

      final lines = <String>[];
      final catalog = await MarketService(
        firestore: firestore,
        trace: _trace(lines),
      ).getAllActivePlayers();

      expect(catalog.map((player) => player.id), ids);
      final pages = _withOperation(_records(lines), 'firestoreCatalog')
          .where((r) => r['event'] == 'snapshot' && r['phase'] == 'query')
          .map((r) => r['documentCount']);
      expect(pages, unorderedEquals([200, 5, 0, 0, 0]));
    },
  );

  test(
    'traces user document and an empty roster with aggregate facts only',
    () async {
      final firestore = FakeFirebaseFirestore();
      await firestore.collection('users').doc(_uid).set({
        'roster': <String>[],
        'email': _email,
        'token': _token,
      });
      final lines = <String>[];

      final players = await MarketService(
        firestore: firestore,
        trace: _trace(lines),
      ).getUserRoster(_uid);

      expect(players, isEmpty);
      final records = _records(lines);
      expect(
        _withOperation(records, 'firestoreUser'),
        contains(
          isA<Map<String, dynamic>>().having(
            (record) => record['documentCount'],
            'document count',
            1,
          ),
        ),
      );
      expect(
        _withOperation(records, 'rosterIdSelection'),
        contains(
          isA<Map<String, dynamic>>().having(
            (record) => record['athleteCount'],
            'athlete count',
            0,
          ),
        ),
      );
      expect(
        records,
        contains(
          isA<Map<String, dynamic>>()
              .having((record) => record['phase'], 'phase', 'indices')
              .having(
                (record) => record['state'],
                'state',
                'notExposedByClientSdk',
              ),
        ),
      );
      final traceText = lines.join('\n');
      expect(traceText, isNot(contains(_uid)));
      expect(traceText, isNot(contains(_email)));
      expect(traceText, isNot(contains(_token)));
    },
  );

  test(
    'traces sequential roster chunks and player mapping with counts only',
    () async {
      final firestore = FakeFirebaseFirestore();
      final ids = List.generate(31, (index) => 'roster-player-$index');
      await firestore.collection('users').doc(_uid).set({'roster': ids});
      for (final id in ids) {
        await firestore.collection('players').doc(id).set(_playerData(id));
      }
      final lines = <String>[];

      final players = await MarketService(
        firestore: firestore,
        trace: _trace(lines),
      ).getUserRoster(_uid);

      expect(players, hasLength(31));
      final records = _records(lines);
      final playerQueries = _withOperation(
        records,
        'firestoreRosterPlayers',
      ).where((record) => record['event'] == 'end').toList();
      expect(playerQueries.map((record) => record['documentCount']), [30, 1]);
      expect(
        playerQueries.every((record) => record['source'] == 'server'),
        isTrue,
      );
      final mapping = _withOperation(
        records,
        'playerDeserialization',
      ).where((record) => record['event'] == 'end').toList();
      expect(mapping.map((record) => record['athleteCount']), [30, 1]);
      final traceText = lines.join('\n');
      expect(traceText, isNot(contains(ids.first)));
      expect(traceText, isNot(contains(_playerName)));
    },
  );

  test(
    'traces a cold catalog load, catalog mapping, and a warm cache hit',
    () async {
      final firestore = FakeFirebaseFirestore();
      await firestore
          .collection('players')
          .doc(_playerId)
          .set(_playerData(_playerName));
      await firestore.collection('players').doc('inactive-player').set({
        ..._playerData('inactive'),
        'isActive': false,
      });
      final lines = <String>[];
      final service = MarketService(firestore: firestore, trace: _trace(lines));

      final cold = await service.getAllActivePlayers();
      final warm = await service.getAllActivePlayers();

      expect(cold, hasLength(1));
      expect(identical(cold, warm), isTrue);
      final records = _records(lines);
      final categoryPages = _withOperation(records, 'firestoreCatalog').where(
        (record) => record['event'] == 'snapshot' && record['phase'] == 'query',
      );
      expect(categoryPages, hasLength(4));
      expect(
        categoryPages.fold<int>(
          0,
          (total, page) => total + (page['documentCount'] as int),
        ),
        1,
      );
      expect(
        _withOperation(
          records,
          'firestoreCatalog',
        ).where((record) => record['event'] == 'end'),
        contains(
          isA<Map<String, dynamic>>()
              .having((record) => record['documentCount'], 'document count', 1)
              .having((record) => record['temperature'], 'temperature', 'cold')
              .having((record) => record['source'], 'source', 'server'),
        ),
      );
      expect(
        _withOperation(
          records,
          'catalogDeserialization',
        ).where((record) => record['event'] == 'end'),
        contains(
          isA<Map<String, dynamic>>().having(
            (record) => record['athleteCount'],
            'athlete count',
            1,
          ),
        ),
      );
      expect(
        _withOperation(records, 'catalog'),
        contains(
          isA<Map<String, dynamic>>()
              .having((record) => record['event'], 'event', 'snapshot')
              .having((record) => record['temperature'], 'temperature', 'warm')
              .having((record) => record['athleteCount'], 'athlete count', 1),
        ),
      );
      final traceText = lines.join('\n');
      expect(traceText, isNot(contains(_playerId)));
      expect(traceText, isNot(contains(_playerName)));
    },
  );
}
