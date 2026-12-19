import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/giornata_score_model.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/models/ultimo_voto_atleta.dart';
import 'package:fyp/core/services/scores_repository.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/features/scores/pagelle_logic.dart';
import 'package:fyp/core/models/schieramento_window.dart';
import 'package:fyp/features/team/models/lineup_draft.dart';
import 'package:fyp/features/team/widgets/lineup_summary_view.dart';
import 'package:fyp/core/widgets/player_detail_sheet.dart';

final _player = PlayerModel(
  id: 'public-player',
  nome: 'Alessandra Maria Della Valle-D’Angelo Lunghissima',
  categoria: 2,
  rank: 3,
  prezzo: 21,
  punteggioMedio: 99,
  sesso: 'F',
  dataNascita: DateTime(2000, 8, 20),
  isActive: false,
  avatarUrl: '',
  fascia: '2.3',
  ordineFascia: 4,
  media: null,
  presenzeAVoto: 7,
);

/// Lo stesso giocatore, con una media: `PlayerModel` non ha `copyWith`.
PlayerModel _playerConMedia(double media) => PlayerModel(
  id: _player.id,
  nome: _player.nome,
  categoria: _player.categoria,
  rank: _player.rank,
  prezzo: _player.prezzo,
  punteggioMedio: _player.punteggioMedio,
  sesso: _player.sesso,
  dataNascita: _player.dataNascita,
  isActive: _player.isActive,
  avatarUrl: _player.avatarUrl,
  fascia: _player.fascia,
  ordineFascia: _player.ordineFascia,
  media: media,
  presenzeAVoto: _player.presenzeAVoto,
);

