import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/stato_beta.dart';
import 'package:fyp/features/home/widgets/home_reminder.dart';

/// Giornata futura: la finestra di schieramento si chiude a dataInizio−15min,
/// quindi con l'inizio fra tre giorni la finestra è aperta.
List<FantagiornataModel> _calendarioAperto() => [
  FantagiornataModel(
    id: 'g8',
    numero: 8,
    stato: StatoGiornata.programmata,
    dataInizio: DateTime.now().add(const Duration(days: 3)),
    dataFine: DateTime.now().add(const Duration(days: 3, hours: 6)),
  ),
];

/// Giornata già iniziata: la finestra è chiusa.
List<FantagiornataModel> _calendarioChiuso() => [
  FantagiornataModel(
    id: 'g8',
    numero: 8,
    stato: StatoGiornata.chiusa,
    dataInizio: DateTime.now().subtract(const Duration(hours: 2)),
    dataFine: DateTime.now().add(const Duration(hours: 4)),
  ),
];

const _formazioneCompleta = (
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

const _formazioneParziale = (titolari: ['t1', 't2'], panchina: <String>[]);

/// Il calendario e la formazione arrivano da stream: un solo `pump` osserva
/// lo stato PRIMA che siano arrivati, cioè non osserva nulla. Si pompa finché
/// non si sono posati.
Future<void> posa(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump();
}

Future<void> monta(
  WidgetTester tester, {
  bool rosaCompletata = true,
  int mancantiRosa = 0,
  bool? mercatoAperto = true,
  bool onboardingVisto = true,
  FormazioneSalvata? formazione,
  bool finestraAperta = true,
}) {
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: HomeReminder(
          uid: 'u1',
          onboardingVisto: onboardingVisto,
          rosaCompletata: rosaCompletata,
          mancantiRosa: mancantiRosa,
          mercatoAperto: mercatoAperto,
          lineupStream: Stream.value(formazione),
          giornateStream: Stream.value(
            finestraAperta ? _calendarioAperto() : _calendarioChiuso(),
          ),
          statoBetaStream: Stream.value(StatoBeta.assente),
        ),
      ),
    ),
  );
}

final _rosa = find.byKey(const ValueKey('home-roster-incomplete'));
final _formazione = find.byKey(const ValueKey('home-lineup-incomplete'));

