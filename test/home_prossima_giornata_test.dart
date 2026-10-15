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
final _adesso = DateTime(2026, 10, 15, 1, 23);
final _scadenza = DateTime(2026, 10, 17, 12);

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
    testWidgets('a 390 px e testo ${scala}x: in testa la prossima giornata, '
        'sotto il verdetto in una riga', (tester) async {
      final aperte = await _monta(
        tester,
        calendario: _aperta(),
        score: _score,
        scala: scala,
      );

      expect(find.text('Giornata 2 · Campionati a squadre'), findsOneWidget);
      expect(find.text('Formazione pronta'), findsOneWidget);
      // Conto alla rovescia in giorni, ore e minuti.
      expect(find.text('GIORNI'), findsOneWidget);
      expect(find.text('ORE'), findsOneWidget);
      expect(find.text('MIN'), findsOneWidget);
      expect(
        find.text(
          'Si blocca ${formatScadenzaBreveIt(_scadenza)}. '
          'Fino ad allora puoi cambiarla.',
        ),
        findsOneWidget,
      );
      expect(find.text('Rivedi la formazione'), findsOneWidget);

      // Il verdetto non è più la card navy: è una riga.
      expect(find.byKey(const ValueKey('verdict-open')), findsNothing);
      final riga = find.byKey(const ValueKey('home-verdetto-riga'));
      expect(riga, findsOneWidget);
      expect(find.text('GIORNATA 1 · CALCOLATA'), findsOneWidget);
      expect(find.text('83 punti · 11° in classifica'), findsOneWidget);
      expect(find.text('Verdetto ›'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(riga);
      await tester.tap(riga);
      expect(aperte, ['g1']);
    });
  }

  testWidgets('formazione incompleta: lo dice, e invita a schierarla', (
    tester,
  ) async {
    await _monta(
      tester,
      calendario: _aperta(),
      score: _score,
      formazione: _parziale,
    );
    expect(find.text('Formazione incompleta'), findsOneWidget);
    expect(find.text('Schiera formazione'), findsOneWidget);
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
