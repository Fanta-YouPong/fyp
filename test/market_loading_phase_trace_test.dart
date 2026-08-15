// Strumentazione diagnostica per FYP-CORE-B02 (issue #7).
//
// NON è un test di comportamento atteso: è la MISURA che isola la fase in cui
// il caricamento del mercato si ferma, e che esclude una per una le ipotesi
// alternative. Ogni scenario stampa la traccia temporale delle fasi.
//
// Fasi osservate lungo `MarketBloc._onLoadMarketDraft`:
//   auth      lettura di `authService.currentUser`
//   roster    `marketService.getUserRoster`
//   catalogo  `marketService.getAllActivePlayers`
//   completa  `marketService.isRosterCompleted`
//   stato     costruzione ed emissione dello stato finale
//
// La domanda a cui risponde: dopo quali fasi il bloc raggiunge uno stato
// TERMINALE (≠ loading), e dopo quali no.

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/services/auth_service.dart';
import 'package:fyp/core/services/market_service.dart';
import 'package:fyp/features/market/bloc/market_bloc.dart';
import 'package:fyp/features/market/bloc/market_event.dart';
import 'package:fyp/features/market/bloc/market_state.dart';
import 'package:fyp/features/market/models/market_draft.dart';

/// Tetto oltre il quale, in un test senza rete, un caricamento va considerato
/// NON terminante: tutte le fasi qui sono fake e completano in microtask.
const _tettoTerminazione = Duration(seconds: 2);

enum _Comportamento {
  ok,

  /// `permission-denied` dalle regole Firestore.
  permissionDenied,

  /// `failed-precondition` — è ciò che Firestore restituisce quando manca
  /// l'indice richiesto da una query.
  indiceMancante,

  /// Errore di mapping del documento (campo assente/di tipo sbagliato).
  mappingRotto,

  /// La Future non completa MAI: nessuna eccezione, nessun valore.
  nonCompleta,
}

class _Traccia {
  _Traccia() : _orologio = Stopwatch()..start();

  final Stopwatch _orologio;
  final righe = <String>[];
  final fasiEntrate = <String>{};
  final fasiUscite = <String>{};

  void entra(String fase) {
    fasiEntrate.add(fase);
    righe.add('${_ms}ms  → $fase');
  }

  void esce(String fase, String esito) {
    fasiUscite.add(fase);
    righe.add('${_ms}ms  ← $fase ($esito)');
  }

  void nota(String testo) => righe.add('${_ms}ms  · $testo');

  String get _ms => _orologio.elapsedMilliseconds.toString().padLeft(4);

  String rendi(String titolo) =>
      ['── $titolo', ...righe.map((r) => '   $r')].join('\n');
}

