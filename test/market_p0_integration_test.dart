// Integrazione FYP-CORE-B02-FIX (#8) + FYP-CORE-002 (#2).
//
// I due delta si toccano in tre punti, e questi test coprono SOLO la loro
// convivenza — non ri-verificano cio' che i rispettivi test gia' provano:
//
//   1. il tetto unico di #8 e gli span di #2 devono coesistere: il timeout
//      chiude la trace invece di lasciarla aperta;
//   2. `MarketStatus.loadError` e' uno stato terminale anche per il tracing,
//      quindi ha un primo frame utile;
//   3. il `TimeoutException` deve avere una categoria propria e non `unknown`.

import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/diagnostics/market_load_trace.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/services/auth_service.dart';
import 'package:fyp/core/services/market_service.dart';
import 'package:fyp/core/widgets/error_state.dart';
import 'package:fyp/features/market/bloc/market_bloc.dart';
import 'package:fyp/features/market/bloc/market_event.dart';
import 'package:fyp/features/market/bloc/market_state.dart';
import 'package:fyp/features/market/market_page.dart';
import 'package:fyp/features/market/models/market_draft.dart';
import 'package:fyp/features/market/services/market_closed_notice_service.dart';

const _tetto = Duration(milliseconds: 300);

class _FakeUser implements User {
  @override
  String get uid => 'integration-user';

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

/// Catalogo che resta appeso finche' non lo si sblocca: e' la causa isolata
/// da FYP-CORE-B02, qui usata come innesco del percorso integrato.
class _CatalogoSospeso implements MarketService {
  _CatalogoSospeso({this.catalogo = const []});

  final List<PlayerModel> catalogo;
  bool sospeso = true;
  int letture = 0;
  final _pendenti = <Completer<List<PlayerModel>>>[];

  @override
  Future<List<PlayerModel>> getUserRoster(String uid) async => const [];

  @override
  Future<List<PlayerModel>> getAllActivePlayers() {
    letture++;
    if (!sospeso) return Future.value(catalogo);
    final completer = Completer<List<PlayerModel>>();
    _pendenti.add(completer);
    return completer.future;
  }

  @override
  Future<bool> isRosterCompleted(String uid) async => false;

  @override
  Future<void> saveUserDraft(String uid, MarketDraft draft, bool isComplete) =>
      Future.value();

