import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/widgets/player_row_card.dart';
import 'package:fyp/core/services/auth_service.dart';
import 'package:fyp/core/services/market_service.dart';
import 'package:fyp/features/market/bloc/market_bloc.dart';
import 'package:fyp/features/market/bloc/market_event.dart';
import 'package:fyp/features/market/bloc/market_state.dart';
import 'package:fyp/features/market/market_page.dart';
import 'package:fyp/features/market/widgets/roster_slot_placeholder.dart';
import 'package:fyp/features/market/models/market_draft.dart';

class _FakeUser implements User {
  @override
  String get uid => 'test-user';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuthService implements AuthService {
  final User user = _FakeUser();

  @override
  User? get currentUser => user;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeMarketService implements MarketService {
  _FakeMarketService({
    required this.completed,
    this.roster = const [],
    this.catalog = const [],
    this.latency = Duration.zero,
  });

  final bool completed;
  final List<PlayerModel> roster;
  final List<PlayerModel> catalog;
  final Duration latency;
  final savedDrafts = <({MarketDraft draft, bool complete})>[];

  @override
  Future<List<PlayerModel>> getUserRoster(String uid) async {
    await Future<void>.delayed(latency);
    return roster;
  }

  @override
  Future<List<PlayerModel>> getAllActivePlayers() async {
    await Future<void>.delayed(latency);
    return catalog;
  }

  @override
  Future<bool> isRosterCompleted(String uid) async {
    await Future<void>.delayed(latency);
    return completed;
  }

  @override
  Future<void> saveUserDraft(
    String uid,
    MarketDraft draft,
    bool isComplete,
  ) async {
    savedDrafts.add((draft: draft, complete: isComplete));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _originalPlayer = PlayerModel(
  id: 'original',
  nome: 'Giocatrice Originale',
  categoria: 1,
  rank: 1,
  prezzo: 10,
  punteggioMedio: 6,
  sesso: 'F',
  dataNascita: DateTime(2000),
  avatarUrl: '',
);

List<PlayerModel> _completeRoster() => [
  for (final limit in MarketDraft.categoryLimits.entries)
    for (var index = 0; index < limit.value; index++)
      PlayerModel(
        id: 'cat-${limit.key}-$index',
        nome: 'Giocatore ${limit.key}-$index',
        categoria: limit.key,
        rank: index + 1,
        prezzo: 10,
        punteggioMedio: 6,
        sesso: 'M',
        dataNascita: DateTime(2000),
        avatarUrl: '',
      ),
];

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  String reason = 'condizione non raggiunta',
  int maxPumps = 30,
}) async {
  for (var i = 0; i < maxPumps; i++) {
    if (condition()) return;
    await tester.pump(const Duration(milliseconds: 10));
  }
  expect(condition(), isTrue, reason: reason);
}

/// Stato del mercato per i test: di default nessuna riapertura configurata,
/// così i test che non la impostano verificano il fallback neutro.
MarketInfo _info(bool aperto, {String? sessione}) => (
  aperto: aperto,
  chiusuraAt: null,
  riaperturaTesto: null,
  riaperturaSessione: sessione,
);

Future<({MarketBloc bloc, _FakeMarketService service})> _showMarket(
  WidgetTester tester, {
  required bool open,
  required bool completed,
  List<PlayerModel> roster = const [],
  List<PlayerModel> catalog = const [],
  Stream<MarketInfo>? marketInfoStream,
  String? riaperturaSessione,
}) async {
  final service = _FakeMarketService(
    completed: completed,
    roster: roster,
    catalog: catalog,
  );
  final bloc = MarketBloc(
    marketService: service,
    authService: _FakeAuthService(),
  )..add(LoadMarketDraft());
  addTearDown(bloc.close);

  await tester.pumpWidget(
    AuthServiceScope(
      service: _FakeAuthService(),
      child: MaterialApp(
        home: BlocProvider.value(
          value: bloc,
          child: MarketPage(
            marketInfoStream:
                marketInfoStream ??
                Stream.value(_info(open, sessione: riaperturaSessione)),
          ),
        ),
      ),
    ),
  );
  await _pumpUntil(
    tester,
    () =>
        bloc.state.status != MarketStatus.loading &&
        bloc.state.status != MarketStatus.notLoaded,
    reason: 'il caricamento del MarketBloc non è terminato',
  );
  await tester.pump();
  return (bloc: bloc, service: service);
}

Future<void> _enterDirtyEdit(WidgetTester tester, MarketBloc bloc) async {
  final editButton = find.byKey(const ValueKey('market-edit'));
  await _pumpUntil(
    tester,
    () => editButton.hitTestable().evaluate().isNotEmpty,
    reason: 'il pulsante di modifica non è diventato cliccabile',
  );
  await tester.tap(editButton.hitTestable());
  await _pumpUntil(tester, () => bloc.state.isEditMode);
  bloc.add(RemovePlayer(_originalPlayer));
  await _pumpUntil(tester, () => bloc.state.isDirty);
}

void main() {
  testWidgets('la ricerca nel selettore resta al rientro nella categoria', (
    tester,
  ) async {
    final roster = _completeRoster();
    await _showMarket(tester, open: true, completed: false, catalog: roster);
    Future<void> apriScelta() async {
      final scegli = find.text('Scegli').hitTestable();
      for (var i = 0; i < 10 && scegli.evaluate().isEmpty; i++) {
        await tester.dragFrom(const Offset(400, 480), const Offset(0, -90));
        await tester.pump();
      }
      await tester.tap(scegli.first);
      await tester.pumpAndSettle();
    }

    await apriScelta();
    await tester.enterText(find.byType(TextField), '1-2');
    await tester.tap(find.text('Fine'));
    await tester.pumpAndSettle();
    await apriScelta();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '1-2',
    );
    expect(find.text('Giocatore 1-2'), findsOneWidget);
    expect(find.text('Giocatore 1-0'), findsNothing);
  });

  testWidgets('il primo frame non mostra una rosa vuota mentre carica', (
    tester,
  ) async {
    final service = _FakeMarketService(
      completed: false,
      latency: const Duration(milliseconds: 140),
    );
    final auth = _FakeAuthService();
    final bloc = MarketBloc(marketService: service, authService: auth)
      ..add(LoadMarketDraft());
    addTearDown(bloc.close);

    await tester.pumpWidget(
      AuthServiceScope(
        service: auth,
        child: MaterialApp(
          home: BlocProvider.value(
            value: bloc,
            child: MarketPage(marketInfoStream: Stream.value(_info(true))),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('0 / 25'), findsNothing);
    expect(find.text('Caricamento del mercato'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      find.byKey(const ValueKey('market-loading-skeleton')),
      findsOneWidget,
    );
    expect(find.text('Componi la rosa'), findsNothing);
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
  });

  group('mercato chiuso: una striscia sola', () {
    const testo =
        'Puoi consultare il listino e i voti, ma non cambiare la rosa. '
        'Ti avvisiamo quando riapre.';

    testWidgets('niente finestra modale: solo la striscia in testa', (
      tester,
    ) async {
      // Audit UI del 15/10/2026, intervento 5: la finestra con «Conferma»
      // ripeteva la striscia e bloccava lo schermo.
      await _showMarket(
        tester,
        open: false,
        completed: true,
        roster: _completeRoster(),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(Dialog), findsNothing);
      expect(find.text('Conferma'), findsNothing);
      expect(find.text('Mercato chiuso'), findsOneWidget);
      expect(find.text(testo), findsOneWidget);
      expect(find.text('Consultazione listino'), findsOneWidget);
    });

    testWidgets('la riapertura configurata entra nella striscia', (
      tester,
    ) async {
      await _showMarket(
        tester,
        open: false,
        completed: true,
        roster: _completeRoster(),
        riaperturaSessione: 'la sessione di riparazione di gennaio',
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Puoi consultare il listino e i voti, ma non cambiare la rosa. '
          'Il mercato riaprirà con la sessione di riparazione di gennaio. '
          'Ti avvisiamo quando riapre.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('una riapertura vuota è trattata come non configurata', (
      tester,
    ) async {
      // Difesa contro il campo presente ma valorizzato a stringa vuota: senza
      // il trim la UI direbbe "riaprirà con ."
      await _showMarket(
        tester,
        open: false,
        completed: true,
        roster: _completeRoster(),
        riaperturaSessione: '   ',
      );
      await tester.pumpAndSettle();

      expect(find.text(testo), findsOneWidget);
      expect(find.textContaining('riaprirà con'), findsNothing);
    });

    for (final scala in const [1.0, 2.0]) {
      testWidgets('a 390 px e testo ${scala}x la striscia sta nello schermo '
          'e le chip non coprono «Ordina»', (tester) async {
        tester.view.physicalSize = const Size(1170, 2532);
        tester.view.devicePixelRatio = 3;
        tester.platformDispatcher.textScaleFactorTestValue = scala;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        await _showMarket(
          tester,
          open: false,
          completed: true,
          roster: _completeRoster(),
          catalog: _completeRoster(),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final striscia = tester.getRect(
          find.byKey(const ValueKey('avviso-mercato-chiuso')),
        );
        expect(striscia.left, greaterThanOrEqualTo(0));
        expect(striscia.right, lessThanOrEqualTo(390));

        // Le chip di categoria finiscono SOPRA la riga M/F e «Ordina»: con
        // la fascia alta 44 fissi, al 200% ci debordavano sopra.
        final categorie = tester.getRect(
          find.byKey(const ValueKey('listino-filtro-categoria')),
        );
        final ordina = tester.getRect(find.text('Ordina'));
        final chipM = tester.getRect(find.text('M').first);
        expect(categorie.bottom, lessThanOrEqualTo(ordina.top));
        expect(categorie.bottom, lessThanOrEqualTo(chipM.top));
        expect(chipM.overlaps(ordina), isFalse);
        if (find.text('Ordina').hitTestable().evaluate().isEmpty) {
          final outer = tester
              .state<NestedScrollViewState>(find.byType(NestedScrollView))
              .outerController;
          outer.jumpTo(
            (ordina.top - 130).clamp(0.0, outer.position.maxScrollExtent),
          );
          await tester.pumpAndSettle();
        }
        expect(find.text('Ordina').hitTestable(), findsOneWidget);
      });
    }
  });

  group('matrice mercato', () {
    testWidgets('aperto e rosa assente mostra la creazione senza avviso', (
      tester,
    ) async {
      await _showMarket(tester, open: true, completed: false);

      expect(find.text('Componi la rosa'), findsOneWidget);
      expect(find.text('Ultima possibilità'), findsNothing);
      expect(find.byKey(const ValueKey('market-edit')), findsNothing);
    });

    testWidgets('chiuso e rosa assente lascia la creazione con avviso', (
      tester,
    ) async {
      await _showMarket(tester, open: false, completed: false);

      expect(find.text('Componi la rosa'), findsOneWidget);
      expect(find.text('Ultima possibilità'), findsOneWidget);
      expect(find.byKey(const ValueKey('market-edit')), findsNothing);
    });

    testWidgets('l\'avviso cita la riapertura configurata, in italiano', (
      tester,
    ) async {
      // Il testo era costruito incollando il valore dopo "fino a", e sul
      // device si leggeva "bloccata fino a la sessione di riparazione".
      // Nessun test lo copriva: questo lo copre.
      await _showMarket(
        tester,
        open: false,
        completed: false,
        riaperturaSessione: 'la sessione di riparazione di gennaio',
      );

      expect(
        find.textContaining(
          'la rosa sarà bloccata. Il mercato riaprirà con la sessione di '
          'riparazione di gennaio.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('fino a la'), findsNothing);
    });

    testWidgets('senza riapertura configurata l\'avviso non promette date', (
      tester,
    ) async {
      await _showMarket(tester, open: false, completed: false);

      expect(
        find.textContaining('Il mercato riaprirà più avanti.'),
        findsOneWidget,
      );
      expect(find.textContaining('gennaio'), findsNothing);
    });

    testWidgets('aperto e rosa completata mostra riepilogo modificabile', (
      tester,
    ) async {
      final result = await _showMarket(
        tester,
        open: true,
        completed: true,
        roster: _completeRoster(),
      );

      expect(result.bloc.state.draft.isRosterComplete, isTrue);
      // La sezione Mercato e' il listino anche a rosa completata.
      expect(find.text('Listino'), findsOneWidget);
      expect(find.byKey(const ValueKey('market-edit')), findsOneWidget);
      expect(find.text('Consultazione listino'), findsNothing);
    });

    testWidgets(
      'rosa completata attende il primo stato mercato prima di mostrare edit',
      (tester) async {
        final marketOpen = StreamController<MarketInfo>();
        addTearDown(marketOpen.close);

        await _showMarket(
          tester,
          open: true,
          completed: true,
          roster: _completeRoster(),
          marketInfoStream: marketOpen.stream,
        );

        // La sezione Mercato e' il listino anche a rosa completata.
        expect(find.text('Listino'), findsOneWidget);
        expect(find.byKey(const ValueKey('market-edit')), findsNothing);
        expect(find.text('Consultazione listino'), findsNothing);

        marketOpen.add(_info(true));
        await _pumpUntil(
          tester,
          () => find.byKey(const ValueKey('market-edit')).evaluate().isNotEmpty,
        );

        // La sezione Mercato e' il listino anche a rosa completata.
        expect(find.text('Listino'), findsOneWidget);
        expect(find.byKey(const ValueKey('market-edit')), findsOneWidget);
      },
    );

    testWidgets(
      'al repump ascolta il nuovo stato mercato e ignora quello precedente',
      (tester) async {
        final oldMarketOpen = StreamController<MarketInfo>.broadcast(
          sync: true,
        );
        final newMarketOpen = StreamController<MarketInfo>.broadcast(
          sync: true,
        );
        addTearDown(oldMarketOpen.close);
        addTearDown(newMarketOpen.close);

        final shown = await _showMarket(
          tester,
          open: true,
          completed: true,
          roster: _completeRoster(),
          marketInfoStream: oldMarketOpen.stream,
        );
        oldMarketOpen.add(_info(true));
        await tester.pump();
        expect(find.byKey(const ValueKey('market-edit')), findsOneWidget);

        await tester.pumpWidget(
          AuthServiceScope(
            service: _FakeAuthService(),
            child: MaterialApp(
              home: BlocProvider.value(
                value: shown.bloc,
                child: MarketPage(marketInfoStream: newMarketOpen.stream),
              ),
            ),
          ),
        );
        await tester.pump();

        // La sezione Mercato e' il listino anche a rosa completata.
        expect(find.text('Listino'), findsOneWidget);
        expect(find.byKey(const ValueKey('market-edit')), findsNothing);
        expect(find.text('Consultazione listino'), findsNothing);

        oldMarketOpen.add(_info(false));
        await tester.pump();
        // La sezione Mercato e' il listino anche a rosa completata.
        expect(find.text('Listino'), findsOneWidget);
        expect(find.byKey(const ValueKey('market-edit')), findsNothing);
        expect(find.text('Consultazione listino'), findsNothing);

        newMarketOpen.add(_info(false));
        await tester.pump();
        expect(find.byKey(const ValueKey('market-edit')), findsNothing);
        expect(find.text('Consultazione listino'), findsOneWidget);
      },
    );

    testWidgets('chiuso e rosa completata mostra il listino in sola lettura', (
      tester,
    ) async {
      final result = await _showMarket(
        tester,
        open: false,
        completed: true,
        roster: _completeRoster(),
      );

      expect(result.bloc.state.draft.isRosterComplete, isTrue);
      expect(find.text('Consultazione listino'), findsOneWidget);
      expect(find.byKey(const ValueKey('market-edit')), findsNothing);
      expect(find.text('Componi la rosa'), findsNothing);
    });

    testWidgets('a mercato aperto NON compare il reminder "Mercato chiuso"', (
      tester,
    ) async {
      // Il reminder in cima al listino era renderizzato senza condizione,
      // così a mercato aperto la pagina diceva "Mercato chiuso · Solo
      // consultazione" mentre il titolo era "Listino" e il pulsante
      // "Modifica rosa" era attivo: tre affermazioni in contraddizione.
      await _showMarket(
        tester,
        open: true,
        completed: true,
        roster: _completeRoster(),
      );

      expect(find.text('Listino'), findsOneWidget);
      expect(find.byKey(const ValueKey('market-edit')), findsOneWidget);
      expect(find.text('Mercato chiuso'), findsNothing);
    });
  });

  testWidgets('annulla modifica sporca ripristina la rosa e il riepilogo', (
    tester,
  ) async {
    final (:bloc, :service) = await _showMarket(
      tester,
      open: true,
      completed: true,
      roster: [_originalPlayer],
    );
    await _enterDirtyEdit(tester, bloc);

    expect(bloc.state.draft.players, isEmpty);
    expect(find.byKey(const ValueKey('market-cancel')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('market-cancel')));
    await tester.pump();
    expect(find.byKey(const ValueKey('market-confirm-cancel')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('market-confirm-cancel')));
    await _pumpUntil(
      tester,
      () =>
          !bloc.state.isEditMode && find.text('Listino').evaluate().isNotEmpty,
    );

    // La sezione Mercato e' il listino anche a rosa completata.
    expect(find.text('Listino'), findsOneWidget);
    expect(bloc.state.draft.players, [_originalPlayer]);
    expect(bloc.state.isDirty, isFalse);
    expect(service.savedDrafts.last.complete, isTrue);
    expect(service.savedDrafts.last.draft.players, [_originalPlayer]);
  });

  testWidgets('back durante modifica sporca applica lo stesso annullamento', (
    tester,
  ) async {
    final (:bloc, :service) = await _showMarket(
      tester,
      open: true,
      completed: true,
      roster: [_originalPlayer],
    );
    await _enterDirtyEdit(tester, bloc);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byKey(const ValueKey('market-confirm-cancel')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('market-confirm-cancel')));
    await _pumpUntil(
      tester,
      () =>
          !bloc.state.isEditMode && find.text('Listino').evaluate().isNotEmpty,
    );

    // La sezione Mercato e' il listino anche a rosa completata.
    expect(find.text('Listino'), findsOneWidget);
    expect(bloc.state.draft.players, [_originalPlayer]);
    expect(service.savedDrafts.last.complete, isTrue);
  });

  group('posti liberi della rosa', () {
    testWidgets('a rosa vuota mostra un posto per ogni slot di categoria', (
      tester,
    ) async {
      // Prima restava una scritta grigia al centro dello schermo, che non
      // diceva quanti giocatori servissero.
      await _showMarket(tester, open: true, completed: false);
      await tester.pump();

      // La vista si apre sulla 1ª categoria, che ne richiede 3.
      // Lo slot libero ora porta la SIGLA di categoria condivisa invece di
      // ripeterla nella frase, e il primo posto si annuncia come il prossimo:
      // «Prossimo posto libero», poi «Posto libero · 2°», «· 3°».
      expect(
        find.byType(RosterSlotPlaceholder),
        findsNWidgets(MarketDraft.categoryLimits[1]!),
      );
      expect(find.text('Prossimo posto libero'), findsOneWidget);
      expect(find.textContaining('Nessun giocatore di'), findsNothing);
    });

    testWidgets('un giocatore acquistato consuma un posto libero', (
      tester,
    ) async {
      // Il numero di posti è DERIVATO dal conteggio, non tenuto a parte:
      // è ciò che li fa sparire agli acquisti e riapparire alle rimozioni
      // senza doverlo gestire a mano.
      await _showMarket(
        tester,
        open: true,
        completed: false,
        roster: [_originalPlayer],
      );
      await tester.pump();

      expect(
        find.byType(RosterSlotPlaceholder),
        findsNWidgets(MarketDraft.categoryLimits[1]! - 1),
      );
      expect(find.text('Giocatrice Originale'), findsOneWidget);
    });
  });

  // Segnalazione del 13/10/2026 («non mi fa modificare»): su un telefono
  // Android con testo grande, a mercato chiuso e con i crediti insufficienti,
  // le testate fisse riempivano tutto lo schermo e l'elenco della categoria,
  // dentro un `Expanded`, restava alto zero. Si vedeva solo la barra in fondo.
  group('elenco atleti su schermo piccolo e testo grande', () {
    PlayerModel atleta(String id, int categoria, int prezzo) => PlayerModel(
      id: id,
      nome: 'Atleta $id',
      categoria: categoria,
      rank: 1,
      prezzo: prezzo,
      punteggioMedio: 6,
      sesso: 'M',
      dataNascita: DateTime(2000),
      avatarUrl: '',
    );

    // Due di 1ª a 160 FP: restano 30 FP, ma per i 23 posti liberi ne servono
    // almeno 10 + 22×5 = 120. Compare quindi «Fantapalline insufficienti».
    final rosa = [atleta('a', 1, 160), atleta('b', 1, 160)];
    final listino = [
      ...rosa,
      atleta('c1', 1, 10),
      for (var c = 2; c <= 4; c++)
        for (var i = 0; i < 10; i++) atleta('c$c-$i', c, 5),
    ];

    for (final scala in const [1.3, 1.6, 2.0]) {
      testWidgets('360×640 a testo ${scala}x: atleti visibili e rimovibili', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 3;
        tester.platformDispatcher.textScaleFactorTestValue = scala;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final market = await _showMarket(
          tester,
          open: false,
          completed: false,
          roster: rosa,
          catalog: listino,
        );
        await tester.pump();

        // Le due condizioni del caso reale, insieme.
        expect(find.text('Ultima possibilità'), findsOneWidget);
        expect(find.text('Fantapalline insufficienti'), findsOneWidget);

        // L'atleta si raggiunge scorrendo, e il «−» della sua riga si può
        // premere. Prima l'elenco era alto zero: nessuna riga da trovare.
        final riga = find.ancestor(
          of: find.text('Atleta a'),
          matching: find.byType(PlayerRowCard),
        );
        final togli = find.descendant(
          of: riga,
          matching: find.byTooltip('Togli dalla rosa'),
        );
        // Si scorre come farebbe il dito: trascinando verso l'alto. A 1,6x
        // la testata da sola supera i 750 pt su 410 di area utile.
        for (var i = 0; i < 60 && togli.hitTestable().evaluate().isEmpty; i++) {
          await tester.drag(
            find.byType(NestedScrollView),
            const Offset(0, -60),
          );
          await tester.pump();
        }
        await tester.tap(togli.hitTestable());
        await _pumpUntil(
          tester,
          () => market.bloc.state.draft.players.length == 1,
          reason: "il tocco su «Togli dalla rosa» non ha rimosso l'atleta",
        );

        // E anche il «+ Scegli» resta raggiungibile.
        expect(find.text('Scegli').hitTestable(), findsOneWidget);
      });
    }
  });

  // Il listino in consultazione ha la stessa forma: avviso, scadenza, ricerca
  // e filtri sopra l'elenco. Col testo grande la riga «Sesso / Ordina» usciva
  // dallo schermo e l'elenco si riduceva a una striscia.
  group('listino su schermo piccolo e testo grande', () {
    for (final scala in [1.0, 2.0]) {
      testWidgets(
        '320 px e testo ${scala}x: controlli uniformi e ordinamento',
        (tester) async {
          tester.view.physicalSize = const Size(320, 860);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = scala;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

          final rosa = _completeRoster();
          final atleta = PlayerModel(
            id: 'alta',
            nome: 'Atleta ad alto prezzo',
            categoria: 1,
            rank: 1,
            prezzo: 20,
            punteggioMedio: 0,
            sesso: 'F',
            dataNascita: DateTime(2000),
            avatarUrl: '',
            fascia: '1.1',
            media: 7.5,
            presenzeAVoto: 10,
          );
          await _showMarket(
            tester,
            open: false,
            completed: true,
            roster: rosa,
            catalog: [atleta, ...rosa],
          );
          await tester.tap(
            find.byKey(const ValueKey('avviso-mercato-chiuso-chiudi')),
          );
          await tester.pumpAndSettle();
          final scroll = tester.state<NestedScrollViewState>(
            find.byType(NestedScrollView),
          );
          scroll.outerController.jumpTo(
            scroll.outerController.position.maxScrollExtent,
          );
          await tester.pumpAndSettle();
          final badgePrezzi = find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('listino-media-'),
          );
          expect(badgePrezzi.evaluate().length, greaterThan(1));
          final columnRects = badgePrezzi.evaluate().map((element) {
            final box = element.findRenderObject()! as RenderBox;
            return box.localToGlobal(Offset.zero) & box.size;
          });
          expect(columnRects.map((r) => r.width).toSet(), hasLength(1));
          expect(columnRects.map((r) => r.right).toSet(), hasLength(1));

          scroll.outerController.jumpTo(0);
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('Prezzo e fascia'));
          await tester.tap(find.text('Prezzo e fascia'));
          await tester.pumpAndSettle();
          final controls = find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('listino-chip-'),
          );
          final boxes = controls.evaluate().map(
            (e) => e.findRenderObject()! as RenderBox,
          );
          expect(boxes, hasLength(11));
          final heights = boxes.map((box) => box.size.height).toSet();
          expect(heights, hasLength(1));
          expect(heights.single, greaterThanOrEqualTo(48));
          for (final box in boxes) {
            final left = box.localToGlobal(Offset.zero).dx;
            expect(left, greaterThanOrEqualTo(0));
            expect(left + box.size.width, lessThanOrEqualTo(320));
          }
          expect(tester.takeException(), isNull);

          scroll.outerController.jumpTo(0);
          await tester.pumpAndSettle();
          final ordinamento = find.text('Ordina');
          if (ordinamento.hitTestable().evaluate().isEmpty) {
            final outer = scroll.outerController;
            outer.jumpTo(
              (tester.getTopLeft(ordinamento).dy - 130).clamp(
                0.0,
                outer.position.maxScrollExtent,
              ),
            );
            await tester.pumpAndSettle();
          }
          await tester.tap(ordinamento.hitTestable());
          await tester.pumpAndSettle();
          await tester.tap(find.text('Prezzo ↑'));
          await tester.pumpAndSettle();
          expect(
            tester.widget<PlayerRowCard>(find.byType(PlayerRowCard).first).name,
            isNot(atleta.nome),
          );
        },
      );
    }
    for (final scala in const [1.3, 1.6, 2.0]) {
      testWidgets("360×640 a testo ${scala}x: l'ultimo atleta si raggiunge", (
        tester,
      ) async {
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 3;
        tester.platformDispatcher.textScaleFactorTestValue = scala;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final rosa = _completeRoster();
        await _showMarket(
          tester,
          open: false,
          completed: true,
          roster: rosa,
          catalog: rosa,
        );
        await tester.pump();
        // «Ordina» resta nello schermo in larghezza: puo' stare sotto la
        // piega quando la striscia del mercato chiuso, al 200%, occupa la
        // prima schermata, ma ci si arriva scorrendo la testata.
        final ordina = find.text('Ordina');
        for (
          var i = 0;
          i < 20 && ordina.hitTestable().evaluate().isEmpty;
          i++
        ) {
          await tester.drag(
            find.byType(NestedScrollView),
            const Offset(0, -60),
          );
          await tester.pump();
        }
        expect(ordina.hitTestable(), findsOneWidget);
        expect(tester.getRect(ordina).right, lessThanOrEqualTo(360));

        // Ordinamento di default per prezzo decrescente: a prezzi uguali
        // l'ultimo dell'elenco e' comunque uno dei 25, e basta raggiungerne
        // uno qualsiasi della 4ª in fondo.
        final ultimo = find.text('Giocatore 4-4');
        for (
          var i = 0;
          i < 80 && ultimo.hitTestable().evaluate().isEmpty;
          i++
        ) {
          await tester.drag(
            find.byType(NestedScrollView),
            const Offset(0, -120),
          );
          await tester.pump();
        }
        expect(ultimo.hitTestable(), findsOneWidget);
      });
    }
  });

  // Richiesta del titolare (14/10/2026): ogni avviso del Mercato ha una X per
  // chiuderlo. Chiudere l'avviso non cancella l'informazione: i crediti che
  // mancano restano scritti nella testata.
  group('avvisi chiudibili', () {
    PlayerModel atleta(String id, int categoria, int prezzo) => PlayerModel(
      id: id,
      nome: 'Atleta $id',
      categoria: categoria,
      rank: 1,
      prezzo: prezzo,
      punteggioMedio: 6,
      sesso: 'M',
      dataNascita: DateTime(2000),
      avatarUrl: '',
    );

    testWidgets(
      'la X chiude «Ultima possibilità» e «Fantapalline insufficienti»',
      (tester) async {
        final rosa = [atleta('a', 1, 160), atleta('b', 1, 160)];
        await _showMarket(
          tester,
          open: false,
          completed: false,
          roster: rosa,
          catalog: [
            ...rosa,
            atleta('c1', 1, 10),
            for (var c = 2; c <= 4; c++)
              for (var i = 0; i < 10; i++) atleta('c$c-$i', c, 5),
          ],
        );
        await tester.pump();
        expect(find.text('Ultima possibilità'), findsOneWidget);
        expect(find.text('Fantapalline insufficienti'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('avviso-ultima-possibilita-chiudi')),
        );
        await tester.pump();
        expect(find.text('Ultima possibilità'), findsNothing);
        // L'altro avviso non si chiude insieme al primo.
        expect(find.text('Fantapalline insufficienti'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('avviso-crediti-insufficienti-chiudi')),
        );
        await tester.pump();
        expect(find.text('Fantapalline insufficienti'), findsNothing);
        // L'informazione resta nella testata dei crediti.
        expect(find.textContaining('servono almeno'), findsOneWidget);
      },
    );

    testWidgets('la X ha un\'area di presa da 48 dp e si annuncia', (
      tester,
    ) async {
      await _showMarket(tester, open: false, completed: false);
      await tester.pump();
      final x = find.byKey(const ValueKey('avviso-ultima-possibilita-chiudi'));
      expect(
        find.descendant(of: x, matching: find.byTooltip('Chiudi avviso')),
        findsOneWidget,
      );
      final area = tester.getSize(x);
      expect(area.width, greaterThanOrEqualTo(48));
      expect(area.height, greaterThanOrEqualTo(48));
    });

    testWidgets('la X chiude il promemoria «Mercato chiuso» del listino', (
      tester,
    ) async {
      final rosa = _completeRoster();
      await _showMarket(
        tester,
        open: false,
        completed: true,
        roster: rosa,
        catalog: rosa,
      );
      await tester.pump();
      final x = find.byKey(const ValueKey('avviso-mercato-chiuso-chiudi'));
      expect(x, findsOneWidget);
      expect(find.byIcon(Icons.lock_rounded), findsOneWidget);

      await tester.tap(x);
      await tester.pump();
      expect(x, findsNothing);
      expect(find.byIcon(Icons.lock_rounded), findsNothing);
      // Il titolo dice ancora che e' solo consultazione.
      expect(find.text('Consultazione listino'), findsOneWidget);
    });
  });
}
