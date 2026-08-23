import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/giornata_score_model.dart';
import 'package:fyp/core/widgets/vote_badge.dart';
import 'package:fyp/features/scores/widgets/pagella_widgets.dart';
import 'package:fyp/features/scores/widgets/voto_breakdown_widgets.dart';

void main() {
  group('VotoDeltaChip', () {
    testWidgets('mostra segno testuale e semantica per bonus, malus e zero', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                VotoDeltaChip(delta: 1.5),
                VotoDeltaChip(delta: -1),
                VotoDeltaChip(delta: 0),
              ],
            ),
          ),
        ),
      );

      expect(find.text('▲ +1,5'), findsOneWidget);
      expect(find.text('▼ −1'), findsOneWidget);
      expect(find.text('0'), findsOneWidget);
      expect(find.bySemanticsLabel('Bonus totale più 1,5'), findsOneWidget);
      expect(find.bySemanticsLabel('Malus totale meno 1'), findsOneWidget);
      expect(find.bySemanticsLabel('Nessun bonus o malus'), findsOneWidget);
    });

    testWidgets('testo piccolo ha contrasto WCAG di almeno 4,5 a 1', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            backgroundColor: Colors.white,
            body: Column(
              children: [
                VotoDeltaChip(key: Key('bonus'), delta: 1.5),
                VotoDeltaChip(key: Key('malus'), delta: -1),
                VotoDeltaChip(key: Key('zero'), delta: 0),
              ],
            ),
          ),
        ),
      );

      for (final key in const ['bonus', 'malus', 'zero']) {
        final chip = find.byKey(Key(key));
        final text = tester.widget<Text>(
          find.descendant(of: chip, matching: find.byType(Text)),
        );
        final container = tester.widget<Container>(
          find.descendant(of: chip, matching: find.byType(Container)),
        );
        final decoration = container.decoration! as BoxDecoration;
        final background = Color.alphaBlend(decoration.color!, Colors.white);
        final ratio = _contrastRatio(text.style!.color!, background);

        expect(
          ratio,
          greaterThanOrEqualTo(4.5),
          reason: 'Il chip $key usa testo 13px e richiede contrasto WCAG AA',
        );
      }
    });
  });

  group('VotoBreakdownSummary', () {
    testWidgets('senza breakdown mostra soltanto il voto autoritativo', (
      tester,
    ) async {
      const slot = ScoreDetail(playerId: 'p1', votoFinale: 8.5);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: VotoBreakdownSummary(slot: slot)),
        ),
      );

      expect(find.byType(VoteBadge), findsOneWidget);
      expect(find.text('8,5'), findsOneWidget);
      expect(find.byType(VotoDeltaChip), findsNothing);
    });

    testWidgets('con breakdown affianca al voto il delta totale', (
      tester,
    ) async {
      final slot = ScoreDetail(
        playerId: 'p1',
        votoFinale: 8,
        breakdown: VotoBreakdown(
          base: 6.5,
          eventi: const [],
          preArrotondamento: 8,
          delta: 1.5,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: VotoBreakdownSummary(slot: slot)),
        ),
      );

      expect(find.byType(VoteBadge), findsOneWidget);
      expect(find.byType(VotoDeltaChip), findsOneWidget);
      expect(find.text('▲ +1,5'), findsOneWidget);
      expect(find.bySemanticsLabel('Bonus totale più 1,5'), findsOneWidget);
    });
  });

  group('showVotoBreakdownSheet', () {
    testWidgets('legacy spiega il fallback senza inventare il calcolo', (
      tester,
    ) async {
      const slot = ScoreDetail(playerId: 'legacy', votoFinale: 8.5);

      await _openSheet(tester, slot);

      expect(
        find.text(
          'Il dettaglio di bonus e malus non è disponibile per questa giornata.',
        ),
        findsOneWidget,
      );
      expect(find.text('Voto base'), findsNothing);
      expect(find.text('EVENTI'), findsNothing);
      expect(find.text('Subtotale pre-arrotondamento'), findsNothing);
      expect(find.text('Arrotondamento'), findsNothing);
      expect(find.text('Voto finale'), findsOneWidget);
      expect(find.byType(VoteBadge), findsOneWidget);
      expect(find.text('8,5'), findsOneWidget);
    });

    testWidgets('mostra tutti i dati autoritativi del breakdown', (
      tester,
    ) async {
      final slot = ScoreDetail(
        playerId: 'p1',
        votoFinale: 7,
        breakdown: VotoBreakdown(
          base: 6,
          eventi: const [
            VotoEvento(
              codice: 'vittoria_inattesa',
              label: 'Vittoria inattesa',
              valore: 1.5,
            ),
            VotoEvento(
              codice: 'penalita',
              label: 'Penalità',
              valore: -0.5,
              moltiplicatore: 2,
            ),
          ],
          preArrotondamento: 6.5,
          delta: 2,
        ),
      );

      await _openSheet(tester, slot);

      expect(find.text('Voto base'), findsOneWidget);
      expect(find.text('6'), findsOneWidget);
      expect(find.text('Vittoria inattesa'), findsOneWidget);
      expect(find.text('▲ +1,5'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Bonus evento Vittoria inattesa più 1,5'),
        findsOneWidget,
      );
      expect(find.text('Penalità'), findsOneWidget);
      expect(find.text('▼ −0,5'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Malus evento Penalità meno 0,5'),
        findsOneWidget,
      );
      expect(find.text('× 2'), findsOneWidget);
      expect(find.text('Subtotale pre-arrotondamento'), findsOneWidget);
      expect(find.text('6,5'), findsOneWidget);
      expect(find.text('Arrotondamento'), findsOneWidget);
      expect(find.text('▲ +0,5'), findsOneWidget);
      expect(find.bySemanticsLabel('Arrotondamento più 0,5'), findsOneWidget);
      expect(find.text('Voto finale'), findsOneWidget);
      expect(find.byType(VoteBadge), findsOneWidget);
      // La pastiglia canonica scrive sempre un decimale con la virgola: il
      // voto finale 7 si legge "7,0", non "7".
      expect(find.text('7,0'), findsOneWidget);
    });

    testWidgets('mantiene visibili tutti i badge di stato', (tester) async {
      final slot = ScoreDetail(
        playerId: 'subentrato',
        titolareId: 'titolare',
        votoFinale: 4,
        sostituito: true,
        votoPolitico: true,
        overrideVoto: true,
        breakdown: VotoBreakdown(
          base: 4,
          eventi: const [],
          preArrotondamento: 4,
          delta: 0,
        ),
      );

      await _openSheet(tester, slot);

      expect(find.byType(PagellaBadge), findsNWidgets(3));
      expect(
        find.text('Subentrato per titolare').hitTestable(),
        findsOneWidget,
      );
      expect(
        find.text('Voto politico: nessun sostituto idoneo').hitTestable(),
        findsOneWidget,
      );
      expect(
        find.text("Voto assegnato d'ufficio dall'admin").hitTestable(),
        findsOneWidget,
      );
    });

    testWidgets('è scrollabile e non va in overflow a 320×568', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final slot = ScoreDetail(
        playerId: 'p1',
        titolareId: 'titolare-con-un-nome-molto-lungo',
        votoFinale: 9,
        sostituito: true,
        overrideVoto: true,
        breakdown: VotoBreakdown(
          base: 6,
          eventi: List.generate(
            8,
            (index) => VotoEvento(
              codice: 'evento_$index',
              label: 'Evento bonus con descrizione estesa numero $index',
              valore: 0.25,
              moltiplicatore: index.isEven ? 2 : null,
            ),
          ),
          preArrotondamento: 8.75,
          delta: 2.75,
        ),
      );

      await _openSheet(tester, slot);

      expect(find.byType(Scrollable), findsWidgets);
      expect(tester.takeException(), isNull);

      await tester.drag(find.byType(Scrollable).last, const Offset(0, -300));
      await tester.pump(const Duration(milliseconds: 300));

      await tester.scrollUntilVisible(
        find.text('Voto finale'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.takeException(), isNull);
      expect(find.text('Voto finale').hitTestable(), findsOneWidget);
    });
  });
}

Future<void> _openSheet(WidgetTester tester, ScoreDetail slot) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => showVotoBreakdownSheet(context, slot),
            child: const Text('Apri'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Apri'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

double _contrastRatio(Color foreground, Color background) {
  final foregroundLuminance = foreground.computeLuminance();
  final backgroundLuminance = background.computeLuminance();
  final lighter = foregroundLuminance > backgroundLuminance
      ? foregroundLuminance
      : backgroundLuminance;
  final darker = foregroundLuminance > backgroundLuminance
      ? backgroundLuminance
      : foregroundLuminance;
  return (lighter + 0.05) / (darker + 0.05);
}
