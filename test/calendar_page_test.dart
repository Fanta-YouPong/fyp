import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/features/calendar/calendar_page.dart';

// Date locali, come le restituisce `Timestamp.toDate()`.
final _g1 = FantagiornataModel(
  id: 'g01',
  numero: 1,
  stato: StatoGiornata.aperta,
  dataInizio: DateTime(2026, 10, 10),
  dataFine: DateTime(2026, 10, 11, 23, 59),
  deadline: DateTime(2026, 10, 10, 12),
);

final _g3 = FantagiornataModel(
  id: 'g03',
  numero: 3,
  dataInizio: DateTime(2026, 11, 2),
  dataFine: DateTime(2026, 11, 8, 23, 59),
  deadline: DateTime(2026, 11, 2, 17),
);

final _g6 = FantagiornataModel(
  id: 'g06',
  numero: 6,
  tipo: TipoGiornata.torneo,
  dataInizio: DateTime(2026, 12, 4),
  dataFine: DateTime(2026, 12, 7, 23, 59),
  deadline: DateTime(2026, 12, 3, 23, 59),
);

Future<void> _mostra(
  WidgetTester tester,
  List<FantagiornataModel> giornate, {
  DateTime? now,
  double textScale = 1,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: CalendarPage(
        key: ObjectKey(giornate),
        giornateStream: Stream.value(giornate),
        now: () => now ?? DateTime(2026, 10, 6, 12),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  FantagiornataModel giornataPassata({
    StatoGiornata stato = StatoGiornata.chiusa,
  }) => FantagiornataModel(
    id: 'g02',
    numero: 2,
    stato: stato,
    dataInizio: DateTime.utc(2026, 10, 23, 22),
    dataFine: DateTime.utc(2026, 10, 25, 22, 59),
    deadline: DateTime.utc(2026, 10, 24, 10),
  );

  const avviso = 'Risultati disponibili entro mercoledì 28 ottobre 2026';

  testWidgets(
    'risultati nella scheda passata e formazione successiva in testa',
    (tester) async {
      await _mostra(tester, [
        giornataPassata(),
        _g3,
      ], now: DateTime.utc(2026, 10, 26, 12));
      expect(find.text('PROSSIMA GIORNATA · 3ª'), findsOneWidget);
      await tester.scrollUntilVisible(find.text(avviso), 100);
      expect(find.text(avviso), findsOneWidget);
      final card = find.byKey(const ValueKey('calendario-giornata-g02'));
      expect(
        find.descendant(of: card, matching: find.text(avviso)),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'nessuna attesa risultati durante la giornata o dopo pubblicazione',
    (tester) async {
      await _mostra(tester, [
        giornataPassata(),
      ], now: DateTime.utc(2026, 10, 25, 12));
      expect(find.textContaining('Risultati disponibili'), findsNothing);
      expect(find.text('In attesa voti'), findsNothing);
      expect(find.text('In corso'), findsWidgets);
      await _mostra(tester, [
        giornataPassata(stato: StatoGiornata.calcolata),
      ], now: DateTime.utc(2026, 10, 26, 12));
      expect(find.textContaining('Risultati disponibili'), findsNothing);
      expect(find.text('Conclusa'), findsOneWidget);
    },
  );

  testWidgets('avviso leggibile a 320px con testo al 200 per cento', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _mostra(
      tester,
      [giornataPassata()],
      now: DateTime.utc(2026, 10, 26, 12),
      textScale: 2,
    );
    await tester.scrollUntilVisible(find.text(avviso), 100);
    expect(find.text(avviso), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la prossima giornata è in testa, con la scadenza per prima', (
    tester,
  ) async {
    await _mostra(tester, [_g1, _g3, _g6]);

    final testata = find.byKey(const ValueKey('calendario-prossima-giornata'));
    expect(testata, findsOneWidget);
    Finder dentro(String testo) =>
        find.descendant(of: testata, matching: find.text(testo));

    expect(dentro('PROSSIMA GIORNATA · 1ª'), findsOneWidget);
    expect(dentro('SCADENZA FORMAZIONI'), findsOneWidget);
    expect(dentro('Sab 10/10/26 · ore 12:00'), findsOneWidget);
    expect(dentro('tra 4 giorni'), findsOneWidget);
    expect(dentro('Campionati a squadre'), findsOneWidget);
    expect(dentro("Dal 10/10/26 all'11/10/26"), findsOneWidget);

    // La scadenza pesa più dell'evento: è il testo più grande della testata.
    double dimensione(String testo) =>
        tester.widget<Text>(dentro(testo)).style!.fontSize!;
    expect(
      dimensione('Sab 10/10/26 · ore 12:00'),
      greaterThan(dimensione('Campionati a squadre')),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('ogni giornata mostra scadenza, evento, periodo e nota', (
    tester,
  ) async {
    await _mostra(tester, [_g1, _g3, _g6]);
    await tester.scrollUntilVisible(find.text('Lun 02/11/26 · ore 17:00'), 200);

    expect(find.text('NOVEMBRE 2026'), findsOneWidget);
    expect(find.text("Dal 02/11/26 all'08/11/26"), findsOneWidget);
    expect(
      find.text('Incluse la V giornata di Serie A1 M e la IV di Serie A1 F'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('le giornate a pronostici dicono «Scadenza pronostici»', (
    tester,
  ) async {
    await _mostra(tester, [_g1, _g3, _g6]);
    await tester.scrollUntilVisible(find.text('Gio 03/12/26 · ore 23:59'), 200);

    expect(find.text('SCADENZA PRONOSTICI'), findsOneWidget);
    expect(find.text('Tornei nazionali di categoria'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a giornate tutte concluse non c\'è la testata', (tester) async {
    await _mostra(tester, [
      FantagiornataModel(
        id: 'g01',
        numero: 1,
        stato: StatoGiornata.calcolata,
        dataInizio: DateTime(2026, 10, 10),
        dataFine: DateTime(2026, 10, 11, 23, 59),
        deadline: DateTime(2026, 10, 10, 12),
      ),
    ], now: DateTime(2026, 10, 20));

    expect(
      find.byKey(const ValueKey('calendario-prossima-giornata')),
      findsNothing,
    );
    expect(find.text('Conclusa'), findsOneWidget);
  });
}