  void rilascia() {
    for (final c in _pendenti) {
      if (!c.isCompleted) c.complete(catalogo);
    }
    _pendenti.clear();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeNoticeStore implements MarketClosedNoticeStore {
  @override
  Future<bool> claim(String uid) async => false;
}

PlayerModel _giocatore(int i) => PlayerModel(
  id: 'p$i',
  nome: 'Giocatore $i',
  categoria: 1,
  rank: i + 1,
  prezzo: 10,
  punteggioMedio: 6,
  sesso: 'M',
  dataNascita: DateTime(2000),
  avatarUrl: '',
);

MarketInfo _info(bool aperto) => (
  aperto: aperto,
  chiusuraAt: null,
  riaperturaTesto: null,
  riaperturaSessione: null,
);

Map<String, Object?> _record(String line) {
  expect(line, startsWith('[market-trace] '));
  return jsonDecode(line.substring('[market-trace] '.length))
      as Map<String, Object?>;
}

/// Orologio finto agganciato al tempo finto del `WidgetTester`, così le
/// durate della trace seguono i `pump`.
int Function() _orologio(WidgetTester tester) =>
    () => tester.binding.clock.now().microsecondsSinceEpoch;

({MarketBloc bloc, MarketLoadTrace trace}) _costruisci(
  WidgetTester tester,
  _CatalogoSospeso servizio,
  List<String> righe, {
  void Function(String)? writeLine,
}) {
  final trace = MarketLoadTrace.enabledForTest(
    runId: 'run-integrazione',
    nowMicros: _orologio(tester),
    writeLine: writeLine ?? righe.add,
  );
  final bloc = MarketBloc(
    marketService: servizio,
    authService: _FakeAuthService(),
    loadTimeout: _tetto,
    trace: trace,
  );
  // Non attesa: se il caricamento fosse ancora appeso, `close()` aspetterebbe
  // l'handler in volo e il test resterebbe appeso invece che rosso.
  addTearDown(() {
    servizio.rilascia();
    unawaited(bloc.close());
  });
  return (bloc: bloc, trace: trace);
}

Future<MarketBloc> _montaMercato(
  WidgetTester tester,
  _CatalogoSospeso servizio,
  List<String> righe, {
  void Function(String)? writeLine,
}) async {
  final costruito = _costruisci(tester, servizio, righe, writeLine: writeLine);

  await tester.pumpWidget(
    AuthServiceScope(
      service: _FakeAuthService(),
      child: MaterialApp(
        home: BlocProvider.value(
          value: costruito.bloc,
          child: MarketPage(
            marketInfoStream: Stream.value(_info(true)),
            closedNoticeStore: _FakeNoticeStore(),
            trace: costruito.trace,
          ),
        ),
      ),
    ),
  );
  // L'evento parte DOPO il montaggio, come nella rotta reale: `BlocProvider`
  // e' lazy, quindi il primo build vede lo stato iniziale e il passaggio a
  // `loading` arriva al listener. Anticiparlo lo renderebbe invisibile alla
  // pagina, e con esso il primo frame utile.
  costruito.bloc.add(LoadMarketDraft());
  return costruito.bloc;
}

Iterable<Map<String, Object?>> _di(List<String> righe, String operation) =>
    righe.map(_record).where((r) => r['operation'] == operation);

void main() {
  group('convivenza #8 (tetto) + #2 (tracing)', () {
    testWidgets('il timeout chiude la trace con categoria propria', (
      tester,
    ) async {
      final righe = <String>[];
      final bloc = await _montaMercato(tester, _CatalogoSospeso(), righe);

      await tester.pump();
      await tester.pump(_tetto * 2);
      await tester.pump();

      expect(bloc.state.status, MarketStatus.loadError);

      final caricamenti = _di(righe, 'loadMarketDraft').toList();
      expect(
        caricamenti,
        hasLength(2),
        reason: 'uno start e un solo terminale',
      );
      expect(caricamenti.first['event'], 'start');

      final terminale = caricamenti.last;
      expect(terminale['event'], 'error');
      expect(
        terminale['errorCategory'],
        'timeout',
        reason:
            'il tetto di #8 non deve finire in `unknown`: e\' la categoria '
            'che FYP-CORE-B02 ha isolato e che va contata a parte',
      );
      expect(terminale['durationMs'], isNotNull);

      // La lettura appesa resta uno span aperto: e' il fatto, non un difetto.
      // Cio' che deve chiudersi e' il CARICAMENTO.
      final catalogo = _di(righe, 'catalog').toList();
      expect(catalogo, hasLength(1));
      expect(catalogo.single['event'], 'start');
    });

    testWidgets('loadError produce un primo frame utile', (tester) async {
      final righe = <String>[];
      await _montaMercato(tester, _CatalogoSospeso(), righe);

      await tester.pump();
      expect(_di(righe, 'meaningfulRender'), isEmpty);

      await tester.pump(_tetto * 2);
      await tester.pump();

      expect(find.byType(ErrorState), findsOneWidget);
      final render = _di(righe, 'meaningfulRender').toList();
      expect(
        render,
        hasLength(1),
        reason:
            'lo schermo di errore e\' uno stato terminale a tutti gli '
            'effetti: senza questo, proprio i guasti resterebbero non misurati',
      );
      expect(render.single['state'], 'loadError');
      expect(render.single['totalElapsedMs'], isNotNull);
    });

    testWidgets('il retry produce una nuova load correlabile', (tester) async {
      final righe = <String>[];
      final servizio = _CatalogoSospeso(catalogo: [_giocatore(0)]);
      final bloc = await _montaMercato(tester, servizio, righe);

      await tester.pump(_tetto * 2);
      await tester.pump();
      expect(_di(righe, 'loadMarketDraft'), hasLength(2));

      servizio.sospeso = false;
      await tester.tap(find.widgetWithText(OutlinedButton, 'Riprova'));
      await tester.pump();
      await tester.pump();

      expect(servizio.letture, 2);
      expect(bloc.state.status, MarketStatus.initial);

      final caricamenti = _di(righe, 'loadMarketDraft').toList();
      expect(caricamenti, hasLength(4), reason: 'due load, due terminali');
      expect(caricamenti[2]['event'], 'start');
      expect(caricamenti[3]['event'], 'end');
      expect(caricamenti[3]['errorCategory'], isNull);

      final render = _di(righe, 'meaningfulRender').toList();
      expect(render, hasLength(2), reason: 'anche il retry ha il suo frame');
      expect(render.last['state'], 'initial');

      // Correlazione: stessa run, sequenza strettamente monotona.
      final sequenze = righe.map(_record).map((r) => r['sequence']! as int);
      expect(righe.map(_record).map((r) => r['runId']).toSet(), {
        'run-integrazione',
      });
      expect(sequenze.toList(), orderedEquals(sequenze.toList()..sort()));
    });

    testWidgets('un sink rotto non toglie la protezione del tetto', (
      tester,
    ) async {
      // Il caso peggiore: tracing attivo che fallisce a ogni scrittura MENTRE
      // una lettura resta appesa. L'osservazione non deve propagare, e il
      // tetto deve continuare a proteggere il mercato.
      final bloc = await _montaMercato(
        tester,
        _CatalogoSospeso(),
        <String>[],
        writeLine: (_) => throw StateError('sink non scrivibile'),
      );

      await tester.pump();
      await tester.pump(_tetto * 2);
      await tester.pump();

      expect(
        bloc.state.status,
        MarketStatus.loadError,
        reason: 'il tracing e\' osservativo: non partecipa all\'esito',
      );
      expect(find.byType(ErrorState), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Riprova'), findsOneWidget);
    });

    testWidgets('i record di timeout e loadError non contengono PII', (
      tester,
    ) async {
      final righe = <String>[];
      await _montaMercato(
        tester,
        _CatalogoSospeso(catalogo: [_giocatore(0)]),
        righe,
      );

      await tester.pump(_tetto * 2);
      await tester.pump();

      const chiaviAmmesse = {
        'schemaVersion',
        'runId',
        'sequence',
        'phase',
        'operation',
        'event',
        'elapsedMs',
        'durationMs',
        'totalElapsedMs',
        'documentCount',
        'athleteCount',
        'temperature',
        'source',
        'state',
        'errorCategory',
      };
      const vietati = [
        'integration-user', // uid
        'Giocatore', // nome giocatore
        'p0', // id giocatore
        'TimeoutException', // messaggio dell'eccezione
        'Server non raggiungibile', // testo utente
      ];

      expect(righe, isNotEmpty);
      for (final riga in righe) {
        for (final vietato in vietati) {
          expect(
            riga,
            isNot(contains(vietato)),
            reason: 'nessun dato identificante o messaggio nella trace',
          );
        }
        expect(_record(riga).keys, everyElement(isIn(chiaviAmmesse)));
      }
    });
  });
}
