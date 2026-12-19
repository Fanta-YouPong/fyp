import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/giornata_score_model.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/widgets/vote_badge.dart';
import 'package:fyp/features/scores/widgets/pagella_widgets.dart';
import 'package:fyp/features/scores/widgets/voto_breakdown_widgets.dart';

void main() {
  group('PagellaCompactCard', () {
    testWidgets('legacy non mostra il delta e il tap apre il fallback', (
      tester,
    ) async {
      const slot = ScoreDetail(playerId: 'p1', votoFinale: 7.5);

      await tester.pumpWidget(_compactApp(slot));

      expect(tester.getSize(find.byType(PagellaCompactCard)).width, 122);
      expect(find.byType(VotoDeltaChip), findsNothing);
      expect(find.byTooltip('Apri dettaglio voto'), findsOneWidget);
      expect(find.bySemanticsLabel('Pagella di Giocatore Uno'), findsOneWidget);
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('Pagella di Giocatore Uno'))
            .flagsCollection
            .isButton,
        isTrue,
      );

      await _tapNearLeadingEdge(tester, find.byType(PagellaCompactCard));
      await _finishSheetAnimation(tester);

      expect(find.text('Dettaglio voto'), findsOneWidget);
      expect(
        find.text(
          'Il dettaglio di bonus e malus non è disponibile per questa giornata.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('espone un solo nodo azionabile con tutti i dati leggibili', (
      tester,
    ) async {
      await tester.pumpWidget(_compactApp(_slotWithAllStates()));

      final semantics = tester.getSemantics(
        find.bySemanticsLabel('Pagella di Giocatore Uno'),
      );
      final data = semantics.getSemanticsData();

      expect(data.flagsCollection.isButton, isTrue);
      expect(data.hasAction(ui.SemanticsAction.tap), isTrue);
      expect(data.value, contains('Voto 7,5'));
      expect(data.value, contains('Arrotondamento più 1,5'));
      expect(data.value, contains('2ª categoria'));
      expect(data.value, contains('Subentrato'));
      expect(data.value, contains('Voto politico'));
      expect(data.value, contains("Voto assegnato d'ufficio dall'admin"));
      expect(data.hint, 'Apri il dettaglio del voto');
      expect(find.semantics.byAction(ui.SemanticsAction.tap), findsOneWidget);
    });

    testWidgets('con breakdown mostra il delta e apre le righe evento', (
      tester,
    ) async {
      final slot = _slotWithBreakdown();

      await tester.pumpWidget(_compactApp(slot));

      expect(find.byType(VotoDeltaChip), findsOneWidget);
      expect(find.text('+1,5'), findsOneWidget);

      await tester.tap(find.byType(PagellaCompactCard));
      await _finishSheetAnimation(tester);

      expect(find.text('Vittoria inattesa'), findsOneWidget);
      await tester.tap(find.text('Mostra calcolo completo'));
      await tester.pumpAndSettle();
      expect(find.text('Vittoria inattesa'), findsNWidgets(2));
    });

    testWidgets('è attivabile da tastiera', (tester) async {
      const slot = ScoreDetail(playerId: 'p1', votoFinale: 7.5);

      await _expectKeyboardOpensSheet(tester, _compactApp(slot));
    });

    testWidgets('con breakdown non va in overflow nello spazio compatto', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 152,
              child: Row(
                children: [
                  PagellaCompactCard(
                    slot: _slotWithBreakdown(),
                    player: _player,
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('a scala 2 non riduce voto e delta con una trasformazione', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _compactScaledApp(
          _slotWithBreakdown(),
          player: _longNamePlayer,
          textScaler: TextScaler.linear(2),
        ),
      );

      expect(find.byType(FittedBox), findsNothing);
      expect(find.text('7,5').hitTestable(), findsOneWidget);
      expect(find.text('+1,5').hitTestable(), findsOneWidget);
      expect(tester.getRect(find.text('7,5')).height, greaterThanOrEqualTo(24));
      expect(
        tester.getRect(find.text('+1,5')).height,
        greaterThanOrEqualTo(24),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('PagellaSlotCard', () {
    testWidgets('player tap stays separate from vote breakdown tap', (
      tester,
    ) async {
      PlayerModel? tapped;
      var tapCount = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PagellaSlotCard(
              slot: _slotWithBreakdown(),
              players: {'p1': _player},
              onPlayerTap: (player) {
                tapped = player;
                tapCount++;
              },
            ),
          ),
        ),
      );

      expect(
        find.bySemanticsLabel('Dettaglio giocatore Giocatore Uno'),
        findsOneWidget,
      );

      final playerSemantics = tester.getSemantics(
        find.bySemanticsLabel('Dettaglio giocatore Giocatore Uno'),
      );
      expect(
        playerSemantics.getSemanticsData().hasAction(ui.SemanticsAction.tap),
        isTrue,
      );
      tester.binding.performSemanticsAction(
        ui.SemanticsActionEvent(
          type: ui.SemanticsAction.tap,
          nodeId: playerSemantics.id,
          viewId: tester.view.viewId,
        ),
      );
      await tester.pump();
      expect(tapped, same(_player));
      expect(tapCount, 1);
      expect(find.text('Dettaglio voto'), findsNothing);

      await tester.tap(find.byType(VoteBadge));
      await _finishSheetAnimation(tester);
      expect(find.text('Dettaglio voto'), findsOneWidget);
    });

    testWidgets('legacy non mostra il delta e il tap apre il fallback', (
      tester,
    ) async {
      const slot = ScoreDetail(playerId: 'p1', votoFinale: 7.5);

      await tester.pumpWidget(_slotApp(slot));

      expect(find.byType(VotoDeltaChip), findsNothing);
      expect(find.byTooltip('Apri dettaglio voto'), findsOneWidget);
      expect(find.bySemanticsLabel('Pagella di Giocatore Uno'), findsOneWidget);
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('Pagella di Giocatore Uno'))
            .flagsCollection
            .isButton,
        isTrue,
      );

      await _tapNearLeadingEdge(tester, find.byType(PagellaSlotCard));
      await _finishSheetAnimation(tester);

      expect(find.text('Dettaglio voto'), findsOneWidget);
      expect(
        find.text(
          'Il dettaglio di bonus e malus non è disponibile per questa giornata.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('espone un solo nodo azionabile con tutti i dati leggibili', (
      tester,
    ) async {
      await tester.pumpWidget(_slotApp(_slotWithAllStates()));

      final semantics = tester.getSemantics(
        find.bySemanticsLabel('Pagella di Titolare Storico'),
      );
      final data = semantics.getSemanticsData();

      expect(data.flagsCollection.isButton, isTrue);
      expect(data.hasAction(ui.SemanticsAction.tap), isTrue);
      expect(data.value, contains('Voto 7,5'));
      expect(data.value, contains('Arrotondamento più 1,5'));
      expect(data.value, contains('2ª categoria'));
      expect(data.value, contains('Subentrato per Titolare Storico'));
      expect(data.value, contains('Voto politico'));
      expect(data.value, contains("Voto assegnato d'ufficio dall'admin"));
      expect(data.hint, 'Apri il dettaglio del voto');
      expect(find.semantics.byAction(ui.SemanticsAction.tap), findsOneWidget);
    });

    testWidgets('subentro leggibile con animazioni ridotte', (tester) async {
      const slot = ScoreDetail(
        playerId: 'p1',
        titolareId: 'p2',
        votoFinale: 7.5,
        sostituito: true,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: PagellaSlotCard(slot: slot, players: {'p1': _player}),
            ),
          ),
        ),
      );
      expect(find.text('Subentrato'), findsOneWidget);
      expect(find.textContaining('Titolare non disponibile'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);
      expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('il voto politico arriva alla pastiglia dal modello', (
      tester,
    ) async {
      // REGOLAMENTO: la pastiglia di uno slot politico e' NEUTRA per
      // SEMANTICA, non per valore. Il flag deve arrivare da
      // ScoreDetail.votoPolitico: dedurlo dal numero cablerebbe una regola
      // di gioco nella UI, e un cambio di regolamento la romperebbe in
      // silenzio. Qui si verifica il passaggio del DATO, non il colore: il
      // colore e' gia' congelato dai golden del componente.
      await tester.pumpWidget(_slotApp(_slotWithAllStates()));

      final badge = tester.widget<VoteBadge>(find.byType(VoteBadge));
      expect(badge.votoPolitico, isTrue);
      expect(badge.value, 7.5);
    });

    testWidgets('uno slot normale non e mai marcato politico', (tester) async {
      await tester.pumpWidget(_slotApp(_slotWithBreakdown()));

      expect(
        tester.widget<VoteBadge>(find.byType(VoteBadge)).votoPolitico,
        isFalse,
      );
    });

    testWidgets('con breakdown mostra il delta e apre le righe evento', (
      tester,
    ) async {
      final slot = _slotWithBreakdown();

      await tester.pumpWidget(_slotApp(slot));

      expect(find.byType(VotoDeltaChip), findsOneWidget);
      expect(find.text('+1,5'), findsOneWidget);

      await tester.tap(find.byType(PagellaSlotCard));
      await _finishSheetAnimation(tester);

      expect(find.text('Vittoria inattesa'), findsOneWidget);
      await tester.tap(find.text('Mostra calcolo completo'));
      await tester.pumpAndSettle();
      expect(find.text('Vittoria inattesa'), findsNWidgets(2));
    });

    testWidgets('è attivabile da tastiera', (tester) async {
      const slot = ScoreDetail(playerId: 'p1', votoFinale: 7.5);

      await _expectKeyboardOpensSheet(tester, _slotApp(slot));
    });

    testWidgets('con breakdown non va in overflow a 320 px', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_slotApp(_slotWithBreakdown()));

      expect(tester.takeException(), isNull);
    });

    testWidgets('resta leggibile a 320 px con scala testo 2 e nome lungo', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _slotScaledApp(
          _slotWithBreakdown(),
          player: _longNamePlayer,
          textScaler: TextScaler.linear(2),
        ),
      );

      expect(find.text('7,5').hitTestable(), findsOneWidget);
      expect(find.text('+1,5').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('historical bench row forwards player tap', (tester) async {
    PlayerModel? tapped;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PagellaRosterRow(
            player: _player,
            ruolo: RuoloPagella.panchina,
            voto: 6,
            onPlayerTap: (player) => tapped = player,
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('pagella-roster-player-p1')));
    expect(tapped, same(_player));
  });

  group('UfficioView', () {
    // `punteggio` aveva `= 44` come default. Nessun chiamante lo usava, ma un
    // valore predefinito qui è una bugia che aspetta: sarebbe comparso solo
    // nel caso in cui il punteggio reale fosse DIVERSO da 44 — cioè dopo una
    // correzione amministrativa, l'unico momento in cui la cifra conta.
    // Ora è obbligatorio, e questo test verifica che venga davvero mostrato.
    testWidgets('mostra il punteggio ricevuto, non una costante', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: UfficioView(punteggio: 50))),
      );

      expect(find.text('50 punti d\'ufficio'), findsOneWidget);
      expect(find.text('44 punti d\'ufficio'), findsNothing);
    });

    // #105: il testo era uno solo, «Nessuna formazione salvata… (regolamento
    // §8.7)», per qualunque motivo. Il §8.7 non esiste e il motore scrive
    // tre motivi distinti (gestfyp functions/phases/calcolo.js).
    String testoDi(WidgetTester tester) => tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .join('\n');

    Future<void> pompa(WidgetTester tester, String? motivo) =>
        tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: UfficioView(punteggio: 50, motivo: motivo)),
          ),
        );

    testWidgets('formazioneMancante: nessuna formazione valida alla deadline', (
      tester,
    ) async {
      await pompa(tester, 'formazioneMancante');

      expect(find.text('Formazione non inserita'), findsOneWidget);
      expect(
        find.textContaining('non risultava salvata alcuna formazione valida'),
        findsOneWidget,
      );
      expect(testoDi(tester), isNot(contains('§')));
    });

    testWidgets('iscrizioneTardiva: rosa completata dopo la deadline', (
      tester,
    ) async {
      await pompa(tester, 'iscrizioneTardiva');

      expect(find.text('Rosa completata dopo la deadline'), findsOneWidget);
      expect(
        find.textContaining('completata dopo la deadline di questa giornata'),
        findsOneWidget,
      );
      expect(find.text('Formazione non inserita'), findsNothing);
      expect(testoDi(tester), isNot(contains('§')));
    });

    testWidgets('schedaMancante: nessuna scheda di pronostici valida', (
      tester,
    ) async {
      await pompa(tester, 'schedaMancante');

      expect(find.text('Scheda di pronostici non inserita'), findsOneWidget);
      expect(
        find.textContaining('alcuna scheda di pronostici valida'),
        findsOneWidget,
      );
      expect(find.text('Formazione non inserita'), findsNothing);
      expect(testoDi(tester), isNot(contains('§')));
    });

    testWidgets('senza motivo il testo è neutro: non inventa una causa', (
      tester,
    ) async {
      await pompa(tester, null);

      expect(find.text('Punteggio d\'ufficio'), findsOneWidget);
      final testo = testoDi(tester);
      expect(testo, isNot(contains('formazione')));
      expect(testo, isNot(contains('scheda')));
      expect(testo, isNot(contains('§')));
    });

    testWidgets('un motivo sconosciuto vale come nessun motivo', (
      tester,
    ) async {
      await pompa(tester, 'motivoFuturo');

      expect(find.text('Punteggio d\'ufficio'), findsOneWidget);
    });

    testWidgets('arrotonda senza decimali', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: UfficioView(punteggio: 44.0))),
      );

      expect(find.text('44 punti d\'ufficio'), findsOneWidget);
    });
  });
}