class _FakeUser implements User {
  @override
  String get uid => 'test-user';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuthService implements AuthService {
  _FakeAuthService({this.user});

  final User? user;

  @override
  User? get currentUser => user;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Servizio pilotabile fase per fase: è il punto di iniezione dei guasti.
class _ServizioPilotato implements MarketService {
  _ServizioPilotato(
    this.traccia, {
    this.roster = _Comportamento.ok,
    this.catalogo = _Comportamento.ok,
    this.completa = _Comportamento.ok,
    this.catalogoDati = const [],
  });

  final _Traccia traccia;
  final _Comportamento roster;
  final _Comportamento catalogo;
  final _Comportamento completa;
  final List<PlayerModel> catalogoDati;

  /// Tenute vive per non far raccogliere le Future pendenti dal GC.
  final _pendenti = <Completer<Object?>>[];

  /// Sblocca le letture appese: serve solo allo smontaggio.
  void rilascia() {
    for (final c in _pendenti) {
      if (!c.isCompleted) c.complete(null);
    }
    _pendenti.clear();
  }

  Future<T> _esegui<T>(String fase, _Comportamento c, T valore) async {
    traccia.entra(fase);
    await Future<void>.delayed(Duration.zero);
    switch (c) {
      case _Comportamento.ok:
        traccia.esce(fase, 'ok');
        return valore;
      case _Comportamento.permissionDenied:
        traccia.esce(fase, 'throw permission-denied');
        throw FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
          message: 'Missing or insufficient permissions.',
        );
      case _Comportamento.indiceMancante:
        traccia.esce(fase, 'throw failed-precondition (indice mancante)');
        throw FirebaseException(
          plugin: 'cloud_firestore',
          code: 'failed-precondition',
          message: 'The query requires an index.',
        );
      case _Comportamento.mappingRotto:
        traccia.esce(fase, 'throw TypeError (mapping)');
        throw TypeError();
      case _Comportamento.nonCompleta:
        traccia.nota('$fase: Future PENDENTE (non completerà mai)');
        final completer = Completer<Object?>();
        _pendenti.add(completer);
        return await completer.future as T;
    }
  }

  @override
  Future<List<PlayerModel>> getUserRoster(String uid) =>
      _esegui('roster', roster, const <PlayerModel>[]);

  @override
  Future<List<PlayerModel>> getAllActivePlayers() =>
      _esegui('catalogo', catalogo, catalogoDati);

  @override
  Future<bool> isRosterCompleted(String uid) =>
      _esegui('completa', completa, false);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

PlayerModel _giocatore(int categoria, int i) => PlayerModel(
  id: 'cat-$categoria-$i',
  nome: 'Giocatore $categoria-$i',
  categoria: categoria,
  rank: i + 1,
  prezzo: 10,
  punteggioMedio: 6,
  sesso: 'M',
  dataNascita: DateTime(2000),
  avatarUrl: '',
);

List<PlayerModel> _catalogoGrande(int quanti) => [
  for (var i = 0; i < quanti; i++) _giocatore((i % 4) + 1, i),
];

/// Esegue un caricamento e ritorna lo stato terminale, oppure `null` se entro
/// [_tettoTerminazione] il bloc è ancora in `loading`.
Future<MarketState?> _caricaEAttendi(
  _Traccia traccia,
  _ServizioPilotato servizio, {
  AuthService? auth,
  Duration? loadTimeout,
}) async {
  final bloc = MarketBloc(
    marketService: servizio,
    authService: auth ?? _FakeAuthService(user: _FakeUser()),
    loadTimeout: loadTimeout ?? MarketBloc.kLoadTimeout,
  );
  // Non attesa: `Bloc.close()` attende gli handler in volo, e negli scenari
  // con una lettura appesa quell'attesa non finirebbe.
  addTearDown(() {
    servizio.rilascia();
    unawaited(bloc.close());
  });

  final terminale = bloc.stream
      .firstWhere((s) => s.status != MarketStatus.loading)
      .timeout(_tettoTerminazione);

  traccia.entra('auth');
  bloc.add(LoadMarketDraft());

  try {
    final stato = await terminale;
    traccia.esce('stato', 'status=${stato.status.name}');
    return stato;
  } on TimeoutException {
    traccia.nota(
      'NESSUNO stato terminale entro ${_tettoTerminazione.inSeconds}s '
      '(status=${bloc.state.status.name})',
    );
    return null;
  }
}

void main() {
  group('FYP-CORE-B02 · traccia temporale del caricamento mercato', () {
    test(
      'percorso nominale: il caricamento raggiunge uno stato terminale',
      () async {
        final traccia = _Traccia();
        final stato = await _caricaEAttendi(
          traccia,
          _ServizioPilotato(traccia, catalogoDati: _catalogoGrande(40)),
        );
        // ignore: avoid_print
        print(traccia.rendi('nominale'));

        expect(stato, isNotNull);
        expect(stato!.status, MarketStatus.initial);
        expect(
          traccia.fasiUscite,
          containsAll(['roster', 'catalogo', 'completa']),
        );
      },
    );

    test(
      'ipotesi ESCLUSA · permission-denied produce uno stato di errore',
      () async {
        for (final fase in ['roster', 'catalogo', 'completa']) {
          final traccia = _Traccia();
          final stato = await _caricaEAttendi(
            traccia,
            _ServizioPilotato(
              traccia,
              roster: fase == 'roster'
                  ? _Comportamento.permissionDenied
                  : _Comportamento.ok,
              catalogo: fase == 'catalogo'
                  ? _Comportamento.permissionDenied
                  : _Comportamento.ok,
              completa: fase == 'completa'
                  ? _Comportamento.permissionDenied
                  : _Comportamento.ok,
            ),
          );
          // ignore: avoid_print
          print(traccia.rendi('permission-denied su $fase'));

          expect(
            stato?.status,
            MarketStatus.loadError,
            reason:
                'un permission-denied su $fase è intercettato dal try/catch e '
                'termina in errore: non può essere la causa del blocco',
          );
        }
      },
    );

    test(
      'ipotesi ESCLUSA · indice mancante produce uno stato di errore',
      () async {
        final traccia = _Traccia();
        final stato = await _caricaEAttendi(
          traccia,
          _ServizioPilotato(traccia, catalogo: _Comportamento.indiceMancante),
        );
        // ignore: avoid_print
        print(traccia.rendi('failed-precondition (indice) su catalogo'));

        expect(stato?.status, MarketStatus.loadError);
      },
    );

    test(
      'ipotesi ESCLUSA · errore di mapping produce uno stato di errore',
      () async {
        final traccia = _Traccia();
        final stato = await _caricaEAttendi(
          traccia,
          _ServizioPilotato(traccia, roster: _Comportamento.mappingRotto),
        );
        // ignore: avoid_print
        print(traccia.rendi('TypeError di mapping su roster'));

        expect(stato?.status, MarketStatus.loadError);
      },
    );

    test(
      'ipotesi ESCLUSA · utente non autenticato produce uno stato di errore',
      () async {
        final traccia = _Traccia();
        final stato = await _caricaEAttendi(
          traccia,
          _ServizioPilotato(traccia),
          auth: _FakeAuthService(),
        );
        // ignore: avoid_print
        print(traccia.rendi('currentUser == null'));

        expect(stato?.status, MarketStatus.loadError);
        expect(
          traccia.fasiEntrate.contains('roster'),
          isFalse,
          reason: 'si ferma prima di toccare Firestore',
        );
      },
    );

    test(
      'ipotesi ESCLUSA · catalogo grande e rosa vuota terminano comunque',
      () async {
        final traccia = _Traccia();
        final stato = await _caricaEAttendi(
          traccia,
          _ServizioPilotato(traccia, catalogoDati: _catalogoGrande(1400)),
        );
        // ignore: avoid_print
        print(traccia.rendi('catalogo 1400 giocatori, rosa vuota'));

        expect(stato, isNotNull);
        expect(stato!.allPlayers, hasLength(1400));
        // La costruzione dello stato (incluso minRequiredBudget) è sincrona e
        // finita: nessun ciclo, nessuna attesa.
        expect(stato.minRequiredBudget, greaterThan(0));
        expect(stato.draft, const MarketDraft());
      },
    );

    test(
      'causa CONFERMATA · solo una Future pendente non termina da sola',
      () async {
        for (final fase in ['roster', 'catalogo', 'completa']) {
          final traccia = _Traccia();
          final stato = await _caricaEAttendi(
            traccia,
            _ServizioPilotato(
              traccia,
              roster: fase == 'roster'
                  ? _Comportamento.nonCompleta
                  : _Comportamento.ok,
              catalogo: fase == 'catalogo'
                  ? _Comportamento.nonCompleta
                  : _Comportamento.ok,
              completa: fase == 'completa'
                  ? _Comportamento.nonCompleta
                  : _Comportamento.ok,
            ),
            // Tetto messo fuori portata di proposito: mostra il percorso di
            // caricamento SENZA la sua rete di sicurezza, cioè la causa nuda.
            loadTimeout: const Duration(minutes: 10),
          );
          // ignore: avoid_print
          print(traccia.rendi('Future pendente su $fase, senza tetto'));

          expect(
            stato,
            isNull,
            reason:
                'con $fase pendente il caricamento non raggiunge da sé nessuno '
                'stato terminale: il try/catch non intercetta una Future che '
                'non completa',
          );
          expect(
            traccia.fasiUscite.contains(fase),
            isFalse,
            reason: 'la fase $fase non esce mai',
          );
        }
      },
    );

    test(
      'rete di sicurezza · il tetto fa terminare comunque il caricamento',
      () async {
        final traccia = _Traccia();
        final stato = await _caricaEAttendi(
          traccia,
          _ServizioPilotato(traccia, catalogo: _Comportamento.nonCompleta),
          loadTimeout: const Duration(milliseconds: 200),
        );
        // ignore: avoid_print
        print(traccia.rendi('Future pendente su catalogo, con tetto 200ms'));

        expect(stato?.status, MarketStatus.loadError);
        expect(stato?.errorMessage, isNotNull);
        expect(
          traccia.fasiUscite.contains('catalogo'),
          isFalse,
          reason:
              'la lettura è ancora appesa: a terminare è il CARICAMENTO, non '
              'la lettura — ed è esattamente la garanzia che serviva',
        );
      },
    );
  });
}
