import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/widgets/skeletons.dart';
import 'package:fyp/features/home/widgets/home_skeleton.dart';

Future<void> monta(WidgetTester tester, {Size? schermo}) async {
  if (schermo != null) {
    tester.view.physicalSize = schermo;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: HomeSkeleton())),
  );
  await tester.pump();
}

void main() {
  testWidgets('nessuno spinner: la forma della pagina, non un cerchio', (
    tester,
  ) async {
    await monta(tester);

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(SkeletonBox), findsWidgets);
  });

  testWidgets('la testata c\'è già, con avatar, titolo e campanella', (
    tester,
  ) async {
    // È la parte che NON dipende da alcuna lettura: se sparisse e riapparisse,
    // il contenuto sotto si sposterebbe sotto il dito di chi sta scorrendo.
    await monta(tester);

    final avatar = tester.widgetList<SkeletonBox>(find.byType(SkeletonBox));
    expect(
      avatar.any((b) => b.width == 52 && b.height == 52),
      isTrue,
      reason: 'lo spazio dell\'avatar è riservato',
    );
    expect(
      avatar.any((b) => b.height == 168),
      isTrue,
      reason: 'lo spazio della superficie di comando è riservato',
    );
  });

  testWidgets('non è animato: nessun frame in coda dopo il primo', (
    tester,
  ) async {
    // Lo scheletro è fermo per scelta di progetto: un luccichio costerebbe
    // un'animazione continua su una schermata che è di passaggio.
    await monta(tester);
    await tester.pump(const Duration(seconds: 1));

    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a 320 px non va in overflow', (tester) async {
    await monta(tester, schermo: const Size(320, 640));

    expect(tester.takeException(), isNull);
  });
}