final _player = PlayerModel(
  id: 'p1',
  nome: 'Giocatore Uno',
  categoria: 2,
  rank: 1,
  prezzo: 10,
  punteggioMedio: 6,
  sesso: 'M',
  dataNascita: DateTime(2000),
  avatarUrl: '',
);

final _titolare = PlayerModel(
  id: 'p0',
  nome: 'Titolare Storico',
  categoria: 2,
  rank: 2,
  prezzo: 10,
  punteggioMedio: 6,
  sesso: 'M',
  dataNascita: DateTime(2000),
  avatarUrl: '',
);

final _longNamePlayer = PlayerModel(
  id: 'p1',
  nome: 'Alessandro Giocatore Dal Nome Lungo',
  categoria: 2,
  rank: 1,
  prezzo: 10,
  punteggioMedio: 6,
  sesso: 'M',
  dataNascita: DateTime(2000),
  avatarUrl: '',
);

ScoreDetail _slotWithBreakdown() => ScoreDetail(
  playerId: 'p1',
  votoFinale: 7.5,
  breakdown: VotoBreakdown(
    base: 6,
    eventi: const [
      VotoEvento(
        codice: 'vittoria_inattesa',
        label: 'Vittoria inattesa',
        valore: 1.5,
      ),
    ],
    preArrotondamento: 7.5,
    delta: 1.5,
  ),
);

