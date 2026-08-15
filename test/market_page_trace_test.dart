import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/diagnostics/market_load_trace.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/services/auth_service.dart';
import 'package:fyp/core/services/market_service.dart';
import 'package:fyp/features/market/bloc/market_bloc.dart';
import 'package:fyp/features/market/bloc/market_event.dart';
import 'package:fyp/features/market/market_page.dart';

class _FakeUser implements User {
  @override
  String get uid => 'trace-test-user';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuthService implements AuthService {
  @override
  User? get currentUser => _FakeUser();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ControlledMarketService implements MarketService {
  _ControlledMarketService({required this.completed, this.error});

  final bool completed;
  final Object? error;

  @override
  Future<List<PlayerModel>> getUserRoster(String uid) async {
    if (error != null) throw error!;
    return const [];
  }

  @override
  Future<List<PlayerModel>> getAllActivePlayers() async => const [];

  @override
  Future<bool> isRosterCompleted(String uid) async => completed;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Map<String, dynamic> _record(String line) =>
    jsonDecode(line.substring('[market-trace] '.length))
        as Map<String, dynamic>;

void main() {
  testWidgets(
    'records page entry and one first meaningful render only after load',
    (tester) async {
      for (final scenario in [
        (completed: false, error: null, terminal: 'initial'),
        (completed: true, error: null, terminal: 'alreadyCompleted'),
        (
          completed: false,
          error: StateError('controlled failure'),
          terminal: 'loadError',
        ),
      ]) {
        final lines = <String>[];
        var now = 0;
        final trace = MarketLoadTrace.enabledForTest(
          runId: 'page-${scenario.terminal}',
          nowMicros: () => now += 1000,
          writeLine: lines.add,
        );
        final bloc = MarketBloc(
          marketService: _ControlledMarketService(
            completed: scenario.completed,
            error: scenario.error,
          ),
          authService: _FakeAuthService(),
          trace: trace,
        );
        addTearDown(bloc.close);

        await tester.pumpWidget(
          AuthServiceScope(
            service: _FakeAuthService(),
            child: MaterialApp(
              home: BlocProvider.value(
                value: bloc,
                child: MarketPage(
                  trace: trace,
                  marketInfoStream: const Stream.empty(),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(
          lines
              .map(_record)
              .where((record) => record['operation'] == 'meaningfulRender'),
          isEmpty,
          reason: 'the pre-load initial state is not a terminal render',
        );

        bloc.add(LoadMarketDraft());
        await tester.pumpAndSettle();

        final records = lines.map(_record).toList();
        final pageEntries = records.where(
          (record) => record['operation'] == 'pageEntry',
        );
        final renders = records.where(
          (record) => record['operation'] == 'meaningfulRender',
        );

        expect(pageEntries, hasLength(1));
        expect(renders, hasLength(1));
        expect(renders.single['state'], scenario.terminal);
        expect(renders.single['totalElapsedMs'], isA<int>());
        expect(
          records.indexOf(pageEntries.single),
          lessThan(records.indexOf(renders.single)),
        );
        expect(lines.join('\n'), isNot(contains('trace-test-user')));
        expect(lines.join('\n'), isNot(contains('controlled failure')));

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
    },
  );
}
