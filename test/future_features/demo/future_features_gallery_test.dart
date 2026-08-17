import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/future_features/demo/future_features_gallery.dart';

void main() {
  testWidgets('gallery is explicitly isolated and has no actionable controls', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: FutureFeaturesGallery()));

    expect(find.text('Anteprima isolata · dati fittizi'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(ElevatedButton), findsNothing);
  });

  testWidgets('gallery does not overflow at 320 px and text scale 2', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(2)),
          child: FutureFeaturesGallery(),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('Leghe private'), 300);
    expect(find.text('Leghe private'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('Testa a testa'), 300);
    expect(find.text('Testa a testa'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('Notizie'), 300);
    expect(find.text('Notizie'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
