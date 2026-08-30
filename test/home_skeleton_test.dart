import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/widgets/skeletons.dart';
import 'package:fyp/core/theme/app_tokens.dart';
import 'package:fyp/core/widgets/page_header.dart';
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

  testWidgets('la testata finta è alta ESATTAMENTE come quella vera', (
    tester,
  ) async {
    // Uno scheletro che non combacia produce il salto che esiste per evitare.
    // La testata vera è una PageHeader con questi parametri (home_dashboard):
    // se qualcuno cambia gli uni senza gli altri, questo test lo dice.
    const padding = EdgeInsets.fromLTRB(AppLayout.pagePadding, 6, 6, 14);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PageHeader(
            gap: 14,
            padding: padding,
            leading: SizedBox(width: 52, height: 52),
            title: 'Oggi',
            subtitle: 'La mia squadra',
            prominentSubtitle: true,
            trailing: SizedBox(width: 40, height: 40),
          ),
        ),
      ),
    );
    final altezzaVera = tester.getSize(find.byType(PageHeader)).height;

    await monta(tester);
    // La testata dello scheletro è il primo DecoratedBox della colonna.
    final altezzaFinta = tester
        .getSize(
          find
              .descendant(
                of: find.byType(HomeSkeleton),
                matching: find.byType(DecoratedBox),
              )
              .first,
        )
        .height;

    expect(altezzaFinta, altezzaVera);
  });

  testWidgets('il corpo riserva le stesse SEI posizioni della Home vera', (
    tester,
  ) async {
    // La colonna vera ha sei figli, due dei quali si riducono a nulla in
    // regime normale — ma `spacing` conta lo spazio comunque. Ometterli
    // sposterebbe tutto il resto in su di 24 px all'arrivo dei dati.
    await monta(tester);

    final colonne = tester.widgetList<Column>(
      find.descendant(
        of: find.byType(HomeSkeleton),
        matching: find.byType(Column),
      ),
    );
    final corpo = colonne.firstWhere(
      (c) => c.spacing == AppSpacing.md && c.children.length > 2,
      orElse: () => throw StateError('colonna del corpo non trovata'),
    );

    expect(corpo.children, hasLength(6));
  });

  testWidgets('a 320 px non va in overflow', (tester) async {
    await monta(tester, schermo: const Size(320, 640));

    expect(tester.takeException(), isNull);
  });
}
