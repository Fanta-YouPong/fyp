import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/widgets/player_row_card.dart';
import 'package:fyp/core/widgets/skeletons.dart';

void main() {
  testWidgets('skeleton waits 300ms without changing its layout', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SkeletonBox(width: 140, height: 20)),
      ),
    );
    final size = tester.getSize(find.byType(SkeletonBox));
    expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 0);
    await tester.pump(const Duration(milliseconds: 299));
    expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 0);
    await tester.pump(const Duration(milliseconds: 1));
    expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 1);
    expect(tester.getSize(find.byType(SkeletonBox)), size);
  });

  testWidgets('disposing a fast loader cancels its timer', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SkeletonBox(height: 20)));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('player skeleton uses the real player row component', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SkeletonPlayerTile())),
    );
    expect(find.byType(PlayerRowCard), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });
}
