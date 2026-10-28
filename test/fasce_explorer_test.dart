import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/services/fascia_config.dart';
import 'package:fyp/core/widgets/fascia_badge.dart';
import 'package:fyp/features/profile/widgets/fasce_explorer.dart';

Future<void> _apri(WidgetTester tester, {double width = 375}) async {
  tester.view.physicalSize = Size(width, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    const MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: FasceExplorer())),
    ),
  );
}

String _risultato(WidgetTester tester) =>
    tester.widget<FasciaBadge>(find.byType(FasciaBadge)).fascia;

void main() {
  testWidgets('every fascia has a separate 48dp tap target', (tester) async {
    await _apri(tester);
    for (final f in fasceUfficiali.maschili) {
      final size = tester.getSize(find.byKey(Key('fasce-seg-${f.label}')));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    }
  });

  testWidgets('reduced motion makes interactive fascia changes immediate', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(body: SingleChildScrollView(child: FasceExplorer())),
        ),
      ),
    );
    for (final animation in tester.widgetList<AnimatedContainer>(
      find.byType(AnimatedContainer),
    )) {
      expect(animation.duration, Duration.zero);
    }
    await tester.ensureVisible(find.byKey(const Key('fasce-seg-4.1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('fasce-seg-4.1')));
    await tester.pump();
    expect(_risultato(tester), '4.1');
  });

  testWidgets('parte dal rank 57 maschile: fascia 2.3, spiegata', (
    tester,
  ) async {
    await _apri(tester);
    expect(_risultato(tester), '2.3');
    expect(find.text('Al rank 57 un uomo è in fascia 2.3.'), findsOneWidget);
    expect(find.textContaining('la terza fascia della 2ª'), findsOneWidget);
    expect(
      find.textContaining('per le donne la 2.3 va da 36 a 50'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('un segmento per fascia, per ogni sesso', (tester) async {
    await _apri(tester);
    for (final f in fasceUfficiali.maschili) {
      expect(find.byKey(Key('fasce-seg-${f.label}')), findsOneWidget);
    }
    await tester.tap(find.text('Donne'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('fasce-seg-2.4')), findsNothing);
    for (final f in fasceUfficiali.femminili) {
      expect(find.byKey(Key('fasce-seg-${f.label}')), findsOneWidget);
    }
  });

  testWidgets('passando alle donne lo stesso rank cade nella loro fascia', (
    tester,
  ) async {
    await _apri(tester);
    await tester.tap(find.text('Donne'));
    await tester.pumpAndSettle();
    // Rank 57 fra le donne: 3.1 (51–80).
    expect(_risultato(tester), '3.1');
    expect(find.text('Al rank 57 una donna è in fascia 3.1.'), findsOneWidget);
  });

  testWidgets('toccare un segmento porta al suo primo rank', (tester) async {
    await _apri(tester);
    await tester.ensureVisible(find.byKey(const Key('fasce-seg-4.1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('fasce-seg-4.1')));
    await tester.pumpAndSettle();
    expect(_risultato(tester), '4.1');
    expect(find.text('Al rank 453 un uomo è in fascia 4.1.'), findsOneWidget);
  });

  testWidgets("una fascia che manca all'altro sesso lo dice", (tester) async {
    await _apri(tester);
    await tester.ensureVisible(find.byKey(const Key('fasce-seg-3.4')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('fasce-seg-3.4')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('fra le donne la 3.4 non esiste'),
      findsOneWidget,
    );
  });

  testWidgets('più e meno scorrono il rank e passano il confine', (
    tester,
  ) async {
    await _apri(tester);
    await tester.ensureVisible(find.byKey(const Key('fasce-seg-2.3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('fasce-seg-2.3')));
    await tester.pumpAndSettle();
    expect(_risultato(tester), '2.3');
    await tester.tap(find.byKey(const Key('fasce-meno')));
    await tester.pumpAndSettle();
    // 41 → 40: si esce dalla 2.3 e si entra nella 2.2.
    expect(_risultato(tester), '2.2');
    await tester.tap(find.byKey(const Key('fasce-piu')));
    await tester.pumpAndSettle();
    expect(_risultato(tester), '2.3');
  });

  testWidgets("lo slider in fondo arriva all'ultimo rank del listone", (
    tester,
  ) async {
    await _apri(tester);
    await tester.drag(
      find.byKey(const Key('fasce-slider')),
      const Offset(2000, 0),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('fasce-rank')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('fasce-rank'))).data,
      '${fasceUfficiali.maxRankFor('M')}',
    );
    expect(_risultato(tester), '4.1');
  });

  testWidgets('su schermo stretto non trabocca', (tester) async {
    await _apri(tester, width: 320);
    expect(tester.takeException(), isNull);
  });
}
