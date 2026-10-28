import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fyp/features/leaderboard/bloc/leaderboard_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/classifica_entry.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/services/connectivity_notifier.dart';
import 'package:fyp/features/leaderboard/leaderboard_page.dart';
import 'package:fyp/features/leaderboard/services/leaderboard_service.dart';

import '../leaderboard_bloc_test.dart' show FakeLeaderboardService;

class _Connection extends ConnectivityNotifier {
  StatoConnessione value = StatoConnessione.online;
  @override
  StatoConnessione get stato => value;
  void change(StatoConnessione next) {
    value = next;
    notifyListeners();
  }
}

void main() {
  testWidgets(
    'disposing during cached refresh completes without a stream error',
    (tester) async {
      final service = FakeLeaderboardService(
        giornate: [
          FantagiornataModel(
            id: 'g1',
            numero: 1,
            stato: StatoGiornata.calcolata,
          ),
        ],
        classifiche: const {
          'generale': ClassificaResult(
            entries: [
              ClassificaEntry(uid: 'u', rank: 1, punti: 42, username: 'Alice'),
            ],
            troncata: false,
          ),
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          home: LeaderboardPage(service: service, currentUserId: 'u'),
        ),
      );
      await tester.pumpAndSettle();
      service.response = Completer<ClassificaResult?>();
      final bloc = tester
          .element(find.byType(RefreshIndicator))
          .read<LeaderboardBloc>();
      final refresh = tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      var completed = false;
      refresh.then((_) => completed = true);
      await tester.pump();
      expect(service.chiamate['generale'], 2);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      service.response!.complete(null);
      await tester.pumpAndSettle();
      expect(bloc.isClosed, isTrue);
      // Bloc subscription cancellation crosses the fake-async boundary.
      // Allow one real event-loop turn before draining fake microtasks.
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      expect(completed, isTrue);
    },
  );

  testWidgets('rankings revalidate on resume and network recovery', (
    tester,
  ) async {
    final service = FakeLeaderboardService(
      giornate: [
        FantagiornataModel(id: 'g1', numero: 1, stato: StatoGiornata.calcolata),
      ],
      classifiche: const {
        'generale': ClassificaResult(
          entries: [
            ClassificaEntry(uid: 'u', rank: 1, punti: 42, username: 'Alice'),
          ],
          troncata: false,
        ),
      },
    );
    final connection = _Connection();
    await tester.pumpWidget(
      ConnectivityScope(
        notifier: connection,
        child: MaterialApp(
          home: LeaderboardPage(service: service, currentUserId: 'u'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(service.chiamate['generale'], 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(service.chiamate['generale'], 2);
    connection.change(StatoConnessione.offline);
    await tester.pump();
    connection.change(StatoConnessione.online);
    await tester.pumpAndSettle();
    expect(service.chiamate['generale'], 3);
    await tester.pumpWidget(const SizedBox());
    connection.dispose();
  });
}
