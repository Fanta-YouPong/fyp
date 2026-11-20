import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/features/leaderboard/rank_history_page.dart';
import 'package:fyp/features/profile/achievements_page.dart';

Widget _app(Widget page) => MaterialApp(
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: const TextScaler.linear(2), disableAnimations: true),
    child: child!,
  ),
  home: page,
);

void main() {
  testWidgets('grafico selezionabile su schermo piccolo con testo a 200%', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _app(
        RankHistoryPage(
          load: () async => [
            (round: 1, rank: 2, points: 43.0, runningPoints: 43.0, delta: null),
            (
              round: 2,
              rank: null,
              points: null,
              runningPoints: null,
              delta: null,
            ),
            (
              round: 3,
              rank: 1,
              points: 60.0,
              runningPoints: 103.0,
              delta: null,
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final primo = tester.getCenter(find.byTooltip('Giornata 3'));
    final secondo = tester.getCenter(find.byTooltip('Giornata 1'));
    expect(primo.dy, lessThan(secondo.dy));
    await tester.tap(find.byTooltip('Giornata 2'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Risultato non disponibile'), findsOneWidget);
    await tester.tap(find.text('Punti cumulati'));
    await tester.pumpAndSettle();
    expect(find.textContaining('prima dei macrobonus'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('riconoscimenti bloccati e ottenuti sono distinti nel testo', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _app(AchievementsPage(load: () async => {'firstLineup'})),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 di 7 ottenuti'), findsOneWidget);
    expect(find.textContaining('Ottenuto · Salva'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Esordio'), 180);
    expect(find.textContaining('Da ottenere ·'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
