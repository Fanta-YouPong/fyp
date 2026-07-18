import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/router/scaffold_with_nav_bar.dart';
import 'package:go_router/go_router.dart';

void main() {
  test('leaving Team resets its deep link before opening another branch', () {
    expect(
      bottomNavigationActions(currentIndex: 1, targetIndex: 0),
      [(index: 1, initialLocation: true), (index: 0, initialLocation: false)],
    );
  });

  test('normal Team tab always opens its initial /team location', () {
    expect(
      bottomNavigationActions(currentIndex: 0, targetIndex: 1),
      [(index: 1, initialLocation: true)],
    );
  });

  test('other branches keep restore-on-switch and reset-on-retap behavior', () {
    expect(
      bottomNavigationActions(currentIndex: 2, targetIndex: 3),
      [(index: 3, initialLocation: false)],
    );
    expect(
      bottomNavigationActions(currentIndex: 2, targetIndex: 2),
      [(index: 2, initialLocation: true)],
    );
  });

  testWidgets('Team tab resets query and the same deep link can open again', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, __, shell) =>
              ScaffoldWithNavBar(navigationShell: shell),
          branches: [
            _branch('/home', 'Home page'),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/team',
                  builder: (_, state) => Text(
                    'Team ${state.uri.queryParameters['giornata'] ?? 'current'}',
                  ),
                ),
              ],
            ),
            _branch('/market', 'Market page'),
            _branch('/leaderboard', 'Leaderboard page'),
            _branch('/profile', 'Profile page'),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    router.go('/team?giornata=g03');
    await tester.pumpAndSettle();
    expect(find.text('Team g03'), findsOneWidget);

    await tester.tap(find.text('Home').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Squadra'));
    await tester.pumpAndSettle();
    expect(find.text('Team current'), findsOneWidget);

    await tester.tap(find.text('Home').last);
    await tester.pumpAndSettle();
    router.go('/team?giornata=g03');
    await tester.pumpAndSettle();
    expect(find.text('Team g03'), findsOneWidget);
  });
}

StatefulShellBranch _branch(String path, String label) => StatefulShellBranch(
      routes: [GoRoute(path: path, builder: (_, __) => Text(label))],
    );