void main() {
  testWidgets('rosa incompleta: si chiede la rosa, e SOLO la rosa', (
    tester,
  ) async {
    // Il caso che era rotto: prima i due avvisi nascevano da condizioni
    // disgiunte e comparivano insieme, e quello sulla formazione mandava
    // l'utente su una schermata che gli diceva di tornare indietro.
    await monta(
      tester,
      rosaCompletata: false,
      mancantiRosa: 4,
      formazione: _formazioneParziale,
    );
    await posa(tester);

    expect(_rosa, findsOneWidget);
    expect(_formazione, findsNothing);
    expect(find.textContaining('4 atleti'), findsOneWidget);
  });

  testWidgets('rosa pronta e formazione da fare: si chiede la formazione', (
    tester,
  ) async {
    await monta(tester, formazione: _formazioneParziale);
    await posa(tester);

    expect(_formazione, findsOneWidget);
    expect(_rosa, findsNothing);
  });

  testWidgets('formazione completa: il promemoria sparisce da sé', (
    tester,
  ) async {
    await monta(tester, formazione: _formazioneCompleta);
    await posa(tester);

    expect(_formazione, findsNothing);
    expect(_rosa, findsNothing);
  });

  testWidgets('finestra chiusa: nessun invito a un\'azione impossibile', (
    tester,
  ) async {
    await monta(tester, formazione: _formazioneParziale, finestraAperta: false);
    await posa(tester);

    expect(_formazione, findsNothing);
  });

  testWidgets('giornata a PRONOSTICI: nessun invito a schierare', (
    tester,
  ) async {
    // TP-001 §1: nelle Fantagiornate Torneo la finestra e' aperta, ma si
    // compila la scheda dei pronostici. Una formazione «incompleta» li' non
    // manda perso niente: e' la regola che IncompleteLineupCard aveva gia'
    // su main (`formazioneAperta`), portata nel promemoria che la sostituisce.
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeReminder(
            uid: 'u1',
            onboardingVisto: true,
            rosaCompletata: true,
            mancantiRosa: 0,
            mercatoAperto: true,
            lineupStream: Stream.value(_formazioneParziale),
            giornateStream: Stream.value([
              FantagiornataModel(
                id: 'g8',
                numero: 8,
                tipo: TipoGiornata.torneo,
                stato: StatoGiornata.programmata,
                dataInizio: DateTime.now().add(const Duration(days: 3)),
                dataFine: DateTime.now().add(const Duration(days: 3, hours: 6)),
              ),
            ]),
            statoBetaStream: Stream.value(StatoBeta.assente),
          ),
        ),
      ),
    );
    await posa(tester);

    expect(_formazione, findsNothing);
    expect(_rosa, findsNothing);
  });

  testWidgets('prima del primo dato non lampeggia alcun avviso', (
    tester,
  ) async {
    // Lo stream non ha ancora emesso: la formazione è sconosciuta, e uno
    // sconosciuto non è un «manca».
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeReminder(
            uid: 'u1',
            onboardingVisto: true,
            rosaCompletata: true,
            mancantiRosa: 0,
            mercatoAperto: true,
            lineupStream: const Stream<FormazioneSalvata?>.empty(),
            giornateStream: Stream.value(_calendarioAperto()),
            statoBetaStream: Stream.value(StatoBeta.assente),
          ),
        ),
      ),
    );
    await posa(tester);

    expect(_formazione, findsNothing);
    expect(_rosa, findsNothing);
  });

  testWidgets('durante l\'onboarding non si chiede nulla', (tester) async {
    await monta(
      tester,
      onboardingVisto: false,
      rosaCompletata: false,
      mancantiRosa: 25,
    );
    await posa(tester);

    expect(_rosa, findsNothing);
    expect(_formazione, findsNothing);
  });

  testWidgets('non c\'è mai più di un promemoria a schermo', (tester) async {
    for (final rosa in [true, false]) {
      for (final formazione in [_formazioneCompleta, _formazioneParziale]) {
        for (final aperta in [true, false]) {
          // Si smonta tutto fra un caso e l'altro: `FinestraBuilder` si
          // iscrive in `initState`, quindi riusando lo stesso State il
          // calendario del caso precedente resterebbe in vigore e la finestra
          // non si chiuderebbe mai.
          await tester.pumpWidget(const SizedBox());
          await monta(
            tester,
            rosaCompletata: rosa,
            mancantiRosa: rosa ? 0 : 3,
            formazione: formazione,
            finestraAperta: aperta,
          );
          await posa(tester);

          // Non la cardinalita' — che `_disegna` garantisce per costruzione,
          // quindi non potrebbe mai fallire — ma QUALE dei due compare.
          final parziale = identical(formazione, _formazioneParziale);
          final attesa = !rosa
              ? _rosa
              : (aperta && parziale)
              ? _formazione
              : null;
          final motivo = 'rosa=$rosa aperta=$aperta parziale=$parziale';

          if (attesa == null) {
            expect(_rosa, findsNothing, reason: motivo);
            expect(_formazione, findsNothing, reason: motivo);
          } else {
            expect(attesa, findsOneWidget, reason: motivo);
            final altra = identical(attesa, _rosa) ? _formazione : _rosa;
            expect(altra, findsNothing, reason: motivo);
          }
        }
      }
    }
  });

  testWidgets('senza rosa completa non apre l\'ascolto della formazione', (
    tester,
  ) async {
    // Senza rosa non esiste alcuna formazione da schierare: tenere aperto un
    // listener Firestore su lineups/current sarebbe una lettura viva per un
    // dato che non si puo' nemmeno usare — proprio a chi resta piu' a lungo
    // su questa schermata.
    var ascolti = 0;
    final sorgente = Stream<FormazioneSalvata?>.multi((c) {
      ascolti++;
      c.add(_formazioneParziale);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeReminder(
            uid: 'u1',
            onboardingVisto: true,
            rosaCompletata: false,
            mancantiRosa: 5,
            mercatoAperto: true,
            lineupStream: sorgente,
            giornateStream: Stream.value(_calendarioAperto()),
            statoBetaStream: Stream.value(StatoBeta.assente),
          ),
        ),
      ),
    );
    await posa(tester);

    expect(ascolti, 0, reason: 'nessuna lettura viva quando non serve');
    expect(_rosa, findsOneWidget);
  });

  testWidgets('completata la rosa, l\'ascolto si apre e il promemoria passa', (
    tester,
  ) async {
    var ascolti = 0;
    Stream<FormazioneSalvata?> sorgente() =>
        Stream<FormazioneSalvata?>.multi((c) {
          ascolti++;
          c.add(_formazioneParziale);
        });

    Widget albero({required bool rosaCompletata}) => MaterialApp(
      home: Scaffold(
        body: HomeReminder(
          uid: 'u1',
          onboardingVisto: true,
          rosaCompletata: rosaCompletata,
          mancantiRosa: rosaCompletata ? 0 : 5,
          mercatoAperto: true,
          lineupStream: sorgente(),
          giornateStream: Stream.value(_calendarioAperto()),
          statoBetaStream: Stream.value(StatoBeta.assente),
        ),
      ),
    );

    await tester.pumpWidget(albero(rosaCompletata: false));
    await posa(tester);
    expect(_rosa, findsOneWidget);
    expect(ascolti, 0);

    // La rosa si completa mentre la Home e' aperta.
    await tester.pumpWidget(albero(rosaCompletata: true));
    await posa(tester);

    expect(ascolti, 1, reason: 'ora la formazione serve davvero');
    expect(_rosa, findsNothing);
    expect(_formazione, findsOneWidget);
  });

  testWidgets('mercato chiuso: l\'avviso cambia tono, non messaggio', (
    tester,
  ) async {
    await monta(
      tester,
      rosaCompletata: false,
      mancantiRosa: 2,
      mercatoAperto: false,
    );
    await posa(tester);

    expect(find.text('Ultima possibilità'), findsOneWidget);
  });

  testWidgets('stato del mercato ignoto: non si afferma nulla su di esso', (
    tester,
  ) async {
    await monta(
      tester,
      rosaCompletata: false,
      mancantiRosa: 2,
      mercatoAperto: null,
    );
    await posa(tester);

    expect(find.text('Completa la tua rosa'), findsOneWidget);
    expect(find.text('Mercato aperto'), findsNothing);
    expect(find.text('Ultima possibilità'), findsNothing);
  });
}
