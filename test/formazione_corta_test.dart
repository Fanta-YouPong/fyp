import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/models/schieramento_window.dart';
import 'package:fyp/core/models/stato_beta.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/features/home/widgets/home_command_area.dart';
import 'package:fyp/features/team/models/lineup_draft.dart';
import 'package:fyp/features/team/widgets/lineup_summary_view.dart';

/// #126 — dopo che un atleta esce dalla rosa, la formazione salvata ha meno
/// titolari (o panchinari) del previsto. Né la Home né la Squadra devono
/// rompersi: la Home invita a schierare, la Squadra mostra i buchi.
PlayerModel _p(String id, int cat) => PlayerModel(
  id: id,
  nome: 'P$id',
  categoria: cat,
  rank: 1,
  prezzo: 10,
  punteggioMedio: 6.0,
  sesso: 'M',
  dataNascita: DateTime(2000, 1, 1),
  avatarUrl: '',
);

/// 10 titolari (5 di 1ª/2ª + 5 di 3ª/4ª) e 4 in panchina: un titolare e un
/// panchinaro tolti.
final _titolari = [
  for (var i = 0; i < 5; i++) _p('a$i', 2),
  for (var i = 0; i < 5; i++) _p('c$i', 3),
];
final _panchina = [for (var i = 0; i < 4; i++) _p('p$i', 4)];

void main() {
  testWidgets('Home: formazione con 10 titolari ⇒ «Formazione incompleta» '
      'nella card della giornata, nessun errore', (tester) async {
    // Dall'audit UI del 15/10/2026 (intervento 9) lo stato della formazione
    // sta nella superficie di comando, non in un avviso a parte.
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: HomeCommandArea(
              uid: 'u1',
              rosaCompleta: true,
              loadScore: () async => null,
              onOpenMatchday: (_) {},
              lineupStream: Stream.value((
                titolari: _titolari.map((p) => p.id).toList(),
                panchina: _panchina.map((p) => p.id).toList(),
              )),
              giornateStream: Stream.value([
                FantagiornataModel(
                  id: 'g8',
                  numero: 8,
                  stato: StatoGiornata.programmata,
                  dataInizio: DateTime.now().add(const Duration(days: 3)),
                  dataFine: DateTime.now().add(
                    const Duration(days: 3, hours: 6),
                  ),
                ),
              ]),
              statoBetaStream: Stream.value(StatoBeta.assente),
              tickerStream: const Stream<void>.empty(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Formazione incompleta'), findsOneWidget);
    expect(find.text('Schiera formazione'), findsOneWidget);
  });

  testWidgets('Squadra: riepilogo con 10 titolari e 4 panchinari ⇒ buchi '
      'visibili, nessun errore', (tester) async {
    final roster = [
      ..._titolari,
      ..._panchina,
      for (var i = 0; i < 9; i++) _p('r$i', 4),
    ];
    // Schermo alto: il corpo è una ListView pigra, e la panchina deve essere
    // costruita per poterla guardare.
    // Righe a tutta larghezza (audit UI, intervento 10): servono più punti
    // della griglia a tre colonne.
    await tester.binding.setSurfaceSize(const Size(420, 3200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: LineupSummaryView(
            draft: LineupDraft(
              roster: roster,
              titolari: _titolari,
              panchina: _panchina,
            ),
            finestra: FinestraSchieramento(
              aperta: true,
              motivo: MotivoFinestraSchieramento.disponibile,
              giornataTarget: FantagiornataModel(
                id: 'g1',
                numero: 1,
                stato: StatoGiornata.aperta,
                dataInizio: DateTime(2026, 10, 10, 12),
              ),
              termine: DateTime(2026, 10, 10, 11, 45),
            ),
            onModifica: () {},
            now: () => DateTime(2026, 10, 9, 12),
            tickerStream: const Stream<void>.empty(),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.textContaining('Formazione da completare'), findsOneWidget);
    expect(find.text('5 / 6'), findsOneWidget); // blocco basso
    // La panchina è divisa per blocco: il totale è scritto sotto i blocchi.
    expect(find.text('Panchina: 4 su 5'), findsOneWidget);
    expect(find.text('Modifica formazione'), findsOneWidget);
  });
}
