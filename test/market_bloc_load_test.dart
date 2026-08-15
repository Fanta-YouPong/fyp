import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/diagnostics/market_load_trace.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/services/auth_service.dart';
import 'package:fyp/core/services/market_service.dart';
import 'package:fyp/features/market/bloc/market_bloc.dart';
import 'package:fyp/features/market/bloc/market_event.dart';
import 'package:fyp/features/market/bloc/market_state.dart';

class _FakeUser implements User {
  @override
  String get uid => 'market-load-user';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuthService implements AuthService {
  final User user = _FakeUser();

  @override
  User? get currentUser => user;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ControlledMarketService implements MarketService {
  _ControlledMarketService({
    required this.roster,
    required this.catalog,
    required this.completed,
  });

  final Future<List<PlayerModel>> roster;
  final Future<List<PlayerModel>> catalog;
  final Future<bool> completed;
  final calls = <String>[];

  @override
  Future<List<PlayerModel>> getUserRoster(String uid) {
    calls.add('roster');
    return roster;
  }

  @override
  Future<List<PlayerModel>> getAllActivePlayers() {
    calls.add('catalog');
    return catalog;
  }

  @override
  Future<bool> isRosterCompleted(String uid) {
    calls.add('completed');
    return completed;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _waitFor(bool Function() condition) async {
  for (var attempt = 0; attempt < 50; attempt++) {
    if (condition()) return;
    await Future<void>.delayed(const Duration(milliseconds: 1));
  }
  expect(condition(), isTrue, reason: 'condizione asincrona non raggiunta');
}

final _player = PlayerModel(
  id: 'player-1',
  nome: 'Giocatore Uno',
  categoria: 1,
  rank: 1,
  prezzo: 10,
  punteggioMedio: 6,
  sesso: 'M',
  dataNascita: DateTime(2000),
  avatarUrl: '',
);

MarketLoadTrace _trace(List<String> records) => MarketLoadTrace.enabledForTest(
  runId: 'market-bloc-run',
  nowMicros: () => 0,
  writeLine: records.add,
);

Map<String, dynamic> _record(String line) =>
    jsonDecode(line.substring('[market-trace] '.length))
        as Map<String, dynamic>;

List<String> _events(List<String> records) => records.map((line) {
  final record = _record(line);
  final state = record['state'];
  return '${record['event']}:${record['phase']}:${record['operation']}'
      '${state == null ? '' : ':$state'}';
}).toList();

Future<MarketState> _load(
  _ControlledMarketService service, {
  MarketLoadTrace? trace,
}) async {
  final bloc = MarketBloc(
    marketService: service,
    authService: _FakeAuthService(),
    trace: trace,
  );
  bloc.add(LoadMarketDraft());
  await _waitFor(() => service.calls.isNotEmpty);
  await _waitFor(() => bloc.state.status != MarketStatus.loading);
  final result = bloc.state;
  await bloc.close();
  return result;
}

void main() {
  test(
    'success: roster e catalogo vengono esposti nello stato iniziale',
    () async {
      final records = <String>[];
      final state = await _load(
        _ControlledMarketService(
          roster: Future.value([_player]),
          catalog: Future.value([_player]),
          completed: Future.value(false),
        ),
        trace: _trace(records),
      );

      expect(state.status, MarketStatus.initial);
      expect(state.draft.players, [_player]);
      expect(state.allPlayers, [_player]);
      expect(_events(records), [
        'start:bloc:loadMarketDraft',
        'snapshot:bloc:blocTransition:loading',
        'start:query:userRoster',
        'end:query:userRoster',
        'start:query:catalog',
        'end:query:catalog',
        'start:query:rosterCompleted',
        'end:query:rosterCompleted',
        'snapshot:bloc:blocTransition:initial',
        'end:bloc:loadMarketDraft',
      ]);
      expect(_record(records[3])['athleteCount'], 1);
      expect(_record(records[5])['athleteCount'], 1);
    },
  );

  test('empty: liste vuote terminano nello stato iniziale', () async {
    final records = <String>[];
    final state = await _load(
      _ControlledMarketService(
        roster: Future.value(const []),
        catalog: Future.value(const []),
        completed: Future.value(false),
      ),
      trace: _trace(records),
    );

    expect(state.status, MarketStatus.initial);
    expect(state.draft.players, isEmpty);
    expect(state.allPlayers, isEmpty);
    expect(_record(records[3])['athleteCount'], 0);
    expect(_record(records[5])['athleteCount'], 0);
  });

  test('error: un errore roster termina nello stato loadError', () async {
    final records = <String>[];
    final state = await _load(
      _ControlledMarketService(
        roster: Future<List<PlayerModel>>.delayed(
          Duration.zero,
          () => throw StateError('roster non leggibile'),
        ),
        catalog: Future.value(const []),
        completed: Future.value(false),
      ),
      trace: _trace(records),
    );

    expect(state.status, MarketStatus.loadError);
    expect(state.errorMessage, contains('roster non leggibile'));
    final error = _record(records[3]);
    expect(error['event'], 'error');
    expect(error['operation'], 'userRoster');
    expect(error['errorCategory'], 'unknown');
    expect(jsonEncode(error), isNot(contains('roster non leggibile')));
    expect(_events(records)[4], 'snapshot:bloc:blocTransition:loadError');
    expect(_events(records).last, 'error:bloc:loadMarketDraft');
  });

  test(
    'offline: unavailable sul catalogo termina nello stato loadError',
    () async {
      final records = <String>[];
      final state = await _load(
        _ControlledMarketService(
          roster: Future.value(const []),
          catalog: Future<List<PlayerModel>>.delayed(
            Duration.zero,
            () => throw FirebaseException(
              plugin: 'cloud_firestore',
              code: 'unavailable',
              message: 'rete non disponibile',
            ),
          ),
          completed: Future.value(false),
        ),
        trace: _trace(records),
      );

      expect(state.status, MarketStatus.loadError);
      expect(state.errorMessage, contains('unavailable'));
      final error = _record(records[5]);
      expect(error['event'], 'error');
      expect(error['operation'], 'catalog');
      expect(error['errorCategory'], 'unavailable');
      expect(jsonEncode(error), isNot(contains('rete non disponibile')));
      expect(_events(records)[6], 'snapshot:bloc:blocTransition:loadError');
      expect(_events(records).last, 'error:bloc:loadMarketDraft');
    },
  );

  test('diagnosi B02: roster irrisolto mantiene loading', () async {
    final records = <String>[];
    final roster = Completer<List<PlayerModel>>();
    final service = _ControlledMarketService(
      roster: roster.future,
      catalog: Future.value(const []),
      completed: Future.value(false),
    );
    final bloc = MarketBloc(
      marketService: service,
      authService: _FakeAuthService(),
      trace: _trace(records),
    );

    bloc.add(LoadMarketDraft());
    await _waitFor(() => service.calls.contains('roster'));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(bloc.state.status, MarketStatus.loading);
    expect(service.calls, ['roster']);
    expect(_events(records), [
      'start:bloc:loadMarketDraft',
      'snapshot:bloc:blocTransition:loading',
      'start:query:userRoster',
    ]);

    roster.complete(const []);
    await _waitFor(() => bloc.state.status != MarketStatus.loading);
    await bloc.close();
  });

  test('diagnosi B02: catalogo irrisolto mantiene loading', () async {
    final records = <String>[];
    final catalog = Completer<List<PlayerModel>>();
    final service = _ControlledMarketService(
      roster: Future.value(const []),
      catalog: catalog.future,
      completed: Future.value(false),
    );
    final bloc = MarketBloc(
      marketService: service,
      authService: _FakeAuthService(),
      trace: _trace(records),
    );
    bloc.add(LoadMarketDraft());
    await _waitFor(() => service.calls.contains('catalog'));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(bloc.state.status, MarketStatus.loading);
    expect(service.calls, ['roster', 'catalog']);
    expect(_events(records), [
      'start:bloc:loadMarketDraft',
      'snapshot:bloc:blocTransition:loading',
      'start:query:userRoster',
      'end:query:userRoster',
      'start:query:catalog',
    ]);

    catalog.complete(const []);
    await _waitFor(() => bloc.state.status != MarketStatus.loading);
    await bloc.close();
  });

  test(
    'diagnosi B02: controllo completamento irrisolto mantiene loading',
    () async {
      final records = <String>[];
      final completed = Completer<bool>();
      final service = _ControlledMarketService(
        roster: Future.value(const []),
        catalog: Future.value(const []),
        completed: completed.future,
      );
      final bloc = MarketBloc(
        marketService: service,
        authService: _FakeAuthService(),
        trace: _trace(records),
      );

      bloc.add(LoadMarketDraft());
      await _waitFor(() => service.calls.contains('completed'));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(bloc.state.status, MarketStatus.loading);
      expect(service.calls, ['roster', 'catalog', 'completed']);
      expect(_events(records), [
        'start:bloc:loadMarketDraft',
        'snapshot:bloc:blocTransition:loading',
        'start:query:userRoster',
        'end:query:userRoster',
        'start:query:catalog',
        'end:query:catalog',
        'start:query:rosterCompleted',
      ]);

      completed.complete(false);
      await _waitFor(() => bloc.state.status != MarketStatus.loading);
      await bloc.close();
    },
  );
}
