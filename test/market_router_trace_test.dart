import 'dart:async';
import 'dart:convert';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/account_status/account_status_notifier.dart';
import 'package:fyp/core/app_mode/app_mode_notifier.dart';
import 'package:fyp/core/diagnostics/market_load_trace.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/router/app_router.dart';
import 'package:fyp/core/router/auth_notifier.dart';
import 'package:fyp/core/services/auth_service.dart';
import 'package:fyp/core/services/market_service.dart';

class _FakeUser implements User {
  @override
  String get uid => 'router-trace-user';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuthService implements AuthService {
  @override
  User? get currentUser => _FakeUser();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ReadyAuthNotifier extends AuthNotifier {
  _ReadyAuthNotifier()
    : super(
        uidStream: const Stream.empty(),
        readProfileState: (_) async => StatoProfilo.pronto,
        readAdminClaim: ({required forza}) async => false,
      );

  @override
  bool get initialized => true;

  @override
  bool get isLoggedIn => true;

  @override
  bool get needsOnboarding => false;

  @override
  bool get isAdmin => false;
}

class _IdleFirebaseAuth implements FirebaseAuth {
  @override
  Stream<User?> authStateChanges() => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ControlledMarketService implements MarketService {
  _ControlledMarketService(this.roster);

  final Completer<List<PlayerModel>> roster;
  final calls = <String>[];

  @override
  Future<List<PlayerModel>> getUserRoster(String uid) {
    calls.add('roster');
    return roster.future;
  }

  @override
  Future<List<PlayerModel>> getAllActivePlayers() async {
    calls.add('catalog');
    return const [];
  }

  @override
  Future<bool> isRosterCompleted(String uid) async {
    calls.add('completed');
    return false;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Map<String, dynamic> _record(String line) =>
    jsonDecode(line.substring('[market-trace] '.length))
        as Map<String, dynamic>;

Future<void> _pumpUntil(WidgetTester tester, bool Function() condition) async {
  for (var attempt = 0; attempt < 50; attempt++) {
    if (condition()) return;
    await tester.pump();
  }
  expect(condition(), isTrue, reason: 'widget condition was not reached');
}

void main() {
  testWidgets(
    'a non-redirecting refresh keeps one market route trace lifecycle',
    (tester) async {
      final auth = _ReadyAuthNotifier();
      final appMode = AppModeNotifier(
        autenticato: const Stream.empty(),
        sorgenteConfig: () => const Stream.empty(),
      );
      final accountStatus = AccountStatusNotifier(
        auth: _IdleFirebaseAuth(),
        firestore: FakeFirebaseFirestore(),
      );
      final roster = Completer<List<PlayerModel>>();
      final service = _ControlledMarketService(roster);
      final lines = <String>[];
      var traceCount = 0;
      var serviceCount = 0;
      MarketLoadTrace? lifecycleTrace;
      MarketLoadTrace? serviceTrace;

      final router = createRouterForTest(
        auth,
        appMode,
        accountStatus,
        marketTraceFactory: () {
          traceCount++;
          return lifecycleTrace = MarketLoadTrace.enabledForTest(
            runId: 'router-run-$traceCount',
            nowMicros: () => 0,
            writeLine: lines.add,
          );
        },
        marketServiceFactory: (trace) {
          serviceCount++;
          serviceTrace = trace;
          return service;
        },
        marketInfoStream: const Stream.empty(),
      );
      addTearDown(() {
        if (!roster.isCompleted) roster.complete(const []);
        router.dispose();
        accountStatus.dispose();
        appMode.dispose();
        auth.dispose();
      });

      router.go('/market');
      await tester.pumpWidget(
        AuthServiceScope(
          service: _FakeAuthService(),
          child: AppModeScope(
            notifier: appMode,
            child: MaterialApp.router(routerConfig: router),
          ),
        ),
      );
      await _pumpUntil(tester, () => service.calls.contains('roster'));

      router.go('/market?refresh=1');
      await tester.pump();
      expect(router.routeInformationProvider.value.uri.path, '/market');

      roster.complete(const []);
      await _pumpUntil(
        tester,
        () => lines
            .map(_record)
            .any((record) => record['operation'] == 'meaningfulRender'),
      );

      final records = lines.map(_record).toList();
      final runIds = records.map((record) => record['runId']).toSet();
      final dispatches = records.where(
        (record) =>
            record['operation'] == 'loadMarketDraft' &&
            record['event'] == 'snapshot',
      );
      final routeEntries = records.where(
        (record) => record['operation'] == 'route',
      );
      final meaningfulRenders = records.where(
        (record) => record['operation'] == 'meaningfulRender',
      );

      expect(runIds, {'router-run-1'});
      expect(traceCount, 1);
      expect(serviceCount, 1);
      expect(serviceTrace, same(lifecycleTrace));
      expect(routeEntries, hasLength(1));
      expect(dispatches, hasLength(1));
      expect(meaningfulRenders, hasLength(1));
      expect(service.calls, ['roster', 'catalog', 'completed']);
    },
  );
}
