import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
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

Future<MarketState> _load(_ControlledMarketService service) async {
  final bloc = MarketBloc(
    marketService: service,
    authService: _FakeAuthService(),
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
      final state = await _load(
        _ControlledMarketService(
          roster: Future.value([_player]),
          catalog: Future.value([_player]),
          completed: Future.value(false),
        ),
      );

      expect(state.status, MarketStatus.initial);
      expect(state.draft.players, [_player]);
      expect(state.allPlayers, [_player]);
    },
  );

  test('empty: liste vuote terminano nello stato iniziale', () async {
    final state = await _load(
      _ControlledMarketService(
        roster: Future.value(const []),
        catalog: Future.value(const []),
        completed: Future.value(false),
      ),
    );

    expect(state.status, MarketStatus.initial);
    expect(state.draft.players, isEmpty);
    expect(state.allPlayers, isEmpty);
  });

  test('error: un errore roster termina nello stato error', () async {
    final state = await _load(
      _ControlledMarketService(
        roster: Future<List<PlayerModel>>.delayed(
          Duration.zero,
          () => throw StateError('roster non leggibile'),
        ),
        catalog: Future.value(const []),
        completed: Future.value(false),
      ),
    );

    expect(state.status, MarketStatus.error);
    expect(state.errorMessage, contains('roster non leggibile'));
  });

  test('offline: unavailable sul catalogo termina nello stato error', () async {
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
    );

    expect(state.status, MarketStatus.error);
    expect(state.errorMessage, contains('unavailable'));
  });

  test('diagnosi B02: roster irrisolto mantiene loading', () async {
    final roster = Completer<List<PlayerModel>>();
    final service = _ControlledMarketService(
      roster: roster.future,
      catalog: Future.value(const []),
      completed: Future.value(false),
    );
    final bloc = MarketBloc(
      marketService: service,
      authService: _FakeAuthService(),
    );

    bloc.add(LoadMarketDraft());
    await _waitFor(() => service.calls.contains('roster'));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(bloc.state.status, MarketStatus.loading);
    expect(service.calls, ['roster']);

    roster.complete(const []);
    await _waitFor(() => bloc.state.status != MarketStatus.loading);
    await bloc.close();
  });

  test('diagnosi B02: catalogo irrisolto mantiene loading', () async {
    final catalog = Completer<List<PlayerModel>>();
    final service = _ControlledMarketService(
      roster: Future.value(const []),
      catalog: catalog.future,
      completed: Future.value(false),
    );
    final bloc = MarketBloc(
      marketService: service,
      authService: _FakeAuthService(),
    );
    bloc.add(LoadMarketDraft());
    await _waitFor(() => service.calls.contains('catalog'));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(bloc.state.status, MarketStatus.loading);
    expect(service.calls, ['roster', 'catalog']);

    catalog.complete(const []);
    await _waitFor(() => bloc.state.status != MarketStatus.loading);
    await bloc.close();
  });

  test(
    'diagnosi B02: controllo completamento irrisolto mantiene loading',
    () async {
      final completed = Completer<bool>();
      final service = _ControlledMarketService(
        roster: Future.value(const []),
        catalog: Future.value(const []),
        completed: completed.future,
      );
      final bloc = MarketBloc(
        marketService: service,
        authService: _FakeAuthService(),
      );

      bloc.add(LoadMarketDraft());
      await _waitFor(() => service.calls.contains('completed'));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(bloc.state.status, MarketStatus.loading);
      expect(service.calls, ['roster', 'catalog', 'completed']);

      completed.complete(false);
      await _waitFor(() => bloc.state.status != MarketStatus.loading);
      await bloc.close();
    },
  );
}
