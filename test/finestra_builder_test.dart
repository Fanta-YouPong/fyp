import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/widgets/finestra_builder.dart';

void main() {
  testWidgets('prima del primo snapshot non espone azioni di modifica', (
    tester,
  ) async {
    final calendar = StreamController<List<FantagiornataModel>>();
    addTearDown(calendar.close);

    await tester.pumpWidget(
      MaterialApp(
        home: FinestraBuilder(
          giornateStream: calendar.stream,
          builder: (context, finestra) => finestra.aperta
              ? const Column(
                  children: [
                    TextButton(
                      onPressed: null,
                      child: Text('Modifica formazione'),
                    ),
                    TextButton(
                      onPressed: null,
                      child: Text('Salva formazione'),
                    ),
                  ],
                )
              : Text(finestra.motivo.name),
        ),
      ),
    );

    expect(find.text('Modifica formazione'), findsNothing);
    expect(find.text('Salva formazione'), findsNothing);
    expect(find.text('indisponibile'), findsOneWidget);

    calendar.add(const []);
    await tester.pump();
    expect(find.text('Modifica formazione'), findsOneWidget);
    expect(find.text('Salva formazione'), findsOneWidget);
  });

  testWidgets('errore calendario resta chiuso', (tester) async {
    final calendar = StreamController<List<FantagiornataModel>>();
    addTearDown(calendar.close);

    await tester.pumpWidget(
      MaterialApp(
        home: FinestraBuilder(
          giornateStream: calendar.stream,
          builder: (context, finestra) =>
              Text(finestra.aperta ? 'aperta' : finestra.motivo.name),
        ),
      ),
    );

    calendar.addError(Exception('offline'));
    await tester.pump();
    expect(find.text('indisponibile'), findsOneWidget);
    expect(find.text('aperta'), findsNothing);
  });

  testWidgets('si chiude esattamente alla deadline senza attendere un minuto', (
    tester,
  ) async {
    final calendar = StreamController<List<FantagiornataModel>>();
    addTearDown(calendar.close);
    var currentTime = DateTime(2026, 7, 18, 12);
    final deadline = currentTime.add(const Duration(seconds: 1));

    await tester.pumpWidget(
      MaterialApp(
        home: FinestraBuilder(
          giornateStream: calendar.stream,
          now: () => currentTime,
          builder: (context, finestra) =>
              Text(finestra.aperta ? 'aperta' : 'chiusa'),
        ),
      ),
    );
    calendar.add([
      FantagiornataModel(
        id: 'g1',
        numero: 1,
        stato: StatoGiornata.aperta,
        dataInizio: deadline.add(const Duration(hours: 1)),
        deadline: deadline,
      ),
    ]);
    await tester.pump();
    expect(find.text('aperta'), findsOneWidget);

    currentTime = deadline;
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('chiusa'), findsOneWidget);
    expect(find.text('aperta'), findsNothing);
  });
}
