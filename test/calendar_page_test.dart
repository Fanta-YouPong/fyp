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
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: CalendarPage(
        giornateStream: Stream.value(giornate),
        now: () => now ?? DateTime(2026, 10, 6, 12),
      ),
    ),
  );
  await tester.pump();
}

void main() {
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
      find.text('Inclusa la V giornata di Serie A1 M e la IV di Serie A1 F'),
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
