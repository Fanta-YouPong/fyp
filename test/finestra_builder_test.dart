import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/stato_beta.dart';
import 'package:fyp/core/widgets/finestra_builder.dart';
import 'package:fyp/features/bootstrap/app_prefetch.dart';

void main() {
  testWidgets(
    'il calendario precaricato innesta ANCHE se arriva dopo il montaggio',
    (tester) async {
      // Da quando il precaricamento non trattiene piu' l'avvio, i suoi dati
      // possono arrivare DOPO che questa schermata e' gia' montata. Con
      // l'innesto una volta sola si leggeva un PrefetchScope ancora vuoto, lo
      // si dava per fatto, e la card della prossima giornata restava su
      // «Calendario in arrivo» — un messaggio SBAGLIATO, non un'attesa —
      // finche' non arrivava il primo snapshot di Firestore.
      final giornate = [
        FantagiornataModel(
          id: 'g1',
          numero: 1,
          stato: StatoGiornata.programmata,
          dataInizio: DateTime.now().add(const Duration(days: 2)),
          dataFine: DateTime.now().add(const Duration(days: 2, hours: 5)),
        ),
      ];

      Widget albero(PrefetchedData? dati) => MaterialApp(
        home: PrefetchScope(
          data: dati,
          child: FinestraBuilder(
            // Lo stream NON emette mai: se la finestra si apre, e' merito
            // dell'innesto e di nient'altro.
            giornateStream: const Stream<List<FantagiornataModel>>.empty(),
            statoBetaStream: const Stream<StatoBeta>.empty(),
            builder: (context, finestra) =>
                Text(finestra.aperta ? 'aperta' : finestra.motivo.name),
          ),
        ),
      );

      await tester.pumpWidget(albero(null));
      await tester.pump();
      expect(find.text('indisponibile'), findsOneWidget);

      // Il precaricamento si conclude ora.
      await tester.pumpWidget(albero(PrefetchedData(giornate: giornate)));
      await tester.pump();

      expect(find.text('aperta'), findsOneWidget);
    },
  );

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
  testWidgets('avanza dopo dataFine senza attendere un tick al minuto', (
    tester,
  ) async {
    var now = DateTime.utc(2026, 10, 18, 21, 58, 59);
    final fine = now.add(const Duration(seconds: 1));
    await tester.pumpWidget(
      MaterialApp(
        home: FinestraBuilder(
          now: () => now,
          giornateStream: Stream.value([
            FantagiornataModel(
              id: 'g02',
              numero: 2,
              stato: StatoGiornata.chiusa,
              dataInizio: now.subtract(const Duration(days: 1)),
              deadline: now.subtract(const Duration(days: 1)),
              dataFine: fine,
            ),
            FantagiornataModel(
              id: 'g03',
              numero: 3,
              aperturaAt: fine,
              dataInizio: now.add(const Duration(days: 10)),
              deadline: now.add(const Duration(days: 10)),
            ),
          ]),
          statoBetaStream: const Stream<StatoBeta>.empty(),
          builder: (context, f) => Text('${f.giornataTarget?.id}:${f.aperta}'),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('g02:false'), findsOneWidget);
    now = fine;
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('g02:false'), findsOneWidget);
    now = fine.add(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.text('g03:true'), findsOneWidget);
  });
}