void main() {
  test('playerAge handles the birthday boundary', () {
    expect(playerAge(DateTime(2000, 8, 20), DateTime(2026, 8, 19)), 25);
    expect(playerAge(DateTime(2000, 8, 20), DateTime(2026, 8, 20)), 26);
  });

  test('birth labels reject same-year and future fallback dates', () {
    final now = DateTime(2026, 7, 18);

    expect(playerBirthDateLabel(DateTime(2026, 1, 1), now), 'Non disponibile');
    expect(playerAgeLabel(DateTime(2026, 1, 1), now), 'Non disponibile');
    expect(playerBirthDateLabel(DateTime(2027, 1, 1), now), 'Non disponibile');
    expect(playerAgeLabel(DateTime(2027, 1, 1), now), 'Non disponibile');
    expect(playerBirthDateLabel(DateTime(2000, 8, 20), now), '20/08/2000');
    expect(playerAgeLabel(DateTime(2000, 8, 20), now), '25 anni');
  });

  testWidgets('griglia di sei dati, fascia spiegata, niente campi interni', (
    tester,
  ) async {
    await tester.pumpWidget(_launcher());

    await tester.tap(find.text('Apri'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('player-detail-sheet')), findsOneWidget);
    expect(find.text(_player.nome), findsOneWidget);
    final griglia = find.byKey(const Key('player-detail-griglia'));
    for (final (etichetta, valore) in const [
      ('Media', 'S.V.'),
      ('Presenze', '7'),
      ('Prezzo', '21 FP'),
      ('Categoria', '2ª'),
      ('Rank FITeT', '3'),
      ('Genere', 'F'),
    ]) {
      expect(
        find.descendant(of: griglia, matching: find.text(etichetta)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: griglia, matching: find.text(valore)),
        findsOneWidget,
      );
    }

    // Accanto alla pastiglia, cosa vuol dire la fascia.
    expect(find.byKey(const Key('player-detail-fascia')), findsOneWidget);
    expect(
      find.text('terza fascia della 2ª · posizioni FITeT 36–50 (donne)'),
      findsOneWidget,
    );

    // Via le righe vuote e i dati anagrafici: la griglia è di sei dati.
    expect(find.text('Non disponibile'), findsNothing);
    expect(find.text('Data di nascita'), findsNothing);
    expect(find.text('Età'), findsNothing);
    expect(
      find.textContaining('public-player', findRichText: true),
      findsNothing,
    );
    expect(find.textContaining('isActive', findRichText: true), findsNothing);
    expect(find.textContaining('W/D/L', findRichText: true), findsNothing);
    expect(
      find.textContaining('Punteggio medio', findRichText: true),
      findsNothing,
    );
  });

  testWidgets('una maniglia sola: quella del tema', (tester) async {
    await tester.pumpWidget(_launcher());
    await tester.tap(find.text('Apri'));
    await tester.pumpAndSettle();

    // La maniglia del foglio arriva da `BottomSheetThemeData.showDragHandle`:
    // la scheda non ne disegna più una sua.
    expect(
      find.descendant(
        of: find.byKey(const Key('player-detail-sheet')),
        matching: find.byWidgetPredicate(
          (w) =>
              w is Container &&
              w.constraints?.maxWidth == 44 &&
              w.constraints?.maxHeight == 4,
        ),
      ),
      findsNothing,
    );
  });

  testWidgets('la media è scritta con la virgola, come ogni voto', (
    tester,
  ) async {
    await tester.pumpWidget(_launcher(player: _playerConMedia(7.4)));
    await tester.tap(find.text('Apri'));
    await tester.pumpAndSettle();

    expect(find.text('7,4'), findsOneWidget);
    expect(find.text('7.4'), findsNothing);
  });

  group('ultima giornata', () {
    final giornata = FantagiornataModel(
      id: 'g1',
      numero: 1,
      stato: StatoGiornata.calcolata,
      dataInizio: DateTime(2026, 10, 10, 15),
    );
    final slot = ScoreDetail(
      playerId: _player.id,
      votoFinale: 10,
      breakdown: VotoBreakdown(
        base: 6,
        eventi: const [
          VotoEvento(codice: 'V', label: 'Vittoria', valore: 2),
          VotoEvento(codice: 'V', label: 'Vittoria', valore: 2),
          VotoEvento(codice: 'J', label: 'Jolly', valore: 1),
          VotoEvento(
            codice: 'COEF',
            label: 'B1M',
            valore: 0,
            moltiplicatore: 0.95,
          ),
        ],
        preArrotondamento: 9.8,
        delta: 0.2,
      ),
    );

    testWidgets('voto, sintesi e varco al dettaglio dalla propria pagella', (
      tester,
    ) async {
      await tester.pumpWidget(
        _launcher(
          carica: (_) async =>
              UltimoVotoAtleta(giornata: giornata, voto: 10, dettaglio: slot),
        ),
      );
      await tester.tap(find.text('Apri'));
      await tester.pumpAndSettle();

      expect(find.text('Ultima giornata'), findsOneWidget);
      expect(find.text('Giornata 1 · sab 10 ott'), findsOneWidget);
      expect(find.text('2 × Vittoria'), findsOneWidget);
      expect(find.text('Jolly'), findsOneWidget);
      expect(find.text('Coefficiente · B1 maschile ×0,95'), findsOneWidget);
      expect(find.text('10,0'), findsOneWidget);

      final varco = find.byKey(const Key('player-detail-dettaglio-voto'));
      await tester.ensureVisible(varco);
      await tester.pumpAndSettle();
      await tester.tap(varco);
      await tester.pumpAndSettle();
      expect(find.text('Dettaglio voto'), findsOneWidget);
    });

    testWidgets('atleta altrui: il voto pubblico, senza sintesi né varco', (
      tester,
    ) async {
      await tester.pumpWidget(
        _launcher(
          carica: (_) async => UltimoVotoAtleta(giornata: giornata, voto: 6.5),
        ),
      );
      await tester.tap(find.text('Apri'));
      await tester.pumpAndSettle();

      expect(find.text('6,5'), findsOneWidget);
      expect(
        find.byKey(const Key('player-detail-dettaglio-voto')),
        findsNothing,
      );
    });

    testWidgets('senza giornate calcolate o con errore la sezione non c\'è', (
      tester,
    ) async {
      for (final carica in <CaricaUltimoVoto>[
        (_) async => null,
        (_) async => throw StateError('offline'),
      ]) {
        await tester.pumpWidget(_launcher(carica: carica));
        await tester.tap(find.text('Apri'));
        await tester.pumpAndSettle();
        expect(find.text('Ultima giornata'), findsNothing);
        expect(find.text('Media'), findsOneWidget);
        await tester.tap(find.byTooltip('Chiudi dettaglio giocatore'));
        await tester.pumpAndSettle();
      }
    });

    test('la sintesi conta le etichette ripetute e porta i coefficienti', () {
      expect(sintesiVoto(slot.breakdown!), '2 × Vittoria · Jolly · B1M ×0,95');
      expect(
        sintesiVoto(
          VotoBreakdown(
            base: 6,
            eventi: const [],
            preArrotondamento: 6,
            delta: 0,
          ),
        ),
        '',
      );
    });
  });

  for (final (larghezza, scala) in const [
    (390.0, 1.0),
    (390.0, 2.0),
    (320.0, 2.0),
  ]) {
    testWidgets('a $larghezza px e testo ${scala}x niente tagli né sbordi', (
      tester,
    ) async {
      tester.view.physicalSize = Size(larghezza, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _launcher(
          textScaler: TextScaler.linear(scala),
          carica: (_) async => UltimoVotoAtleta(
            giornata: FantagiornataModel(
              id: 'g1',
              numero: 1,
              stato: StatoGiornata.calcolata,
              dataInizio: DateTime(2026, 10, 10),
            ),
            voto: 8.5,
          ),
        ),
      );
      await tester.tap(find.text('Apri'));
      await tester.pumpAndSettle();

      final name = tester.widget<Text>(find.text(_player.nome));
      expect(name.overflow, isNot(TextOverflow.ellipsis));
      final griglia = tester.getRect(
        find.byKey(const Key('player-detail-griglia')),
      );
      expect(griglia.right, lessThanOrEqualTo(larghezza));
      expect(
        find.descendant(
          of: find.byKey(const Key('player-detail-sheet')),
          matching: find.byType(Scrollable),
        ),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('storico del listino su schermo piccolo apre il voto pubblico', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 690);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final firestore = FakeFirebaseFirestore();
    for (var n = 1; n < 8; n++) {
      await firestore.doc('fantagiornate/g$n').set({
        'numero': n,
        'stato': n == 7 ? 'programmata' : 'calcolata',
        'dataInizio': Timestamp.fromDate(DateTime(n == 7 ? 2099 : 2020, 10, n)),
      });
    }
    await firestore.doc('fantagiornate/g6/results/${_player.id}').set({
      'presente': true,
      'votoFinale': 8.5,
    });
    await firestore.doc('fantagiornate/g5/results/${_player.id}').set({
      'presente': false,
      'votoFinale': null,
    });
    await tester.pumpWidget(
      _launcher(
        textScaler: const TextScaler.linear(2),
        repositoryStorico: ScoresRepository(firestore: firestore),
      ),
    );
    await tester.tap(find.text('Apri'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Storico delle giornate'),
      130,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.text('Storico delle giornate'), findsOneWidget);
    expect(find.text('Giornata 1'), findsNothing);
    expect(find.text('Voto non disponibile'), findsWidgets);
    expect(find.text('Da disputare'), findsOneWidget);
    final altre = find.text('Mostra altre giornate');
    await tester.ensureVisible(altre);
    await tester.pumpAndSettle();
    await tester.tap(altre);
    await tester.pumpAndSettle();
    expect(find.text('Giornata 1'), findsOneWidget);

    final giornata6 = find.text('Giornata 6');
    await tester.ensureVisible(giornata6);
    await tester.pumpAndSettle();
    await tester.tap(giornata6);
    await tester.pumpAndSettle();
    expect(find.text('Dettaglio voto'), findsOneWidget);
    expect(find.text('8,5'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('current formation forwards player taps', (tester) async {
    PlayerModel? tapped;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LineupSummaryView(
            draft: LineupDraft(
              roster: [_player],
              titolari: [_player],
              panchina: const [],
            ),
            finestra: const FinestraSchieramento(aperta: false),
            onPlayerTap: (player) => tapped = player,
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('lineup-player-public-player')));
    expect(tapped, same(_player));
  });
}

Widget _launcher({
  TextScaler textScaler = TextScaler.noScaling,
  PlayerModel? player,
  CaricaUltimoVoto? carica,
  ScoresRepository? repositoryStorico,
}) => MaterialApp(
  theme: buildAppTheme(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: textScaler),
    child: child!,
  ),
  home: Builder(
    builder: (context) => Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () => showPlayerDetailSheet(
            context,
            player ?? _player,
            caricaUltimoVoto: carica ?? (_) async => null,
            mostraStorico: repositoryStorico != null,
            repositoryStorico: repositoryStorico,
          ),
          child: const Text('Apri'),
        ),
      ),
    ),
  ),
);
