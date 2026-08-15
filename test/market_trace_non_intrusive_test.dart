// FYP-CORE-002 — il tracing e' OSSERVATIVO.
//
// La strumentazione non deve poter diventare una nuova causa di guasto del
// caricamento mercato. Il caso "tracing disattivato" era gia' coperto; qui si
// copre il caso "tracing attivo che FALLISCE" (sink non scrivibile, log
// chiuso, output rediretto), che e' l'unico modo in cui l'osservazione puo'
// entrare nel percorso di esecuzione.
//
// Perche' conta in questa repo: in `_onLoadMarketDraft` la prima chiamata di
// trace sta FUORI dal `try`. Un'eccezione li' esce dall'handler e lo stato
// resta `loading` — cioe' il tracing ricreerebbe esattamente il failure mode
// diagnosticato in FYP-CORE-B02.

import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/diagnostics/market_load_trace.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/services/auth_service.dart';
import 'package:fyp/core/services/market_service.dart';
import 'package:fyp/features/market/bloc/market_bloc.dart';
import 'package:fyp/features/market/bloc/market_event.dart';
import 'package:fyp/features/market/bloc/market_state.dart';
import 'package:fyp/features/market/models/market_draft.dart';

class _FakeUser implements User {
  @override
  String get uid => 'trace-safety-user';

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

class _WorkingMarketService implements MarketService {
  @override
  Future<List<PlayerModel>> getUserRoster(String uid) async => const [];

  @override
  Future<List<PlayerModel>> getAllActivePlayers() async => [_player];

  @override
  Future<bool> isRosterCompleted(String uid) async => false;

  @override
  Future<void> saveUserDraft(String uid, MarketDraft draft, bool isComplete) =>
      Future.value();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _player = PlayerModel(
  id: 'player-1',
  nome: 'Giocatore Uno',
  categoria: 1,
  rank: 1,
  prezzo: 10,
  punteggioMedio: 6,
  sesso: 'M',
  dataNascita: DateTime(2000),
  avatarUrl: '',
);

/// Sink che fallisce sempre: rappresenta un output di log non disponibile.
Never _sinkRotto(String _) => throw StateError('sink di trace non scrivibile');

MarketLoadTrace _traceConSinkRotto() => MarketLoadTrace.enabledForTest(
  runId: 'run-sink-rotto',
  nowMicros: () => 0,
  writeLine: _sinkRotto,
);

/// Avvia il caricamento e attende lo stato terminale.
///
/// La sottoscrizione e' aperta PRIMA dell'evento, e lo stato iniziale del bloc
/// e' gia' `initial`: aspettare "status != loading" sul solo `bloc.state`
/// tornerebbe subito, prima ancora che il caricamento parta.
Future<MarketState> _caricaEAttendi(MarketBloc bloc) async {
  final terminale = bloc.stream
      .firstWhere((s) => s.status != MarketStatus.loading)
      .timeout(const Duration(seconds: 2));
  bloc.add(LoadMarketDraft());
  return terminale;
}

void main() {
  group('il tracing non puo\' rompere il caricamento', () {
    test('un sink che fallisce non propaga da start/end/error/snapshot', () {
      final trace = _traceConSinkRotto();

      expect(() {
        final span = trace.start(
          MarketTracePhase.query,
          MarketTraceOperation.catalog,
        );
        span.end(athleteCount: 1400);
        final altro = trace.start(
          MarketTracePhase.query,
          MarketTraceOperation.userRoster,
        );
        altro.error(MarketTraceErrorCategory.unavailable);
        trace.snapshot(
          MarketTracePhase.bloc,
          MarketTraceOperation.blocTransition,
          state: MarketTraceState.loading,
        );
      }, returnsNormally);
    });

    test(
      'con il sink rotto il caricamento raggiunge comunque il contenuto',
      () async {
        final bloc = MarketBloc(
          marketService: _WorkingMarketService(),
          authService: _FakeAuthService(),
          trace: _traceConSinkRotto(),
        );
        addTearDown(bloc.close);

        final stato = await _caricaEAttendi(bloc);

        expect(
          stato.status,
          MarketStatus.initial,
          reason:
              'un guasto del tracing non deve alterare l\'esito del '
              'caricamento: l\'osservazione non partecipa al risultato',
        );
        expect(stato.allPlayers, hasLength(1));
      },
    );

    test('con il tracing disattivato il caricamento e\' identico', () async {
      final bloc = MarketBloc(
        marketService: _WorkingMarketService(),
        authService: _FakeAuthService(),
      );
      addTearDown(bloc.close);

      final stato = await _caricaEAttendi(bloc);

      expect(stato.status, MarketStatus.initial);
      expect(stato.allPlayers, hasLength(1));
    });
  });

  group('un caricamento reale non produce PII', () {
    test(
      'nessun identificativo di utente o giocatore finisce nei record',
      () async {
        final righe = <String>[];
        final bloc = MarketBloc(
          marketService: _ServizioIdentificante(),
          authService: _FakeAuthService(),
          trace: MarketLoadTrace.enabledForTest(
            runId: 'run-pii',
            nowMicros: () => 0,
            writeLine: righe.add,
          ),
        );
        addTearDown(bloc.close);

        final stato = await _caricaEAttendi(bloc);
        expect(stato.status, MarketStatus.initial);
        expect(
          righe,
          isNotEmpty,
          reason: 'il tracing deve aver prodotto record',
        );

        final tuttoIlTracciato = righe.join('\n');
        for (final vietato in const [
          'trace-safety-user', // uid Firebase
          'Rossana Identificabile', // nome del giocatore
          'rossana@example.com', // email
          'player-segreto-1', // id di un giocatore in rosa
          'squadra-identificante', // nome squadra
        ]) {
          expect(
            tuttoIlTracciato,
            isNot(contains(vietato)),
            reason: '"$vietato" non deve comparire in nessun record di trace',
          );
        }

        // Nessuna chiave fuori dallo schema chiuso: e' cio' che impedisce a un
        // campo libero di entrare in futuro.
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
        for (final riga in righe) {
          final record =
              jsonDecode(riga.substring('[market-trace] '.length))
                  as Map<String, dynamic>;
          expect(record.keys.every(chiaviAmmesse.contains), isTrue);
          // I conteggi sono numeri, non elenchi: la rosa non e' ricostruibile.
          expect(record['athleteCount'], anyOf(isNull, isA<int>()));
          expect(record['documentCount'], anyOf(isNull, isA<int>()));
        }
      },
    );
  });
}

/// Servizio che restituisce dati deliberatamente identificanti: se una di
/// queste stringhe raggiungesse la trace, il test la trova.
class _ServizioIdentificante implements MarketService {
  @override
  Future<List<PlayerModel>> getUserRoster(String uid) async => [
    PlayerModel(
      id: 'player-segreto-1',
      nome: 'Rossana Identificabile',
      categoria: 1,
      rank: 1,
      prezzo: 12,
      punteggioMedio: 7,
      sesso: 'F',
      dataNascita: DateTime(1999, 3, 4),
      avatarUrl: 'https://example.com/rossana@example.com.jpg',
    ),
  ];

  @override
  Future<List<PlayerModel>> getAllActivePlayers() async => [_player];

  @override
  Future<bool> isRosterCompleted(String uid) async => false;

  @override
  Future<void> saveUserDraft(String uid, MarketDraft draft, bool isComplete) =>
      Future.value();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
