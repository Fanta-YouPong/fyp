import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/models/schieramento_window.dart';
import 'package:fyp/features/team/models/lineup_draft.dart';
import 'package:fyp/features/team/widgets/lineup_lock_badge.dart';
import 'package:fyp/features/team/widgets/lineup_summary_view.dart';

void main() {
  testWidgets('deadline passata: spiega che si attende il calcolo', (
    tester,
  ) async {
    // La giornata "programmata ma non ancora aperta" non esiste piu': con la
    // deadline futura si schiera, quindi qui il blocco puo' voler dire solo
    // che la deadline e' passata e i punteggi sono in lavorazione.
    final giornata = FantagiornataModel(
      id: 'g1',
      numero: 1,
      stato: StatoGiornata.chiusa,
      dataInizio: DateTime(2026, 7, 25, 14),
    );
    final finestra = FinestraSchieramento(
      aperta: false,
      motivo: MotivoFinestraSchieramento.attesaCalcolo,
      giornataTarget: giornata,
      termine: DateTime(2026, 7, 25, 13, 45),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: LineupLockBadge(finestra: finestra)),
      ),
    );

    expect(find.text(kLineupWaitingCalcMessage), findsOneWidget);
    expect(find.text('Punteggi in calcolo'), findsOneWidget);
    expect(find.textContaining('target'), findsNothing);
    expect(find.byIcon(Icons.edit), findsNothing);
    expect(find.byIcon(Icons.save), findsNothing);
  });

  testWidgets('chiusura admin: lo dice, senza promettere una riapertura', (
    tester,
  ) async {
    final giornata = FantagiornataModel(
      id: 'g1',
      numero: 1,
      stato: StatoGiornata.programmata,
      dataInizio: DateTime(2026, 7, 25, 14),
      dataFine: DateTime(2026, 7, 25, 20),
    );
    final finestra = FinestraSchieramento(
      aperta: false,
      motivo: MotivoFinestraSchieramento.chiusaDaAdmin,
      giornataTarget: giornata,
      termine: DateTime(2026, 7, 25, 13, 45),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: LineupLockBadge(finestra: finestra)),
      ),
    );

    expect(find.text(kLineupClosedByAdminMessage), findsOneWidget);
    expect(find.text('Formazione bloccata'), findsOneWidget);
    expect(find.textContaining('Riapre alle'), findsNothing);
  });

  testWidgets('closed current formation is actionless and has no lock notice', (
    tester,
  ) async {
    final finestra = FinestraSchieramento(
      aperta: false,
      motivo: MotivoFinestraSchieramento.attesaCalcolo,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LineupSummaryView(
            draft: const LineupDraft(),
            finestra: finestra,
          ),
        ),
      ),
    );

    expect(find.text('Nessuna formazione inserita'), findsOneWidget);
    expect(find.byType(LineupLockBadge), findsNothing);
    expect(find.textContaining('MODIFICA'), findsNothing);
    expect(find.textContaining('INSERISCI'), findsNothing);
  });

  testWidgets('empty current formation offers Insert only while open', (
    tester,
  ) async {
    var inserted = false;
    final finestra = FinestraSchieramento(
      aperta: true,
      motivo: MotivoFinestraSchieramento.disponibile,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LineupSummaryView(
            draft: const LineupDraft(),
            finestra: finestra,
            onInserisci: () => inserted = true,
          ),
        ),
      ),
    );

    expect(find.text('Nessuna formazione inserita'), findsOneWidget);
    await tester.tap(find.text('INSERISCI FORMAZIONE'));
    expect(inserted, isTrue);
  });

  testWidgets('current formation never renders roster reserves', (
    tester,
  ) async {
    final reserve = PlayerModel(
      id: 'reserve',
      nome: 'Solo Riserva',
      categoria: 1,
      rank: 1,
      prezzo: 1,
      punteggioMedio: 6,
      sesso: 'M',
      dataNascita: DateTime(2000),
      avatarUrl: '',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LineupSummaryView(
            draft: LineupDraft(roster: [reserve]),
            finestra: const FinestraSchieramento(aperta: false),
          ),
        ),
      ),
    );

    expect(find.text('Solo Riserva'), findsNothing);
    expect(find.text('Riserve'), findsNothing);
  });
}
