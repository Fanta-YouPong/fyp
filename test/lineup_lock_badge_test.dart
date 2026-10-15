import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/models/schieramento_window.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/features/team/models/lineup_draft.dart';
import 'package:fyp/features/team/widgets/lineup_summary_view.dart';

/// A finestra CHIUSA la pagina Squadra deve dire **perché**.
///
/// La distinzione fra i tre motivi viveva in `LineupLockBadge`, un widget che
/// non era montato da nessuna parte: la conseguenza visibile era che la pagina,
/// a finestra chiusa, non mostrava né il motivo né il termine. Ora la fascia di
/// stato di [LineupSummaryView] è sempre presente e porta quella distinzione —
/// il widget morto è stato rimosso invece di essere riverniciato.
///
/// «Punteggi in calcolo» è una lavorazione in corso, «non ancora aperte» è un
/// appuntamento, «bloccata» è una decisione: chiamare *bloccata* una giornata
/// che semplicemente non è ancora aperta farebbe sospettare un guasto proprio
/// mentre tutto funziona.
FantagiornataModel _giornata(StatoGiornata stato) => FantagiornataModel(
  id: 'g1',
  numero: 1,
  stato: stato,
  dataInizio: DateTime(2026, 7, 25, 14),
);

Future<void> _mostra(
  WidgetTester tester,
  FinestraSchieramento finestra, {
  LineupDraft draft = const LineupDraft(),
  VoidCallback? onInserisci,
  VoidCallback? onModifica,
  ValueChanged<PlayerModel>? onPlayerTap,
}) => tester.pumpWidget(
  MaterialApp(
    theme: buildAppTheme(),
    home: Scaffold(
      body: LineupSummaryView(
        draft: draft,
        finestra: finestra,
        onInserisci: onInserisci,
        onModifica: onModifica,
        onPlayerTap: onPlayerTap,
        now: () => DateTime(2026, 7, 25, 12),
        tickerStream: const Stream<void>.empty(),
      ),
    ),
  ),
);

void main() {
  testWidgets('deadline passata: spiega che si attende il calcolo', (
    tester,
  ) async {
    // La giornata "programmata ma non ancora aperta" non esiste piu': con la
    // deadline futura si schiera, quindi qui il blocco puo' voler dire solo
    // che la deadline e' passata e i punteggi sono in lavorazione.
    await _mostra(
      tester,
      FinestraSchieramento(
        aperta: false,
        motivo: MotivoFinestraSchieramento.attesaCalcolo,
        giornataTarget: _giornata(StatoGiornata.chiusa),
        termine: DateTime(2026, 7, 25, 13, 45),
      ),
    );

    expect(find.text('Punteggi in calcolo'), findsOneWidget);
    expect(find.text(kLineupWaitingCalcMessage), findsOneWidget);
    expect(find.text('Formazione bloccata'), findsNothing);
    expect(find.textContaining('target'), findsNothing);
  });

  testWidgets('chiusura admin: lo dice, senza promettere una riapertura', (
    tester,
  ) async {
    await _mostra(
      tester,
      FinestraSchieramento(
        aperta: false,
        motivo: MotivoFinestraSchieramento.chiusaDaAdmin,
        giornataTarget: _giornata(StatoGiornata.programmata),
        termine: DateTime(2026, 7, 25, 13, 45),
      ),
    );

    expect(find.text('Formazione bloccata'), findsOneWidget);
    expect(find.text(kLineupClosedByAdminMessage), findsOneWidget);
    expect(find.textContaining('Riapre alle'), findsNothing);
  });

  testWidgets('non ancora aperta: e un appuntamento, non un guasto', (
    tester,
  ) async {
    await _mostra(
      tester,
      FinestraSchieramento(
        aperta: false,
        motivo: MotivoFinestraSchieramento.nonAncoraAperta,
        giornataTarget: _giornata(StatoGiornata.programmata),
        termine: DateTime(2026, 7, 25, 13, 45),
        apertura: DateTime(2026, 7, 25, 13),
      ),
    );

    expect(find.text('Formazioni non ancora aperte'), findsOneWidget);
    expect(find.text('Formazione bloccata'), findsNothing);
    expect(find.textContaining('Le formazioni si aprono'), findsOneWidget);
  });

  testWidgets('a finestra chiusa la formazione vuota non offre azioni', (
    tester,
  ) async {
    await _mostra(
      tester,
      const FinestraSchieramento(
        aperta: false,
        motivo: MotivoFinestraSchieramento.attesaCalcolo,
      ),
    );

    expect(find.text('Non hai ancora schierato nessuno.'), findsOneWidget);
    // Il motivo c'e' comunque: prima questo era il caso in cui la pagina non
    // diceva nulla.
    expect(find.text('Punteggi in calcolo'), findsOneWidget);
    expect(find.text('Inserisci la formazione'), findsNothing);
    expect(find.text('Modifica formazione'), findsNothing);
  });

  testWidgets('a finestra aperta la formazione vuota invita a comporla', (
    tester,
  ) async {
    var inserted = false;
    await _mostra(
      tester,
      const FinestraSchieramento(
        aperta: true,
        motivo: MotivoFinestraSchieramento.disponibile,
      ),
      onInserisci: () => inserted = true,
    );

    expect(find.text('Non hai ancora schierato nessuno.'), findsOneWidget);
    await tester.tap(find.text('Inserisci la formazione'));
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
    await _mostra(
      tester,
      const FinestraSchieramento(aperta: true),
      draft: LineupDraft(roster: [reserve]),
    );

    expect(find.text('Solo Riserva'), findsNothing);
  });
}
