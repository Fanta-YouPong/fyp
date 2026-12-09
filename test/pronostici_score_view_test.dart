// DETTAGLIO DEL PUNTEGGIO DI UNA GIORNATA TORNEO (fyp #58, TP-001 §3).
//
// I campi letti sono quelli che il motore di calcolo scrive su
// `users/{uid}/scores/{gid}` (gestfyp `functions/phases/calcolo.js`):
// `tipo`, `ufficio`, `ufficioMotivo` e la mappa `pronostici`
// (`base`, `puntiPronostici`, `corrette`, `errate`, `annullate`,
// `versioneScheda`).

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/giornata_score_model.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/features/scores/widgets/pronostici_score_view.dart';

Future<GiornataScoreModel> _score(Map<String, dynamic> dati) async {
  final db = FakeFirebaseFirestore();
  await db.collection('scores').doc('g11').set(dati);
  return GiornataScoreModel.fromFirestore(
    await db.collection('scores').doc('g11').get(),
  );
}

/// Uno score come lo scrive `esitoTorneo` con una scheda valida.
Map<String, dynamic> _schedaValida({
  num punti = 6,
  int corrette = 2,
  int errate = 8,
  int annullate = 0,
}) => {
  'punteggioCalcolato': 60 + punti,
  'punteggioFinale': 60 + punti,
  'punti': 60 + punti,
  'ufficio': false,
  'ufficioMotivo': null,
  'dettaglio': const [],
  'tipo': 'torneo',
  'formulaVersion': 'TOURNAMENT_PREDICTIONS_V1',
  'pronostici': <String, dynamic>{
    'base': 60,
    'puntiPronostici': punti,
    'corrette': corrette,
    'errate': errate,
    'annullate': annullate,
    'versioneScheda': 3,
  },
};

/// Uno score come lo scrive `esitoTorneo` senza scheda valida.
Map<String, dynamic> get _senzaScheda => {
  'punteggioCalcolato': 44,
  'punteggioFinale': 44,
  'punti': 44,
  'ufficio': true,
  'ufficioMotivo': 'schedaMancante',
  'dettaglio': const [],
  'tipo': 'torneo',
  'pronostici': {
    'base': null,
    'puntiPronostici': 0,
    'corrette': 0,
    'errate': 0,
    'annullate': 0,
    'versioneScheda': null,
  },
};

