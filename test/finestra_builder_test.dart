import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/stato_beta.dart';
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
          // Stub: senza, il widget ripiegherebbe su SeasonService e
          // servirebbe Firebase inizializzato.
          statoBetaStream: const Stream<StatoBeta>.empty(),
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

    // Calendario arrivato ma VUOTO: prima apriva la finestra (fail-open).
    // Ora resta chiusa con uno stato esplicito: senza una giornata non c'e'
    // nulla per cui schierare, e il server rifiuterebbe comunque.
    calendar.add(const []);
    await tester.pump();
    expect(find.text('Modifica formazione'), findsNothing);
    expect(find.text('Salva formazione'), findsNothing);
    expect(find.text('indisponibile'), findsOneWidget);

    // Con una giornata utile e la deadline lontana la finestra si apre,
    // anche se lo stato e' `programmata`.
    calendar.add([
      FantagiornataModel(
        id: 'g1',
        numero: 1,
        stato: StatoGiornata.programmata,
        dataInizio: DateTime.now().add(const Duration(days: 3)),
        deadline: DateTime.now().add(const Duration(days: 3)),
      ),
    ]);
    await tester.pump();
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
          // Stub: senza, il widget ripiegherebbe su SeasonService e
          // servirebbe Firebase inizializzato.
          statoBetaStream: const Stream<StatoBeta>.empty(),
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
          // Stub: senza, il widget ripiegherebbe su SeasonService e
          // servirebbe Firebase inizializzato.
          statoBetaStream: const Stream<StatoBeta>.empty(),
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
