import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/giornata_score_model.dart';
import 'package:fyp/core/models/player_model.dart';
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

      expect(find.text('+1,5'), findsOneWidget);
      expect(find.text('−1'), findsOneWidget);
      expect(find.text('0'), findsOneWidget);
      expect(find.bySemanticsLabel('Arrotondamento più 1,5'), findsOneWidget);
      expect(find.bySemanticsLabel('Arrotondamento meno 1'), findsOneWidget);
      expect(find.bySemanticsLabel('Nessun arrotondamento'), findsOneWidget);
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
      expect(find.text('—'), findsOneWidget);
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
      expect(
        tester.getSize(find.byType(VoteBadge)),
        tester.getSize(find.byType(VotoDeltaChip)),
      );
      expect(find.text('+1,5'), findsOneWidget);
      expect(find.bySemanticsLabel('Arrotondamento più 1,5'), findsOneWidget);
    });
  });

  testWidgets('riquadri identici con delta negativo, zero e assente', (
    tester,
  ) async {
    for (final delta in [-0.125, 0.0, 0.25, null]) {
      final slot = ScoreDetail(
        playerId: 'p1',
        votoFinale: 4.5,
        breakdown: delta == null
            ? null
            : VotoBreakdown(
                base: 6,
                eventi: const [],
                preArrotondamento: 4.5 - delta,
                delta: delta,
              ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: VotoBreakdownSummary(slot: slot)),
        ),
      );
      if (delta != null) {
        expect(
          tester.getSize(find.byType(VoteBadge)),
          tester.getSize(find.byType(VotoDeltaChip)),
        );
      } else {
        expect(find.text('—'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'riepilogo aggrega i tavolini e distingue il campionato dal girone',
    (tester) async {
      final breakdown = VotoBreakdown(
        base: 6,
        preArrotondamento: 4.4,
        delta: .1,
        eventi: [
          for (var i = 0; i < 2; i++) ...[
            const VotoEvento(
              codice: 'sconfitta',
              label: 'Sconfitta — 4.1: 1 fascia/e sotto (a tavolino)',
              valore: -1,
            ),
            const VotoEvento(
              codice: 'coefficienteCampionato',
              label: 'Coefficiente C1M — 372166, 12/12',
              valore: .2,
              moltiplicatore: .8,
            ),
          ],
        ],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: VotoEventSummary(breakdown: breakdown)),
        ),
      );
      expect(find.text('2 × Sconfitta a tavolino'), findsOneWidget);
      expect(find.text('Coefficiente · C1 maschile ×0,8'), findsOneWidget);
      expect(find.textContaining('372166'), findsNothing);
      expect(find.textContaining('12/12'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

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
      expect(find.text('8,5'), findsOneWidget);
    });

    testWidgets('aggrega eventi e adeguamento e lascia aprire i dettagli', (
      tester,
    ) async {
      final slot = ScoreDetail(
        playerId: 'p1',
        votoFinale: 8.5,
        breakdown: VotoBreakdown(
          base: 6,
          eventi: const [
            VotoEvento(
              codice: 'vittoria',
              label: 'Vittoria — avversario fuori listone',
              valore: 1,
            ),
            VotoEvento(
              codice: 'coefficienteCampionato',
              label: 'Coefficiente C1M — 371708, 14/11',
              valore: -.2,
              moltiplicatore: .8,
            ),
            VotoEvento(
              codice: 'vittoria',
              label: 'Vittoria — avversario fuori listone',
              valore: 1,
            ),
            VotoEvento(
              codice: 'coefficienteCampionato',
              label: 'Coefficiente C1M — 371708, 14/11',
              valore: -.2,
              moltiplicatore: .8,
            ),
            VotoEvento(codice: 'jolly', label: 'Bonus Jolly', valore: 1),
            VotoEvento(
              codice: 'coefficienteCampionato',
              label: 'Coefficiente C1M — 371708, 14/11',
              valore: -.2,
              moltiplicatore: .8,
            ),
          ],
          preArrotondamento: 8.4,
          delta: .1,
        ),
      );

      await _openSheet(tester, slot);

      expect(find.text('Voto base'), findsOneWidget);
      expect(find.text('Vittorie fuori listone ×2'), findsOneWidget);
      expect(find.text('+2,0'), findsOneWidget);
      expect(find.text('−0,5'), findsOneWidget);
      expect(find.text('Arrotondamento'), findsNothing);
      expect(find.text('Voto finale'), findsOneWidget);
      expect(find.text('8,5'), findsOneWidget);
      final chips = find.byKey(const ValueKey('voto-sheet-chip'));
      expect(chips, findsNWidgets(5));
      expect(
        tester.getSize(chips.first).width,
        tester.getSize(chips.last).width,
      );
      await tester.tap(find.text('Mostra calcolo completo'));
      await tester.pumpAndSettle();
      expect(find.text('Arrotondamento'), findsOneWidget);
      expect(find.text('+0,1'), findsOneWidget);
      expect(find.textContaining('mezzo punto superiore'), findsOneWidget);
      expect(find.textContaining('371708'), findsNothing);
      expect(
        find.textContaining('Contributo applicato +0,8'),
        findsNWidgets(3),
      );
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

      expect(find.byType(PagellaBadge), findsNWidgets(2));
      expect(
        find.text('Titolare non disponibile').hitTestable(),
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

    testWidgets('mostra il subentro con nomi e apre il profilo', (
      tester,
    ) async {
      PlayerModel atleta(String id, String nome) => PlayerModel(
        id: id,
        nome: nome,
        categoria: 1,
        rank: 3,
        prezzo: 20,
        punteggioMedio: 0,
        sesso: 'M',
        dataNascita: DateTime(1990),
        avatarUrl: '',
      );
      await _openSheet(
        tester,
        const ScoreDetail(
          playerId: 'segreto-riserva',
          titolareId: 'segreto-titolare',
          votoFinale: 9,
          sostituito: true,
        ),
        player: atleta('segreto-riserva', 'Mario Rossi'),
        titolare: atleta('segreto-titolare', 'Luca Bianchi'),
      );
      expect(find.text('Mario Rossi'), findsOneWidget);
      expect(find.textContaining('segreto'), findsNothing);
      await tester.tap(find.text('Subentrato per Luca Bianchi'));
      await tester.pumpAndSettle();
      expect(find.text('Luca Bianchi'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('un titolare legacy assente non diventa la riserva stessa', (
      tester,
    ) async {
      final player = PlayerModel(
        id: 'riserva',
        nome: 'Mario Rossi',
        categoria: 1,
        rank: 3,
        prezzo: 20,
        punteggioMedio: 0,
        sesso: 'M',
        dataNascita: DateTime(1990),
        avatarUrl: '',
      );
      final slot = ScoreDetail.fromMap({
        'playerId': player.id,
        'votoFinale': 9,
        'sostituito': true,
      });
      await _openSheet(tester, slot, player: player, titolare: player);
      expect(find.text('Mario Rossi'), findsOneWidget);
      expect(find.text('Titolare non disponibile'), findsOneWidget);
      expect(find.text('Subentrato per Mario Rossi'), findsNothing);
    });

    testWidgets(
      'mantiene voto negativo ed evidenzia scomposizione incompleta',
      (tester) async {
        await _openSheet(
          tester,
          ScoreDetail(
            playerId: 'p',
            votoFinale: -.5,
            breakdown: VotoBreakdown.fromMap({
              'eventi': [
                {'codice': 'flop', 'label': 'Malus Flop', 'valore': -1},
                {'codice': 'jolly', 'label': 'Bonus Jolly'},
              ],
            }),
          ),
        );
        expect(find.text('−0,5'), findsOneWidget);
        expect(find.text('−1,0'), findsOneWidget);
        expect(find.text('Bonus Jolly'), findsNothing);
        expect(find.text('Voto base'), findsNothing);
        expect(find.text('Adeguamento voto'), findsNothing);
        expect(
          find.text('Il calcolo registrato è incompleto per questo voto.'),
          findsOneWidget,
        );
      },
    );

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

      await _openSheet(tester, slot, scale: 2);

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

Future<void> _openSheet(
  WidgetTester tester,
  ScoreDetail slot, {
  PlayerModel? player,
  PlayerModel? titolare,
  double scale = 1,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => showVotoBreakdownSheet(
              context,
              slot,
              player: player,
              titolare: titolare,
            ),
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
