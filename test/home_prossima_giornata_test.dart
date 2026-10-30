import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/giornata_score_model.dart';
import 'package:fyp/core/models/stato_beta.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/core/utils/date_format_it.dart';
import 'package:fyp/features/home/widgets/home_command_area.dart';
import 'package:fyp/features/home/widgets/home_reminder.dart';

/// Audit UI del 15/10/2026, intervento 9: a formazioni aperte la card in
/// testa a Oggi è la prossima giornata, con lo stato della formazione e il
/// conto alla rovescia; il verdetto precedente scende a una riga. Dopo la
/// deadline, fino alla pubblicazione, il verdetto torna in testa.
// Relative to the test run: a fixed October 2026 deadline makes the open
// matchday silently become closed as soon as the season progresses.
final _adesso = DateTime.now();
final _scadenza = _adesso.add(const Duration(days: 2));

List<FantagiornataModel> _aperta() => [
  FantagiornataModel(
    id: 'g1',
    numero: 1,
    stato: StatoGiornata.calcolata,
    dataInizio: DateTime(2026, 10, 10, 15),
  ),
  FantagiornataModel(
    id: 'g2',
    numero: 2,
    stato: StatoGiornata.programmata,
    dataInizio: _scadenza.add(const Duration(hours: 3)),
    dataFine: _scadenza.add(const Duration(hours: 9)),
    deadline: _scadenza,
    evento: 'Campionati a squadre',
  ),
];

/// Deadline passata, giornata non ancora calcolata.
List<FantagiornataModel> _inCalcolo() => [
  FantagiornataModel(
    id: 'g2',
    numero: 2,
    stato: StatoGiornata.chiusa,
    dataInizio: _adesso.subtract(const Duration(hours: 2)),
    dataFine: _adesso.add(const Duration(hours: 4)),
    deadline: _adesso.subtract(const Duration(hours: 3)),
  ),
];

List<FantagiornataModel> _scadenzaImminente() => [
  FantagiornataModel(
    id: 'g2',
    numero: 2,
    stato: StatoGiornata.aperta,
    dataInizio: _adesso.add(const Duration(hours: 25)),
    deadline: _adesso.add(const Duration(hours: 23)),
    evento: 'Campionati a squadre',
  ),
];

final _score = GiornataScoreModel(
  giornataId: 'g1',
  punti: 83,
  calcolatoAt: DateTime(2026, 10, 11, 10),
);

const FormazioneSalvata _pronta = (
  titolari: [
    't1',
    't2',
    't3',
    't4',
    't5',
    't6',
    't7',
    't8',
    't9',
    't10',
    't11',
  ],
  panchina: ['p1', 'p2', 'p3', 'p4', 'p5'],
);

const FormazioneSalvata _parziale = (titolari: ['t1'], panchina: <String>[]);

Future<List<String>> _monta(
  WidgetTester tester, {
  required List<FantagiornataModel> calendario,
  GiornataScoreModel? score,
  FormazioneSalvata? formazione = _pronta,
  bool comandoOccupato = false,
  double scala = 1.0,
}) async {
  tester.view.physicalSize = const Size(1170, 2532); // 390×844 a 3x
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = scala;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final aperte = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: HomeCommandArea(
            uid: 'u1',
            rosaCompleta: true,
            comandoOccupato: comandoOccupato,
            loadScore: () async => score,
            loadPosizione: (gid) async => gid == 'g1' ? 11 : null,
            lineupStream: Stream.value(formazione),
            giornateStream: Stream.value(calendario),
            statoBetaStream: Stream.value(StatoBeta.assente),
            onOpenMatchday: aperte.add,
            now: () => _adesso,
            tickerStream: const Stream<void>.empty(),
          ),
        ),
      ),
    ),
  );
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  return aperte;
}

void main() {
  for (final scala in const [1.0, 2.0]) {
    testWidgets('a 390 px e testo ${scala}x: riepilogo stabile compatto', (
      tester,
    ) async {
      final aperte = await _monta(
        tester,
        calendario: _aperta(),
        score: _score,
        scala: scala,
      );

      expect(find.textContaining('Giornata 2'), findsOneWidget);
      expect(find.textContaining('Pronta'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('next-matchday-compact')),
        findsOneWidget,
      );
      // Nel riepilogo stabile la scadenza è una riga, senza countdown grande.
      expect(find.text('GIORNI'), findsNothing);
      expect(
        find.textContaining(formatScadenzaBreveIt(_scadenza)),
        findsOneWidget,
      );

      // Il risultato resta compatto e la posizione generale compare una volta.
      expect(find.byKey(const ValueKey('verdict-open')), findsNothing);
      final riga = find.byKey(const ValueKey('home-verdetto-riga'));
      expect(riga, findsOneWidget);
      expect(find.text('GIORNATA 1 · CALCOLATA'), findsOneWidget);
      expect(find.text('83 punti'), findsOneWidget);
      expect(find.text('Verdetto ›'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(riga);
      await tester.tap(riga);
      expect(aperte, ['g1']);
    });
  }

  testWidgets('la scadenza entro 24 ore prevale sui risultati recenti', (
    tester,
  ) async {
    await _monta(
      tester,
      calendario: _scadenzaImminente(),
      score: GiornataScoreModel(
        giornataId: 'g1',
        punti: 83,
        calcolatoAt: _adesso.subtract(const Duration(hours: 1)),
      ),
    );

    expect(find.text('Rivedi la formazione'), findsOneWidget);
    expect(find.byKey(const ValueKey('verdict-open')), findsNothing);
    expect(find.byKey(const ValueKey('home-verdetto-riga')), findsOneWidget);
  });

  testWidgets('riepilogo stabile: indica la formazione incompleta', (
    tester,
  ) async {
    await _monta(
      tester,
      calendario: _aperta(),
      score: _score,
      formazione: _parziale,
    );
    expect(find.textContaining('Da completare'), findsOneWidget);
    expect(find.text('Schiera formazione'), findsNothing);
  });

  testWidgets('formazione mai salvata: incompleta', (tester) async {
    await _monta(tester, calendario: _aperta(), formazione: null);
    expect(find.text('Formazione incompleta'), findsOneWidget);
  });

  testWidgets('dopo la deadline, fino alla pubblicazione, torna il verdetto', (
    tester,
  ) async {
    await _monta(tester, calendario: _inCalcolo(), score: _score);
    expect(find.byKey(const ValueKey('verdict-open')), findsOneWidget);
    expect(find.text('Giornata 1 calcolata'), findsOneWidget);
    expect(find.byKey(const ValueKey('home-verdetto-riga')), findsNothing);
    expect(find.text('Formazione pronta'), findsNothing);
  });

  testWidgets('con l\'invito alla rosa in testa la giornata è una striscia', (
    tester,
  ) async {
    await _monta(tester, calendario: _aperta(), comandoOccupato: true);
    expect(
      find.byKey(const ValueKey('next-matchday-banner-open')),
      findsOneWidget,
    );
    expect(find.text('GIORNI'), findsNothing);
  });
}
