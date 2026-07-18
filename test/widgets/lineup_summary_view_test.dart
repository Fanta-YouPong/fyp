import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/schieramento_window.dart';
import 'package:fyp/features/team/models/lineup_draft.dart';
import 'package:fyp/features/team/widgets/lineup_summary_view.dart';

import 'test_helpers.dart';

void main() {
  LineupDraft draftCompleto() {
    final titolari = [
      for (var i = 0; i < 5; i++)
        testPlayer(id: 't12$i', nome: 'Big $i', categoria: (i % 2) + 1),
      for (var i = 0; i < 6; i++)
        testPlayer(id: 't34$i', nome: 'Top $i', categoria: (i % 2) + 3),
    ];
    final panchina = [
      for (var i = 0; i < 5; i++)
        testPlayer(id: 'b$i', nome: 'Panca $i', categoria: 3),
    ];
    final riserve = [
      for (var i = 0; i < 9; i++)
        testPlayer(id: 'r$i', nome: 'Riserva $i', categoria: 2),
    ];
    return LineupDraft(
      roster: [...titolari, ...panchina, ...riserve],
      titolari: titolari,
      panchina: panchina,
    );
  }

  group('LineupSummaryView', () {
    testWidgets(
      'finestra aperta e formazione completa: stato verde + Modifica',
      (tester) async {
        final termine = DateTime.now().add(const Duration(days: 1));
        await tester.pumpWidget(
          testApp(
            LineupSummaryView(
              draft: draftCompleto(),
              finestra: FinestraSchieramento(aperta: true, termine: termine),
              onModifica: () {},
            ),
          ),
        );
        expect(find.text('Formazione schierata'), findsOneWidget);
        expect(find.text('Modifica formazione'), findsOneWidget);
        expect(find.textContaining('Modificabile fino a'), findsOneWidget);
      },
    );

    testWidgets('finestra chiusa: badge di blocco, NIENTE bottone Modifica', (
      tester,
    ) async {
      await tester.pumpWidget(
        testApp(
          LineupSummaryView(
            draft: draftCompleto(),
            finestra: const FinestraSchieramento(aperta: false),
            onModifica: null,
          ),
        ),
      );
      expect(find.text('Formazione bloccata'), findsOneWidget);
      expect(find.text('Modifica formazione'), findsNothing);
    });

    testWidgets('sezioni con conteggi corretti', (tester) async {
      // Viewport alto: la ListView è virtualizzata e le sezioni sotto la
      // piega non esisterebbero nel tree.
      tester.view.physicalSize = const Size(800, 3200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final termine = DateTime.now().add(const Duration(days: 1));
      await tester.pumpWidget(
        testApp(
          LineupSummaryView(
            draft: draftCompleto(),
            finestra: FinestraSchieramento(aperta: true, termine: termine),
            onModifica: () {},
          ),
        ),
      );
      expect(find.text('Titolari'), findsOneWidget);
      expect(find.text('11/11'), findsOneWidget);
      expect(find.text('Panchina'), findsOneWidget);
      expect(find.text('5/5'), findsOneWidget);
      expect(find.text('Riserve'), findsOneWidget);
      expect(find.text('9'), findsOneWidget);
    });

    testWidgets('formazione vuota: empty state dedicato', (tester) async {
      await tester.pumpWidget(
        testApp(
          LineupSummaryView(
            draft: LineupDraft(
              roster: [for (var i = 0; i < 3; i++) testPlayer(id: 'x$i')],
            ),
            finestra: const FinestraSchieramento(aperta: false),
          ),
        ),
      );
      expect(find.text('Nessuna formazione schierata'), findsOneWidget);
    });
  });
}
