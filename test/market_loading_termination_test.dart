// Regressione FYP-CORE-B02 / FYP-CORE-B02-FIX (issue #7 → #8).
//
// Causa dimostrata: `MarketBloc._onLoadMarketDraft` attende tre letture
// Firestore senza alcun tetto. Il `try/catch` intercetta le eccezioni ma non
// una Future che non completa mai: in quel caso lo stato resta `loading` per
// sempre e il mercato non raggiunge nessuno stato terminale.
//
// Contratto verificato qui: il caricamento del mercato termina SEMPRE, e
// quando termina male offre all'utente un'azione di recupero.
//
// Il test non nomina il tetto: fa scorrere il tempo finto ben oltre qualunque
// attesa ragionevole e chiede che il mercato sia arrivato da qualche parte.

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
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

/// Tempo finto fatto scorrere prima di dichiarare il caricamento non
/// terminante. Ampiamente oltre ogni attesa che abbia senso mostrare a un
/// utente, e oltre il tetto piu' lungo gia' presente nell'app (20s, la
/// callable di `MarketService`).
const _benOltreOgniAttesa = Duration(seconds: 60);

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

/// Servizio la cui lettura del catalogo resta PENDENTE finche' non la si
/// sblocca: riproduce la Future che non completa isolata in diagnosi.
class _ServizioSospeso implements MarketService {
  _ServizioSospeso({
    this.catalogo = const [],
    this.erroreSalvataggio,
    this.ritardoPerLettura = Duration.zero,
  });

  final List<PlayerModel> catalogo;
  final Object? erroreSalvataggio;

  /// Ritardo applicato a OGNI lettura: serve a distinguere un tetto
  /// sull'operazione intera da un tetto per singola chiamata.
  final Duration ritardoPerLettura;

  /// Quando diventa false le letture rispondono normalmente.
  bool sospeso = true;

  int letture = 0;

  /// Tenuti vivi perche' le Future pendenti non vengano raccolte.
  final _pendenti = <Completer<List<PlayerModel>>>[];

  /// Senza ritardo la lettura resta sincrona: un `Future.delayed(zero)`
  /// introdurrebbe un timer da far scorrere in tutti gli altri test.
  Future<void> _ritarda() async {
    if (ritardoPerLettura > Duration.zero) {
      await Future<void>.delayed(ritardoPerLettura);
    }
  }

  @override
  Future<List<PlayerModel>> getUserRoster(String uid) async {
    await _ritarda();
    return const [];
  }

  @override
  Future<List<PlayerModel>> getAllActivePlayers() async {
    letture++;
    await _ritarda();
    if (!sospeso) return catalogo;
    final completer = Completer<List<PlayerModel>>();
    _pendenti.add(completer); // mai completato: la Future resta appesa
    return completer.future;
  }

  @override
  Future<bool> isRosterCompleted(String uid) async {
    await _ritarda();
    return false;
  }

  @override
  Future<void> saveUserDraft(
    String uid,
    MarketDraft draft,
    bool isComplete,
  ) async {
    if (erroreSalvataggio != null) throw erroreSalvataggio!;
  }

