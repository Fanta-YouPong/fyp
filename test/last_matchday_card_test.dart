import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/giornata_score_model.dart';
import 'package:fyp/core/models/stato_beta.dart';
import 'package:fyp/core/router/app_router.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/features/home/widgets/home_command_area.dart';
import 'package:fyp/features/home/widgets/next_matchday_card.dart';

/// La superficie di comando della Home: chi la occupa dipende dai dati.
///
/// Il widget precedente (`LastMatchdayCard`) era una riga bianca in mezzo alla
/// pagina che scriveva il punteggio come delta (`+ 8,5`). Nel design approvato
/// quel dato è il verdetto della giornata e sta sulla superficie navy, con il
/// totale come numero più grande della schermata.
Future<void> _pump(
  WidgetTester tester, {
  required Future<GiornataScoreModel?> Function() loadScore,
  required List<String> aperte,
  List<NextMatchdayPresentation>? presentazioni,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(
        body: HomeCommandArea(
          uid: 'u1',
          rosaCompleta: true,
          loadScore: loadScore,
          onOpenMatchday: aperte.add,
          now: () => DateTime(2026, 7, 17, 12),
          // Calendario senza giornata aperta: dopo la deadline il comando è
          // il verdetto.
          giornateStream: Stream.value(const <FantagiornataModel>[]),
          statoBetaStream: Stream.value(StatoBeta.assente),
          lineupStream: Stream.value(null),
          nextMatchday: (p) {
            presentazioni?.add(p);
            return Text('prossima:${p.name}');
          },
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('team route reads the decoded giornata query parameter', () {
    expect(teamGiornataFromUri(Uri.parse('/team?giornata=g%2003')), 'g 03');
    expect(teamGiornataFromUri(Uri.parse('/team')), isNull);
  });

  testWidgets('col verdetto il comando è la giornata calcolata', (
    tester,
  ) async {
    final opened = <String>[];
    final presentazioni = <NextMatchdayPresentation>[];
    final score = GiornataScoreModel(
      giornataId: 'g03',
      punti: 8.5,
      calcolatoAt: DateTime(2026, 7, 17, 10),
    );

    await _pump(
      tester,
      loadScore: () async => score,
      aperte: opened,
      presentazioni: presentazioni,
    );

    expect(find.text('Giornata 3 calcolata'), findsOneWidget);
    expect(find.text('HAI FATTO'), findsOneWidget);
    // Numeri all'italiana e senza segno: è un totale, non una variazione.
    expect(find.text('8,5'), findsOneWidget);
    expect(find.text('+ 8,5'), findsNothing);
    expect(find.text('2 ore fa'), findsOneWidget);

    // La prossima giornata scende ad avviso: un solo blocco navy per schermata.
    expect(presentazioni.last, NextMatchdayPresentation.banner);
    expect(find.text('prossima:banner'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('verdict-open')));
    await tester.pumpAndSettle();
    expect(opened, ['g03']);
  });

  testWidgets('il voto d\'ufficio non si annuncia come una conquista', (
    tester,
  ) async {
    final score = GiornataScoreModel(
      giornataId: 'g04',
      punti: 44,
      ufficio: true,
      calcolatoAt: DateTime(2026, 7, 17, 11),
    );

    await _pump(tester, loadScore: () async => score, aperte: []);

    expect(find.text('Giornata 4 · voto d\'ufficio'), findsOneWidget);
    expect(find.text('Giornata 4 calcolata'), findsNothing);
    // Senza motivo il verdetto non inventa una causa (#105).
    expect(
      find.text('Nessuna formazione salvata per questa giornata.'),
      findsNothing,
    );
    expect(
      find.text("Punteggio d'ufficio per questa giornata."),
      findsOneWidget,
    );
    expect(find.text('44'), findsOneWidget);
  });

  testWidgets("il verdetto d'ufficio dice il motivo scritto dal motore", (
    tester,
  ) async {
    final score = GiornataScoreModel(
      giornataId: 'g06',
      punti: 44,
      ufficio: true,
      tipo: TipoGiornata.torneo,
      ufficioMotivo: 'schedaMancante',
      calcolatoAt: DateTime(2026, 7, 17, 11),
    );

    await _pump(tester, loadScore: () async => score, aperte: []);

    expect(
      find.text('Nessuna scheda di pronostici valida alla deadline.'),
      findsOneWidget,
    );
    expect(find.textContaining('formazione'), findsNothing);
  });

  testWidgets('senza verdetto il comando resta la prossima giornata', (
    tester,
  ) async {
    final presentazioni = <NextMatchdayPresentation>[];

    await _pump(
      tester,
      loadScore: () async => null,
      aperte: [],
      presentazioni: presentazioni,
    );

    expect(presentazioni.last, NextMatchdayPresentation.command);
    expect(find.text('prossima:command'), findsOneWidget);
    expect(find.text('HAI FATTO'), findsNothing);
  });
}
