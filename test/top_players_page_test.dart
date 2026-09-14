import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/features/top_players/models/top_player_row.dart';
import 'package:fyp/features/top_players/services/top_players_repository.dart';
import 'package:fyp/features/top_players/top_players_page.dart';

FantagiornataModel _giornata(String id, int numero) => FantagiornataModel(
  id: id,
  numero: numero,
  stato: StatoGiornata.calcolata,
  dataInizio: DateTime(2026, 7, numero),
);

TopPlayerRow _row(
  String id,
  String nome, {
  double voto = 8,
  double media = 7.5,
  int presenze = 4,
  int acquisti = 3,
  int schierati = 2,
}) => TopPlayerRow(
  id: id,
  nome: nome,
  sesso: 'M',
  categoria: 2,
  fascia: '2.1',
  prezzo: 10,
  avatarUrl: '',
  votoGiornata: voto,
  media: media,
  presenzeAVoto: presenze,
  acquisti: acquisti,
  schierati: schierati,
);

TopPage _page(List<TopPlayerRow> rows, {bool hasMore = false}) =>
    TopPage(rows: rows, hasMore: hasMore);

typedef _FetchCall = ({
  int index,
  TopChip chip,
  String gid,
  TopFilters filters,
  DocumentSnapshot? startAfter,
});

class _FakeTopPlayersRepository implements TopPlayersRepository {
  _FakeTopPlayersRepository({
    List<FantagiornataModel>? giornate,
    List<TopPage>? pages,
    this.onGiornate,
    this.onFetch,
  }) : giornate = giornate ?? [_giornata('g1', 1), _giornata('g2', 2)],
       pages = pages ?? const [];

  final List<FantagiornataModel> giornate;
  final List<TopPage> pages;
  final Future<List<FantagiornataModel>> Function()? onGiornate;
  final Future<TopPage> Function(_FetchCall call)? onFetch;
  final calls = <_FetchCall>[];

  @override
  Future<List<FantagiornataModel>> giornateCalcolate() =>
      onGiornate?.call() ?? Future.value(giornate);

  @override
  Future<TopPage> fetchPage({
    required TopChip chip,
    required String gid,
    required TopFilters filters,
    DocumentSnapshot? startAfter,
  }) {
    final call = (
      index: calls.length,
      chip: chip,
      gid: gid,
      filters: filters,
      startAfter: startAfter,
    );
    calls.add(call);
    if (onFetch != null) return onFetch!(call);
    final index = call.index < pages.length ? call.index : pages.length - 1;
    return Future.value(pages[index]);
  }
}

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  int maxPumps = 20,
}) async {
  for (var i = 0; i < maxPumps && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 1));
  }
  expect(finder, findsWidgets);
}

Future<void> _showPage(
  WidgetTester tester,
  _FakeTopPlayersRepository repository,
  String expectedText, {
  Key? key,
  TextScaler? textScaler,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      builder: textScaler == null
          ? null
          : (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: textScaler),
              child: child!,
            ),
      home: TopPlayersPage(key: key, repository: repository),
    ),
  );
  await _pumpUntilFound(tester, find.text(expectedText));
}

Future<void> _tapChip(WidgetTester tester, String label) async {
  final chipList = find
      .byWidgetPredicate(
        (widget) =>
            widget is ListView && widget.scrollDirection == Axis.horizontal,
        description: 'horizontal ListViews',
      )
      .at(1);
  await tester.drag(chipList, const Offset(1000, 0));
  await tester.pump();
  final chip = find.widgetWithText(ChoiceChip, label);
  final viewportWidth =
      tester.view.physicalSize.width / tester.view.devicePixelRatio;
  for (var i = 0; i < 6; i++) {
    final isVisible =
        chip.evaluate().isNotEmpty &&
        tester.getCenter(chip).dx > 0 &&
        tester.getCenter(chip).dx < viewportWidth;
    if (isVisible) break;
    await tester.drag(chipList, const Offset(-200, 0));
    await tester.pump();
  }
  expect(chip, findsOneWidget);
  await tester.tap(chip);
  await tester.pump();
}