Future<void> _mostra(WidgetTester tester, GiornataScoreModel score) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(body: PronosticiScoreView(score: score)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('GiornataScoreModel — campi del contratto TP-001', () {
    test('legge tipo, motivo d\'ufficio e la scomposizione', () async {
      final s = await _score(_schedaValida());
      expect(s.tipo, TipoGiornata.torneo);
      expect(s.aPronostici, isTrue);
      expect(s.ufficio, isFalse);
      expect(s.punteggioFinale, 66);
      expect(s.pronostici, isNotNull);
      expect(s.pronostici!.base, 60);
      expect(s.pronostici!.puntiPronostici, 6);
      expect(s.pronostici!.corrette, 2);
      expect(s.pronostici!.versioneScheda, 3);
    });

    test('senza scheda: 44, base nulla, motivo `schedaMancante`', () async {
      final s = await _score(_senzaScheda);
      expect(s.punteggioFinale, 44);
      expect(s.ufficio, isTrue);
      expect(s.ufficioMotivo, 'schedaMancante');
      // §3: il 44 sostituisce la giornata e NON riceve la base 60.
      expect(s.pronostici!.base, isNull);
    });

    test('uno score senza `tipo` resta di campionato', () async {
      final s = await _score({'punti': 70, 'dettaglio': const []});
      expect(s.tipo, TipoGiornata.campionato);
      expect(s.aPronostici, isFalse);
      expect(s.pronostici, isNull);
    });

    test('lo score di campionato non cambia forma', () async {
      final s = await _score({
        'punti': 71.5,
        'ufficio': false,
        'tipo': 'campionato',
        'dettaglio': [
          {'playerId': 'p1', 'votoFinale': 7.0},
        ],
      });
      expect(s.aPronostici, isFalse);
      expect(s.dettaglio, hasLength(1));
      expect(s.punteggioFinale, 71.5);
    });
  });

  group('PronosticiScoreView', () {
    testWidgets('rivela gli esiti in sequenza una volta per giornata', (
      tester,
    ) async {
      final dati = _schedaValida();
      (dati['pronostici'] as Map<String, dynamic>)['dettaglio'] = [
        for (final (id, esito) in [('q1', 'corretta'), ('q2', 'errata')])
          {'questionId': id, 'esito': esito, 'puntiAssegnati': 0},
      ];
      final score = await _score(dati);
      final memoria = PageStorageBucket();
      Widget app({required bool mostra}) => MaterialApp(
        home: PageStorage(
          bucket: memoria,
          child: Scaffold(
            body: mostra
                ? PronosticiScoreView(key: const ValueKey('g11'), score: score)
                : const SizedBox.shrink(),
          ),
        ),
      );
      final indicatori = find.descendant(
        of: find.byType(PronosticiScoreView),
        matching: find.byType(FadeTransition),
      );
      List<double> opacita() => tester
          .widgetList<FadeTransition>(indicatori)
          .map((indicatore) => indicatore.opacity.value)
          .toList();

      await tester.pumpWidget(app(mostra: true));
      expect(opacita(), [0, 0]);
      await tester.pump(const Duration(milliseconds: 100));
      final durante = opacita();
      expect(durante.first, greaterThan(durante.last));
      await tester.pumpAndSettle();
      expect(opacita(), [1, 1]);
      await tester.pumpWidget(app(mostra: false));
      await tester.pumpWidget(app(mostra: true));
      expect(opacita(), [1, 1]);
    });

    testWidgets('confronta risposte e soluzioni e filtra gli esiti', (
      tester,
    ) async {
      final dati = _schedaValida();
      (dati['pronostici'] as Map<String, dynamic>)['dettaglio'] = [
        {
          'questionId': 'standard-1',
          'esito': 'corretta',
          'risposta': 'Sì',
          'soluzione': 'Sì',
          'puntiAssegnati': 2,
        },
        {
          'questionId': 'standard-2',
          'esito': 'errata',
          'risposta': 'Sì',
          'soluzione': 'No',
          'soluzioni': ['No', 'Parità'],
          'puntiAssegnati': 0,
        },
        {
          'questionId': 'standard-3',
          'esito': 'nonRisposta',
          'soluzione': 'No',
          'puntiAssegnati': 0,
        },
        {
          'questionId': 'intermediate-1',
          'esito': 'annullata',
          'puntiAssegnati': 3,
        },
        'formato precedente',
      ];
      await _mostra(tester, await _score(dati));
      final errate = find.text('Errate');
      await tester.scrollUntilVisible(errate, 180);
      await tester.tap(errate);
      await tester.pumpAndSettle();
      expect(find.text('Domanda 1'), findsNothing);
      expect(find.text('Domanda 4'), findsNothing);
      final domanda = find.text('Domanda 2');
      await tester.scrollUntilVisible(domanda, 180);
      await tester.tap(domanda);
      await tester.pumpAndSettle();
      expect(find.text('La tua risposta'), findsOneWidget);
      expect(find.text('Sì'), findsOneWidget);
      expect(find.text('Soluzione'), findsOneWidget);
      expect(find.text('No · Parità'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'a 320 px e testo 200% il dettaglio resta leggibile senza animazioni',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 640);
        addTearDown(tester.view.reset);
        final dati = _schedaValida();
        (dati['pronostici'] as Map<String, dynamic>)['dettaglio'] = [
          {
            'questionId': 'q1',
            'esito': 'nonRisposta',
            'soluzione': 'Più di dieci giocatori supereranno il girone',
            'puntiAssegnati': 0,
          },
        ];
        final score = await _score(dati);
        const domanda =
            'Quanti giocatori supereranno il girone al Top 2 maschile?';
        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                disableAnimations: true,
                textScaler: const TextScaler.linear(2),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: PronosticiScoreView(
                score: score,
                testiDomande: Future.value({'q1': domanda}),
              ),
            ),
          ),
        );
        final indicatori = find.descendant(
          of: find.byType(PronosticiScoreView),
          matching: find.byType(FadeTransition),
        );
        expect(tester.widget<FadeTransition>(indicatori).opacity.value, 1);
        await tester.pumpAndSettle();
        final riga = find.text(domanda);
        await tester.scrollUntilVisible(riga, 120);
        await tester.pumpAndSettle();
        await tester.tap(riga);
        await tester.pumpAndSettle();
        expect(find.text('Nessuna risposta'), findsOneWidget);
        expect(
          find.text('Più di dieci giocatori supereranno il girone'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets('scheda valida: 60 come addendo, poi i punti, poi il totale', (
      tester,
    ) async {
      await _mostra(tester, await _score(_schedaValida()));

      expect(find.text('Base della scheda'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('pronostici-riga-base')),
        findsOneWidget,
      );
      expect(find.text('60'), findsOneWidget);
      expect(find.text('+6'), findsOneWidget);
      expect(find.textContaining('2 corrette'), findsOneWidget);
      expect(find.textContaining('8 sbagliate'), findsOneWidget);
      // Il totale è quello che vale in classifica: 60 + 6.
      expect(find.text('66'), findsNWidgets(2));
      expect(find.textContaining('44'), findsNothing);
    });

    testWidgets('le domande annullate si dicono solo quando ci sono', (
      tester,
    ) async {
      await _mostra(tester, await _score(_schedaValida()));
      expect(find.textContaining('annullat'), findsNothing);

      await _mostra(
        tester,
        // §5: valore pieno a chi ha una scheda valida.
        await _score(
          _schedaValida(punti: 9, corrette: 2, errate: 7, annullate: 1),
        ),
      );
      expect(find.textContaining('1 annullata'), findsOneWidget);
    });

    testWidgets('accordo di numero al singolare', (tester) async {
      await _mostra(
        tester,
        await _score(_schedaValida(punti: 1, corrette: 1, errate: 9)),
      );
      expect(find.textContaining('1 corretta'), findsOneWidget);
      expect(find.textContaining('9 sbagliate'), findsOneWidget);
    });

    testWidgets('senza scheda: 44 d\'ufficio, nessuna base 60', (tester) async {
      await _mostra(tester, await _score(_senzaScheda));

      expect(find.text('Scheda non compilata'), findsOneWidget);
      expect(find.text('44'), findsOneWidget);
      expect(find.textContaining('44 punti d\'ufficio'), findsOneWidget);
      expect(find.byKey(const ValueKey('pronostici-riga-base')), findsNothing);
      expect(find.text('Base della scheda'), findsNothing);
    });

    // #105: il 44 di una giornata torneo non è sempre «scheda mancante».
    // Chi completa la rosa dopo la deadline riceve il 44 con motivo
    // `iscrizioneTardiva` (gestfyp calcolo.js, esitoTardivo), e il testo
    // deve dire quello, come la Home.
    testWidgets('rosa completata dopo la deadline: il motivo è quello vero', (
      tester,
    ) async {
      final dati = Map<String, dynamic>.of(_senzaScheda)
        ..['ufficioMotivo'] = 'iscrizioneTardiva';
      await _mostra(tester, await _score(dati));

      expect(find.text('Rosa completata dopo la deadline'), findsOneWidget);
      expect(
        find.textContaining('completata dopo la deadline di questa giornata'),
        findsOneWidget,
      );
      expect(find.text('Scheda non compilata'), findsNothing);
      expect(find.textContaining('Nessuna scheda'), findsNothing);
      expect(find.textContaining('44 punti d\'ufficio'), findsOneWidget);
    });

    testWidgets('senza motivo il 44 non attribuisce una causa', (tester) async {
      final dati = Map<String, dynamic>.of(_senzaScheda)
        ..['ufficioMotivo'] = null;
      await _mostra(tester, await _score(dati));

      expect(find.text('Punteggio d\'ufficio'), findsOneWidget);
      expect(find.text('Scheda non compilata'), findsNothing);
      expect(find.textContaining('Nessuna scheda'), findsNothing);
    });

    testWidgets('la correzione admin è già dentro il totale mostrato', (
      tester,
    ) async {
      // `punteggioFinale = punteggioCalcolato + correzioneAdmin`: la vista
      // mostra il finale, che è quello che vale.
      final dati = _schedaValida();
      dati['punteggioFinale'] = 68;
      dati['punti'] = 68;
      dati['correzioneAdmin'] = 2;
      await _mostra(tester, await _score(dati));
      expect(find.text('68'), findsNWidgets(2));
    });
  });
}