ScoreDetail _slotWithAllStates() => ScoreDetail(
  playerId: 'p1',
  titolareId: 'p0',
  votoFinale: 7.5,
  sostituito: true,
  votoPolitico: true,
  overrideVoto: true,
  breakdown: VotoBreakdown(
    base: 6,
    eventi: const [],
    preArrotondamento: 7.5,
    delta: 1.5,
  ),
);

Widget _compactApp(ScoreDetail slot) => MaterialApp(
  home: Scaffold(
    body: PagellaCompactCard(slot: slot, player: _player),
  ),
);

Widget _compactScaledApp(
  ScoreDetail slot, {
  required PlayerModel player,
  required TextScaler textScaler,
}) => MaterialApp(
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: textScaler),
    child: child!,
  ),
  home: Scaffold(
    body: SizedBox(
      height: 152,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [PagellaCompactCard(slot: slot, player: player)],
      ),
    ),
  ),
);

Widget _slotApp(ScoreDetail slot) => MaterialApp(
  home: Scaffold(
    body: PagellaSlotCard(
      slot: slot,
      players: {'p0': _titolare, 'p1': _player},
    ),
  ),
);

Widget _slotScaledApp(
  ScoreDetail slot, {
  required PlayerModel player,
  required TextScaler textScaler,
}) => MaterialApp(
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: textScaler),
    child: child!,
  ),
  home: Scaffold(
    body: ListView(
      children: [
        PagellaSlotCard(slot: slot, players: {player.id: player}),
      ],
    ),
  ),
);

Future<void> _tapNearLeadingEdge(WidgetTester tester, Finder card) async {
  final rect = tester.getRect(card);
  await tester.tapAt(Offset(rect.left + 4, rect.center.dy));
}

Future<void> _expectKeyboardOpensSheet(WidgetTester tester, Widget app) async {
  await tester.pumpWidget(app);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);

  expect(tester.binding.focusManager.primaryFocus, isNotNull);

  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await _finishSheetAnimation(tester);

  expect(find.text('Dettaglio voto'), findsOneWidget);
}

Future<void> _finishSheetAnimation(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}