/// Superficie di test abbastanza alta da contenere il foglietto dei filtri.
///
/// `_FiltriSheet` è alto fino all'85% dello schermo e in questa pagina la sua
/// colonna misura ~1140px: con i 600px della superficie di default il pulsante
/// "Mostra risultati" finiva fuori dall'albero di render, il tap non chiudeva
/// il foglietto e i tap successivi venivano intercettati da lui. Non è un
/// difetto di prodotto (sul device lo `SingleChildScrollView` scorre), ma il
/// test deve poter chiudere il foglietto per davvero.
void _superficieAltaPerIlFoglietto(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Verifica che un rettangolo cada dentro la viewport corrente.
Matcher _dentroLaViewport(WidgetTester tester) {
  final viewport =
      Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
  return predicate<Rect>(
    (r) =>
        r.left >= viewport.left &&
        r.top >= viewport.top &&
        r.right <= viewport.right &&
        r.bottom <= viewport.bottom,
    'dentro la viewport $viewport',
  );
}

Finder _verticalRankingList() => find.byWidgetPredicate(
  (widget) => widget is ListView && widget.scrollDirection == Axis.vertical,
  description: 'vertical ranking ListView',
);

double _contrastRatio(Color foreground, Color background) {
  final lighter = foreground.computeLuminance() > background.computeLuminance()
      ? foreground.computeLuminance()
      : background.computeLuminance();
  final darker = foreground.computeLuminance() > background.computeLuminance()
      ? background.computeLuminance()
      : foreground.computeLuminance();
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  // I tap a vuoto sono fatali per l'intera suite: vedi
  // `test/flutter_test_config.dart`. La regola nasce proprio da questo file,
  // dove "un filtro applicato si toglie dalla chip" era verde pur non toccando
  // mai la chip (il foglietto non si chiudeva e intercettava il tap).
  final rows = [
    _row('a', 'Alice', voto: 9),
    _row('b', 'Bianca', voto: 8.5),
    _row('c', 'Carla', voto: 8),
    _row('d', 'Diana', voto: 7.5),
  ];

  testWidgets(
    'con almeno tre risultati mostra il podio 2-1-3 accessibile e la lista parte da 4',
    (tester) async {
      final semantics = tester.ensureSemantics();
      var semanticsDisposed = false;
      void disposeSemantics() {
        if (semanticsDisposed) return;
        semanticsDisposed = true;
        semantics.dispose();
      }

      addTearDown(disposeSemantics);
      final repository = _FakeTopPlayersRepository(pages: [_page(rows)]);

      await _showPage(tester, repository, 'Alice');

      for (var posizione = 1; posizione <= 3; posizione++) {
        expect(
          find.byKey(ValueKey('top-player-podium-$posizione')),
          findsOneWidget,
        );
        expect(rows[posizione - 1].nome, isNotEmpty);
        expect(
          find.text(rows[posizione - 1].nome),
          findsOneWidget,
          reason: 'il giocatore sul podio non va duplicato nella lista',
        );
      }
      expect(
        tester
            .getSemantics(find.byKey(const ValueKey('top-player-podium-1')))
            .label,
        contains('Posizione 1, Alice, voto della giornata 9'),
      );
      expect(
        (tester
                    .getSemantics(
                      find.byKey(const ValueKey('top-player-podium-1')),
                    )
                    .sortKey
                as OrdinalSortKey)
            .order,
        1,
      );

      final xSecondo = tester
          .getCenter(find.byKey(const ValueKey('top-player-podium-2')))
          .dx;
      final xPrimo = tester
          .getCenter(find.byKey(const ValueKey('top-player-podium-1')))
          .dx;
      final xTerzo = tester
          .getCenter(find.byKey(const ValueKey('top-player-podium-3')))
          .dx;
      expect(xSecondo, lessThan(xPrimo));
      expect(xPrimo, lessThan(xTerzo));

      final dianaCard = find.ancestor(
        of: find.text('Diana'),
        matching: find.byKey(const ValueKey('top-player-list-d')),
      );
      expect(dianaCard, findsOneWidget);
      expect(
        find.descendant(of: dianaCard, matching: find.text('4')),
        findsOneWidget,
        reason: 'la numerazione della lista mantiene l’offset del podio',
      );
      disposeSemantics();
    },
  );

  testWidgets(
    'rank e valore dei tre podi hanno contrasto almeno 4.5 su bianco',
    (tester) async {
      final repository = _FakeTopPlayersRepository(pages: [_page(rows)]);
      await _showPage(tester, repository, 'Alice');

      final failures = <String>[];
      // Virgola: il podio scriveva `8.5` mentre le righe sotto scrivevano
      // `8,5`, lo stesso voto in due lingue nella stessa schermata.
      final values = ['9', '8,5', '8'];
      for (var posizione = 1; posizione <= 3; posizione++) {
        final podium = find.byKey(ValueKey('top-player-podium-$posizione'));
        for (final text in ['$posizione°', values[posizione - 1]]) {
          final textFinder = find.descendant(
            of: podium,
            matching: find.text(text),
          );
          final foreground = tester.widget<Text>(textFinder).style!.color!;
          final ratio = _contrastRatio(foreground, Colors.white);
          if (ratio < 4.5) {
            failures.add('podio $posizione, testo "$text": $ratio');
          }
        }
      }

      expect(
        failures,
        isEmpty,
        reason: 'foreground insufficienti su bianco: ${failures.join(', ')}',
      );
    },
  );

  testWidgets('il podio si adatta a uno o due risultati senza duplicarli', (
    tester,
  ) async {
    for (final count in [1, 2]) {
      final visibleRows = rows.take(count).toList();
      final repository = _FakeTopPlayersRepository(pages: [_page(visibleRows)]);

      await _showPage(
        tester,
        repository,
        visibleRows.first.nome,
        key: ValueKey('page-$count'),
      );

      expect(find.byKey(const ValueKey('top-player-podium-1')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('top-player-podium-2')),
        count == 2 ? findsOneWidget : findsNothing,
      );
      expect(find.byKey(const ValueKey('top-player-podium-3')), findsNothing);
      for (final row in visibleRows) {
        expect(find.text(row.nome), findsOneWidget);
        expect(find.byKey(ValueKey('top-player-list-${row.id}')), findsNothing);
      }
    }
  });

  testWidgets(
    'la ricerca attiva nasconde il podio e lascia tutti i risultati in lista',
    (tester) async {
      final searchedRows = [rows[3], rows[0]];
      final repository = _FakeTopPlayersRepository(
        onFetch: (call) async =>
            call.filters.hasSearch ? _page(searchedRows) : _page(rows),
      );
      await _showPage(tester, repository, 'Alice');

      await tester.enterText(find.byType(TextField), 'al');
      await tester.pump(const Duration(milliseconds: 400));
      await _pumpUntilFound(
        tester,
        find.byKey(const ValueKey('top-player-list-a')),
      );

      expect(find.byKey(const ValueKey('top-player-podium-1')), findsNothing);
      expect(find.byKey(const ValueKey('top-player-podium-2')), findsNothing);
      for (final row in searchedRows) {
        expect(
          find.byKey(ValueKey('top-player-list-${row.id}')),
          findsOneWidget,
        );
        expect(find.text(row.nome), findsOneWidget);
      }
      expect(repository.calls.last.filters.search, 'al');
      expect(
        find.text('Criterio ricerca: ordine alfabetico per nome.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('solo la media segnala meno di tre presenze anche nel podio', (
    tester,
  ) async {
    final sampleRows = [
      _row('low-podium', 'Poche Podio', presenze: 2),
      _row('enough-podium', 'Molte Podio', presenze: 3),
      _row('other-podium', 'Altra Podio', presenze: 5),
      _row('low-list', 'Poche Lista', presenze: 1),
      _row('enough-list', 'Molte Lista', presenze: 4),
    ];
    final repository = _FakeTopPlayersRepository(
      onFetch: (_) async => _page(sampleRows),
    );
    await _showPage(tester, repository, 'Poche Podio');

    expect(
      find.text('Poche presenze'),
      findsNothing,
      reason: 'il badge è esclusivo della chip media',
    );

    await _tapChip(tester, 'Migliore media totale');
    await _pumpUntilFound(tester, find.text('Poche Podio'));

    expect(find.text('Poche presenze'), findsNWidgets(2));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('top-player-podium-1')),
        matching: find.text('Poche presenze'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('top-player-podium-2')),
        matching: find.text('Poche presenze'),
      ),
      findsNothing,
    );
  });

  testWidgets(
    'la semantica del podio media aggrega presenze e warning senza duplicati',
    (tester) async {
      final semantics = tester.ensureSemantics();
      var semanticsDisposed = false;
      void disposeSemantics() {
        if (semanticsDisposed) return;
        semanticsDisposed = true;
        semantics.dispose();
      }

      addTearDown(disposeSemantics);
      try {
        final sampleRows = [
          _row('low-podium', 'Poche Podio', presenze: 2),
          _row('enough-podium', 'Molte Podio', presenze: 3),
          _row('other-podium', 'Altra Podio', presenze: 5),
        ];
        final repository = _FakeTopPlayersRepository(
          onFetch: (_) async => _page(sampleRows),
        );
        await _showPage(tester, repository, 'Poche Podio');

        await _tapChip(tester, 'Migliore media totale');
        await _pumpUntilFound(tester, find.text('Poche Podio'));

        final lowLabel = tester
            .getSemantics(find.byKey(const ValueKey('top-player-podium-1')))
            .label;
        expect(lowLabel, contains('2 presenze a voto'));
        expect(lowLabel, contains('Poche presenze'));
        expect(
          find.bySemanticsLabel(RegExp('Poche presenze')),
          findsOneWidget,
          reason: 'warning aggregato nel solo nodo semantico del podio',
        );

        final enoughLabel = tester
            .getSemantics(find.byKey(const ValueKey('top-player-podium-2')))
            .label;
        expect(enoughLabel, contains('3 presenze a voto'));
        expect(enoughLabel, isNot(contains('Poche presenze')));
      } finally {
        disposeSemantics();
      }
    },
  );

  testWidgets('mostra il criterio server esatto e lo aggiorna per tutte le chip', (
    tester,
  ) async {
    final repository = _FakeTopPlayersRepository(
      onFetch: (_) async => _page(rows),
    );
    await _showPage(tester, repository, 'Alice');

    const criteri = <String, String>{
      'Migliori della giornata':
          'Criterio: voto della giornata; a parità di voto, presenze, ordine di fascia e nome.',
      'Più acquistati':
          'Criterio: numero di rose congelato alla chiusura mercato; a parità di rose, presenze, ordine di fascia e nome.',
      'Più schierati':
          'Criterio: numero di schieramenti da titolare; a parità di schieramenti, presenze, ordine di fascia e nome.',
      'Migliore media totale':
          'Criterio: media totale, S.V. esclusi; a parità di media, presenze, ordine di fascia e nome.',
    };

    expect(find.text(criteri.values.first), findsOneWidget);
    for (final entry in criteri.entries.skip(1)) {
      await _tapChip(tester, entry.key);
      await _pumpUntilFound(tester, find.text(entry.value));
      expect(find.text(entry.value), findsOneWidget);
      expect(repository.calls.last.chip.name, isNotEmpty);
    }
  });

  testWidgets('cambio chip, giornata e filtro non conserva un podio stale', (
    tester,
  ) async {
    final chipCompleter = Completer<TopPage>();
    final dayCompleter = Completer<TopPage>();
    final filterCompleter = Completer<TopPage>();
    final repository = _FakeTopPlayersRepository(
      onFetch: (call) {
        switch (call.index) {
          case 0:
            return Future.value(_page(rows));
          case 1:
            return chipCompleter.future;
          case 2:
            return dayCompleter.future;
          case 3:
            return filterCompleter.future;
          default:
            return Future.value(_page(const []));
        }
      },
    );
    await _showPage(tester, repository, 'Alice');

    await _tapChip(tester, 'Più acquistati');
    expect(find.text('Alice'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    chipCompleter.complete(_page([_row('e', 'Elena')]));
    await _pumpUntilFound(tester, find.text('Elena'));

    await tester.tap(find.textContaining('G1'));
    await tester.pump();
    expect(find.text('Elena'), findsNothing);
    dayCompleter.complete(_page([_row('f', 'Franca')]));
    await _pumpUntilFound(tester, find.text('Franca'));

    // Il filtro sesso è ora nel foglietto: si apre, si tocca F, si chiude.
    await tester.tap(find.byKey(const Key('top-filters-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('top-filter-sesso-F')));
    await tester.pump();
    expect(find.text('Franca'), findsNothing);
    filterCompleter.complete(_page([_row('g', 'Giulia')]));
    await _pumpUntilFound(tester, find.text('Giulia'));

    expect(find.text('Alice'), findsNothing);
    expect(find.text('Elena'), findsNothing);
    expect(find.text('Franca'), findsNothing);
    expect(repository.calls.last.filters.sesso, 'F');
  });

  testWidgets('mantiene gli stati loading, empty ed error con retry', (
    tester,
  ) async {
    final giornateCompleter = Completer<List<FantagiornataModel>>();
    final loadingRepository = _FakeTopPlayersRepository(
      onGiornate: () => giornateCompleter.future,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: TopPlayersPage(
          key: const ValueKey('loading'),
          repository: loadingRepository,
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    giornateCompleter.complete(const []);
    await _pumpUntilFound(tester, find.textContaining('Nessuna giornata'));

    final emptyRepository = _FakeTopPlayersRepository(pages: [_page(const [])]);
    await _showPage(
      tester,
      emptyRepository,
      'Nessun giocatore per i filtri correnti.',
      key: const ValueKey('empty'),
    );

    final errorRepository = _FakeTopPlayersRepository(
      onFetch: (_) async => throw Exception('rete assente'),
    );
    await _showPage(
      tester,
      errorRepository,
      'Riprova',
      key: const ValueKey('error'),
    );
    expect(find.textContaining('rete assente'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Riprova'), findsOneWidget);
  });

  testWidgets('a 320 px non va in overflow e le chip restano orizzontali', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _FakeTopPlayersRepository(
      onFetch: (_) async => _page(rows),
    );

    await _showPage(tester, repository, 'Alice');

    final horizontalLists = find.byWidgetPredicate(
      (widget) =>
          widget is ListView && widget.scrollDirection == Axis.horizontal,
      description: 'horizontal chip ListViews',
    );
    // Restano il selettore giornata e le chip del criterio: i filtri
    // secondari sono passati nel foglietto (pulsante "Filtri"), quindi non
    // sono più una terza striscia orizzontale sempre a schermo.
    expect(horizontalLists, findsNWidgets(2));
    for (
      var i = 0;
      i < 5 && find.text('Migliore media totale').evaluate().isEmpty;
      i++
    ) {
      await tester.drag(horizontalLists.at(1), const Offset(-250, 0));
      await tester.pump();
    }
    expect(find.text('Migliore media totale'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a 320 px e TextScaler 2 i valori del podio non sono clippati', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final scaledRows = [
      _row('scaled-a', 'Alessandra Nome Molto Lungo', acquisti: 20),
      _row('scaled-b', 'Beatrice Nome Molto Lungo', acquisti: 21),
      _row('scaled-c', 'Caterina Nome Molto Lungo', acquisti: 22),
    ];
    final repository = _FakeTopPlayersRepository(
      onFetch: (_) async => _page(scaledRows),
    );

    await _showPage(
      tester,
      repository,
      'Alessandra Nome Molto Lungo',
      textScaler: const TextScaler.linear(2),
    );
    await _tapChip(tester, 'Più acquistati');
    await _pumpUntilFound(
      tester,
      find.byKey(const ValueKey('top-player-podium-1')),
    );

    for (var posizione = 1; posizione <= 3; posizione++) {
      final podium = find.byKey(ValueKey('top-player-podium-$posizione'));
      final numberFinder = find.descendant(
        of: podium,
        matching: find.text('${19 + posizione}'),
      );
      final unitFinder = find.descendant(
        of: podium,
        matching: find.text('rose'),
      );
      expect(numberFinder, findsOneWidget);
      expect(unitFinder, findsOneWidget);
      for (final textFinder in [numberFinder, unitFinder]) {
        final paragraph = tester.renderObject<RenderParagraph>(textFinder);
        expect(
          paragraph.didExceedMaxLines,
          isFalse,
          reason:
              'podio $posizione, testo '
              '${tester.widget<Text>(textFinder).data}: deve restare '
              'leggibile con scaling 2',
        );
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('la paginazione mantiene offset globale e sentinel load-more', (
    tester,
  ) async {
    final nextRows = [_row('e', 'Elena', voto: 7)];
    final repository = _FakeTopPlayersRepository(
      pages: [_page(rows, hasMore: true), _page(nextRows)],
    );
    await _showPage(tester, repository, 'Alice');

    expect(
      find.byType(CircularProgressIndicator),
      findsOneWidget,
      reason: 'sentinel load-more presente quando hasMore=true',
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('top-player-list-d')),
        matching: find.text('4'),
      ),
      findsOneWidget,
    );

    await tester.drag(_verticalRankingList(), const Offset(0, -500));
    await tester.pump();
    await _pumpUntilFound(
      tester,
      find.byKey(const ValueKey('top-player-list-e')),
    );

    expect(repository.calls, hasLength(2));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('top-player-list-e')),
        matching: find.text('5'),
      ),
      findsOneWidget,
    );
    expect(
      find.byType(CircularProgressIndicator),
      findsNothing,
      reason: 'sentinel sparisce quando hasMore=false',
    );
  });

  testWidgets('il foglietto filtri conta gli attivi e li azzera', (
    tester,
  ) async {
    // Il foglietto è alto ~1140px: sui 600px di default "Mostra risultati"
    // cadeva fuori dall'albero di render e il tap non arrivava a nessuno.
    _superficieAltaPerIlFoglietto(tester);
    final repository = _FakeTopPlayersRepository(
      onFetch: (_) async => _page(rows),
    );
    await _showPage(tester, repository, 'Alice');

    // Nessun filtro: il pulsante non mostra conteggio.
    expect(find.text('Filtri'), findsOneWidget);
    expect(find.textContaining('Filtri · '), findsNothing);

    // Apre il foglietto e sceglie M, poi 2ª categoria.
    await tester.tap(find.byKey(const Key('top-filters-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('top-filter-sesso-M')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('top-filter-cat-2')));
    await tester.pump();
    // Chiude il foglietto.
    await tester.tap(find.text('Mostra risultati'));
    await tester.pumpAndSettle();

    // Il conteggio è esplicito e i filtri applicati sono nel bloc.
    expect(find.text('Filtri · 2'), findsOneWidget);
    expect(repository.calls.last.filters.sesso, 'M');
    expect(repository.calls.last.filters.categoria, 2);

    // Azzera dal foglietto: torna al default e il conteggio sparisce.
    await tester.tap(find.byKey(const Key('top-filters-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('top-filters-reset')));
    await tester.pump();
    await tester.tap(find.text('Mostra risultati'));
    await tester.pumpAndSettle();

    expect(find.text('Filtri'), findsOneWidget);
    expect(find.textContaining('Filtri · '), findsNothing);
    expect(repository.calls.last.filters.sesso, isNull);
    expect(repository.calls.last.filters.categoria, isNull);
  });

  testWidgets('un filtro applicato si toglie dalla chip senza riaprire', (
    tester,
  ) async {
    _superficieAltaPerIlFoglietto(tester);
    final repository = _FakeTopPlayersRepository(
      onFetch: (_) async => _page(rows),
    );
    await _showPage(tester, repository, 'Alice');

    await tester.tap(find.byKey(const Key('top-filters-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('top-filter-sesso-F')));
    await tester.pump();
    await tester.tap(find.text('Mostra risultati'));
    await tester.pumpAndSettle();

    // Il foglietto deve essere davvero chiuso: le sue chip non sono più
    // nell'albero. Senza questo controllo il tap successivo finiva su di lui.
    expect(
      find.byKey(const Key('top-filter-sesso-F')),
      findsNothing,
      reason: 'il foglietto è chiuso prima di toccare la chip riassuntiva',
    );

    // La chip riassuntiva "F" è nella barra; toccarla rimuove il filtro
    // senza dover riaprire il foglietto.
    expect(find.text('Filtri · 1'), findsOneWidget);
    final chip = find.byKey(const Key('top-active-filter-F'));
    expect(chip, findsOneWidget);
    expect(
      tester.getRect(chip),
      _dentroLaViewport(tester),
      reason: 'la chip deve essere visibile, non solo presente',
    );
    final chiamatePrima = repository.calls.length;

    await tester.tap(chip);
    await tester.pumpAndSettle();

    // Il conteggio sparisce e la chip riassuntiva non c'è più.
    expect(find.text('Filtri · 1'), findsNothing);
    expect(find.byKey(const Key('top-active-filter-F')), findsNothing);
    expect(repository.calls.last.filters.sesso, isNull);
    expect(
      repository.calls.length,
      chiamatePrima + 1,
      reason: 'una sola rilettura, non una raffica',
    );
    // Il foglietto NON si è riaperto: è il punto del requisito.
    expect(find.byKey(const Key('top-filter-sesso-F')), findsNothing);
    expect(find.text('Mostra risultati'), findsNothing);
  });

  testWidgets('il pulsante «Filtri» si tocca su almeno 48 dp (#33)', (
    tester,
  ) async {
    final repository = _FakeTopPlayersRepository(
      onFetch: (_) async => _page(rows),
    );
    await _showPage(tester, repository, 'Alice');

    final filtri = find.byKey(const Key('top-filters-button'));
    expect(filtri, findsOneWidget);
    expect(tester.getSize(filtri).height, greaterThanOrEqualTo(48));
  });
}
