import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/widgets/app_bottom_sheet.dart';

void main() {
  Future<void> open(WidgetTester tester, {bool reduced = false}) async {
    tester.view.padding = const FakeViewPadding(bottom: 34);
    addTearDown(tester.view.resetPadding);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            disableAnimations: reduced,
            padding: const EdgeInsets.only(bottom: 34),
          ),
          child: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showAppBottomSheet<void>(
                  context: context,
                  builder: (_) =>
                      const SizedBox(height: 180, child: Text('Contenuto')),
                ),
                child: const Text('Apri'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Apri'));
    await tester.pumpAndSettle();
  }

  testWidgets('sheet has close control and preserves bottom safe area', (
    tester,
  ) async {
    await open(tester, reduced: true);
    expect(find.text('Contenuto'), findsOneWidget);
    final safe = tester.widgetList<SafeArea>(find.byType(SafeArea));
    expect(safe.any((s) => !s.top && s.bottom), isTrue);
    final sheetContext = tester.element(find.text('Contenuto'));
    final route = ModalRoute.of(sheetContext) as ModalBottomSheetRoute;
    expect(route.sheetAnimationStyle, AnimationStyle.noAnimation);
    expect(
      tester.getBottomRight(find.text('Contenuto')).dy,
      lessThanOrEqualTo(
        tester.view.physicalSize.height / tester.view.devicePixelRatio -
            34 / tester.view.devicePixelRatio,
      ),
    );
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.text('Contenuto'), findsNothing);
  });
  testWidgets('native drag dismisses the sheet', (tester) async {
    await open(tester);
    await tester.fling(find.byType(BottomSheet), const Offset(0, 400), 1400);
    await tester.pumpAndSettle();
    expect(find.text('Contenuto'), findsNothing);
  });
}