  /// Sblocca le letture rimaste appese. Serve SOLO allo smontaggio: senza,
  /// `MarketBloc.close()` attende un handler che non finira' mai e il test
  /// non termina — la stessa causa che il test misura, vista dal teardown.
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

Future<MarketBloc> _montaMercato(
  WidgetTester tester,
  _ServizioSospeso servizio,
) async {
  final bloc = MarketBloc(
    marketService: servizio,
    authService: _FakeAuthService(),
  )..add(LoadMarketDraft());
  // La chiusura NON viene attesa di proposito: `Bloc.close()` attende gli
  // handler ancora in volo, e finché il caricamento resta appeso quell'attesa
  // non finisce mai — è la stessa causa misurata qui, vista dal teardown.
  // Attenderla renderebbe il test appeso invece che rosso.
  addTearDown(() {
    servizio.rilascia();
    unawaited(bloc.close());
  });

  await tester.pumpWidget(
    AuthServiceScope(
      service: _FakeAuthService(),
      child: MaterialApp(
        home: BlocProvider.value(
          value: bloc,
          child: MarketPage(
            marketInfoStream: Stream.value(_info(true)),
            closedNoticeStore: _FakeNoticeStore(),
          ),
        ),
      ),
    ),
  );
  return bloc;
}

void main() {
  group('il caricamento del mercato termina sempre', () {
    testWidgets(
      'una lettura che non risponde non lascia il mercato in loading',
      (tester) async {
        final bloc = await _montaMercato(tester, _ServizioSospeso());

        await tester.pump();
        expect(
          bloc.state.status,
          MarketStatus.loading,
          reason:
              'prima del tetto il mercato e\' legittimamente in caricamento',
        );

        await tester.pump(_benOltreOgniAttesa);
        await tester.pump();

        expect(
          bloc.state.status,
          isNot(MarketStatus.loading),
          reason:
              'il percorso di caricamento non ha alcun tetto: con una Future '
              'pendente lo stato resta loading indefinitamente',
        );
        expect(bloc.state.errorMessage, isNotNull);
      },
    );

    testWidgets(
      'una lettura che non risponde porta a un errore con azione di recupero',
      (tester) async {
        await _montaMercato(tester, _ServizioSospeso());

        await tester.pump();
        expect(find.byType(ErrorState), findsNothing);

        await tester.pump(_benOltreOgniAttesa);
        await tester.pump();

        expect(
          find.byType(ErrorState),
          findsOneWidget,
          reason: 'un caricamento fallito deve essere visibile all\'utente',
        );
        expect(
          find.widgetWithText(OutlinedButton, 'Riprova'),
          findsOneWidget,
          reason: 'lo stato di errore deve offrire un\'azione di recupero',
        );
        // Il messaggio è quello per l'utente, non `TimeoutException: ...`.
        expect(
          find.text(
            'Server non raggiungibile. Controlla la connessione e riprova.',
          ),
          findsOneWidget,
        );
        expect(find.textContaining('TimeoutException'), findsNothing);
        // E non c'è un mercato finto vuoto sotto: niente rosa, niente listino.
        expect(find.text('Mercato - Categoria 1'), findsNothing);
        expect(find.textContaining('Posto libero'), findsNothing);
        expect(find.text('BUDGET RESIDUO'), findsNothing);
      },
    );

    testWidgets('il tetto vale sull\'operazione intera, non su ogni lettura', (
      tester,
    ) async {
      // Tre letture da 600ms con tetto a 1s: nessuna singola lettura lo
      // supera, la somma sì. Con un tetto per chiamata questo caricamento
      // riuscirebbe; con il tetto sull'operazione deve fallire.
      final servizio = _ServizioSospeso(
        catalogo: [_giocatore(0)],
        ritardoPerLettura: const Duration(milliseconds: 600),
      )..sospeso = false;

      final bloc = MarketBloc(
        marketService: servizio,
        authService: _FakeAuthService(),
        loadTimeout: const Duration(seconds: 1),
      )..add(LoadMarketDraft());
      addTearDown(() => unawaited(bloc.close()));

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      expect(
        bloc.state.status,
        MarketStatus.loading,
        reason: 'a 900ms il tetto non è ancora scaduto',
      );

      await tester.pump(const Duration(milliseconds: 400));
      expect(
        bloc.state.status,
        MarketStatus.loadError,
        reason:
            'il tetto è sulla somma delle tre letture: 3×600ms > 1s. Se '
            'valesse per chiamata (600ms < 1s) questo caricamento passerebbe',
      );

      // Le letture scadute proseguono per conto loro: le si lascia finire,
      // altrimenti restano timer pendenti allo smontaggio.
      await tester.pump(const Duration(seconds: 2));
    });

    test(
      'chiudere il bloc durante il caricamento non produce emit tardivi',
      () async {
        // `Bloc.close()` cancella l'emitter e poi attende l'handler: con il
        // tetto quell'attesa è limitata, e l'emit del ramo TimeoutException
        // cade su un emitter cancellato, quindi è un no-op (non uno StateError
        // su bloc chiuso, che è il guasto già documentato in
        // market_exit_save_test.dart).
        final servizio = _ServizioSospeso();
        final bloc = MarketBloc(
          marketService: servizio,
          authService: _FakeAuthService(),
          loadTimeout: const Duration(milliseconds: 100),
        );
        final visti = <MarketStatus>[];
        final sub = bloc.stream.listen((s) => visti.add(s.status));

        bloc.add(LoadMarketDraft());
        while (bloc.state.status != MarketStatus.loading) {
          await Future<void>.delayed(Duration.zero);
        }

        await expectLater(
          bloc.close().timeout(const Duration(seconds: 2)),
          completes,
        );
        await sub.cancel();

        expect(visti, [
          MarketStatus.loading,
        ], reason: 'dopo la chiusura nessuno stato viene più emesso');
      },
    );

    test('con il caricamento terminato il bloc si chiude davvero', () async {
      // Conseguenza diretta della stessa causa: `Bloc.close()` attende gli
      // handler ancora in volo, quindi un caricamento appeso teneva in vita
      // anche il bloc — la rotta /market veniva lasciata, il bloc no.
      final servizio = _ServizioSospeso();
      final bloc = MarketBloc(
        marketService: servizio,
        authService: _FakeAuthService(),
        loadTimeout: const Duration(milliseconds: 100),
      )..add(LoadMarketDraft());

      await bloc.stream
          .firstWhere((s) => s.status != MarketStatus.loading)
          .timeout(const Duration(seconds: 2));

      await expectLater(
        bloc.close().timeout(const Duration(seconds: 2)),
        completes,
      );
    });

    testWidgets('il recupero ricarica davvero e mostra il contenuto', (
      tester,
    ) async {
      final servizio = _ServizioSospeso(
        catalogo: [for (var i = 0; i < 3; i++) _giocatore(i)],
      );
      final bloc = await _montaMercato(tester, servizio);

      await tester.pump(_benOltreOgniAttesa);
      await tester.pump();
      expect(find.byType(ErrorState), findsOneWidget);
      expect(servizio.letture, 1);

      // La rete torna: "Riprova" deve rifare il caricamento, non limitarsi a
      // nascondere il messaggio.
      servizio.sospeso = false;
      await tester.tap(find.widgetWithText(OutlinedButton, 'Riprova'));
      await tester.pump();
      await tester.pump();

      expect(servizio.letture, 2);
      expect(bloc.state.status, MarketStatus.initial);
      expect(bloc.state.allPlayers, hasLength(3));
      expect(find.byType(ErrorState), findsNothing);
      expect(find.text('Mercato - Categoria 1'), findsOneWidget);
    });

    testWidgets(
      'un salvataggio fallito resta uno snackbar e non copre la rosa',
      (tester) async {
        // Guardia contro la correzione sbagliata: lo schermo di errore vale per
        // il CARICAMENTO. Un salvataggio fallito non deve far sparire la rosa
        // che l'utente ha in mano.
        final servizio = _ServizioSospeso(
          catalogo: [_giocatore(0)],
          erroreSalvataggio: Exception('Salvataggio della rosa non riuscito.'),
        )..sospeso = false;

        final bloc = await _montaMercato(tester, servizio);
        await tester.pump();
        await tester.pump();
        expect(bloc.state.status, MarketStatus.initial);

        bloc.add(AddPlayer(_giocatore(0)));
        await tester.pump();
        bloc.add(SaveDraft());
        await tester.pump();
        await tester.pump();

        expect(bloc.state.status, MarketStatus.error);
        expect(
          find.byType(ErrorState),
          findsNothing,
          reason: 'la rosa in lavorazione resta a schermo',
        );
        expect(find.text('Mercato - Categoria 1'), findsOneWidget);
      },
    );
  });
}
