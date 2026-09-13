import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/schieramento_window.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/features/team/models/lineup_draft.dart';
import 'package:fyp/features/team/widgets/lineup_summary_view.dart';

/// #37 — cosa succede a chi non invia la formazione.
///
/// La regola e' del contratto FYP-CONTRACT-LS-001 §4 (approvato il
/// 2026-09-08): senza una formazione valida per la giornata vale l'ultima
/// formazione valida salvata, e senza nessuna formazione mai salvata la
/// giornata vale 44 punti d'ufficio. L'app non lo diceva da nessuna parte;
/// il testo e' approvato dal titolare il 2026-09-13.
FantagiornataModel _giornata() => FantagiornataModel(
  id: 'g1',
  numero: 1,
  stato: StatoGiornata.aperta,
  dataInizio: DateTime(2026, 10, 10, 12),
);

Future<void> _mostra(WidgetTester tester, FinestraSchieramento finestra) =>
    tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: LineupSummaryView(
            draft: const LineupDraft(),
            finestra: finestra,
            now: () => DateTime(2026, 10, 9, 12),
            tickerStream: const Stream<void>.empty(),
          ),
        ),
      ),
    );

void main() {
  test('il testo e\' quello approvato', () {
    expect(
      kTestoFormazioneNonInviata,
      'Se non invii la formazione entro la scadenza, vale l\'ultima formazione '
      'valida che hai salvato. Se non ne hai mai salvata una, la giornata vale '
      '44 punti d\'ufficio.',
    );
  });

  testWidgets('a formazione da completare, con la scadenza aperta, lo dice', (
    tester,
  ) async {
    await _mostra(
      tester,
      FinestraSchieramento(
        aperta: true,
        motivo: MotivoFinestraSchieramento.disponibile,
        giornataTarget: _giornata(),
        termine: DateTime(2026, 10, 10, 11, 45),
      ),
    );

    expect(find.textContaining('Formazione da completare'), findsOneWidget);
    expect(find.text(kTestoFormazioneNonInviata), findsOneWidget);
  });

  testWidgets(
    'a scadenza passata non lo ripete: non c\'e\' piu\' niente da fare',
    (tester) async {
      await _mostra(
        tester,
        FinestraSchieramento(
          aperta: false,
          motivo: MotivoFinestraSchieramento.attesaCalcolo,
          giornataTarget: _giornata(),
          termine: DateTime(2026, 10, 9, 11, 45),
        ),
      );

      expect(find.text(kTestoFormazioneNonInviata), findsNothing);
    },
  );
}
