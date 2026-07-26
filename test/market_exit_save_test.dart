import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/services/auth_service.dart';
import 'package:fyp/core/services/market_service.dart';
import 'package:fyp/features/market/bloc/market_bloc.dart';
import 'package:fyp/features/market/bloc/market_event.dart';
import 'package:fyp/features/market/bloc/market_state.dart';
import 'package:fyp/features/market/market_page.dart';
import 'package:fyp/features/market/models/market_draft.dart';
import 'package:fyp/features/market/services/market_closed_notice_service.dart';

/// FUN-02 — "Salva ed esci" navigava senza attendere l'esito della callable.
///
/// Il pulsante faceva `context.read<MarketBloc>().add(SaveDraft())` e subito
/// `Navigator.pop(true)` nello STESSO frame; il chiamante poi faceva
/// `context.go('/home')`, distruggendo il BlocProvider creato dalla rotta
/// /market mentre la callable era ancora in volo.
///
/// Se la callable falliva (offline, timeout 20s, validazione server), il
/// `catch` del bloc emetteva MarketStatus.error su un bloc gia' chiuso, in
/// una rotta gia' smontata: lo snackbar non compariva mai. L'utente vedeva
/// il dialogo chiudersi e atterrava sulla Home convinto di aver salvato.
/// Perdita dati silenziosa.
void main() {
  // Le card giocatore risolvono un avatar di rete. In ambiente di test ogni
  // richiesta HTTP torna 400 e l'eccezione dell'image resource farebbe
  // fallire prove che non c'entrano nulla con la rete.
  setUpAll(() => HttpOverrides.global = _NoNetworkImages());
  tearDownAll(() => HttpOverrides.global = null);

  testWidgets('FUN-02: se il salvataggio fallisce NON si esce dal Mercato', (
    tester,
  ) async {
    final harness = await _mostraMercatoSporco(
      tester,
      erroreSalvataggio: Exception('rete non disponibile'),
    );

    await _tornaIndietro(tester);
    await tester.tap(find.text('Salva ed esci'));
    await tester.pump();
    await _pumpFinche(
      tester,
      () => harness.bloc.state.status == MarketStatus.error,
      motivo: 'il bloc non ha registrato il fallimento',
    );

    // Il tentativo di salvataggio c'e' stato...
    expect(harness.service.tentativi, 1);
    // ...ma l'uscita NON deve essere avvenuta: la bozza e' ancora in RAM e
    // l'utente deve poter riprovare.
    expect(
      harness.uscito,
      isFalse,
      reason: 'con il salvataggio fallito l\'utente non deve uscire',
    );
  });

  testWidgets('FUN-02: si esce solo dopo la conferma del server', (
    tester,
  ) async {
    final harness = await _mostraMercatoSporco(tester);

    await _tornaIndietro(tester);
    await tester.tap(find.text('Salva ed esci'));
    await tester.pump();
    await _pumpFinche(
      tester,
      () => harness.uscito,
      motivo: 'con il salvataggio riuscito l\'utente deve uscire',
    );

    expect(harness.service.tentativi, 1);
    expect(harness.uscito, isTrue);
  });

  testWidgets('"Esci senza salvare" non tenta alcun salvataggio', (
    tester,
  ) async {
    final harness = await _mostraMercatoSporco(tester);

    await _tornaIndietro(tester);
    await tester.tap(find.text('Esci senza salvare'));
    await _pumpFinche(tester, () => harness.uscito);

    expect(harness.service.tentativi, 0);
    expect(harness.uscito, isTrue);
  });

  testWidgets('"Annulla" resta sul Mercato senza salvare', (tester) async {
    final harness = await _mostraMercatoSporco(tester);

    await _tornaIndietro(tester);
    await tester.tap(find.text('Annulla'));
    await tester.pumpAndSettle();

    expect(harness.service.tentativi, 0);
    expect(harness.uscito, isFalse);
  });
}

// --- harness ---

/// Restituisce sempre un PNG 1x1 trasparente invece di uscire in rete.
class _NoNetworkImages extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _FakeHttpClient();
}

const _pngTrasparente = <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, //
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
];

class _FakeHttpClient implements HttpClient {
  // NetworkImage imposta questi campi sul client prima di usarlo: devono
  // esistere davvero, noSuchMethod non copre i setter.
  @override
  bool autoUncompress = true;

  @override
  Duration? connectionTimeout;

  @override
  Duration idleTimeout = const Duration(seconds: 15);

  @override
  int? maxConnectionsPerHost;

  @override
  String? userAgent;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _FakeHttpRequest();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpRequest implements HttpClientRequest {
  @override
  final HttpHeaders headers = _FakeHttpHeaders();

  @override
  Future<HttpClientResponse> close() async => _FakeHttpResponse();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpResponse implements HttpClientResponse {
  @override
  int get statusCode => HttpStatus.ok;

  @override
  int get contentLength => _pngTrasparente.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.value(_pngTrasparente).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpHeaders implements HttpHeaders {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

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
  _FakeMarketService({this.errore, this.catalog = const []});

  final Object? errore;
  final List<PlayerModel> catalog;
  int tentativi = 0;

  @override
  Future<List<PlayerModel>> getUserRoster(String uid) async => const [];

  @override
  Future<List<PlayerModel>> getAllActivePlayers() async => catalog;

  @override
  Future<bool> isRosterCompleted(String uid) async => false;

  @override
  Future<void> saveUserDraft(
    String uid,
    MarketDraft draft,
    bool isComplete,
  ) async {
    tentativi++;
    // Latenza reale: e' la finestra in cui il vecchio codice navigava via.
    await Future<void>.delayed(const Duration(milliseconds: 20));
    if (errore != null) throw errore!;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeNoticeStore implements MarketClosedNoticeStore {
  @override
  Future<bool> claim(String uid) async => false;
}

final _giocatore = PlayerModel(
  id: 'cat-1-0',
  nome: 'Giocatore Uno',
  categoria: 1,
  rank: 1,
  prezzo: 10,
  punteggioMedio: 6,
  sesso: 'M',
  dataNascita: DateTime(2000),
  // Un avatarUrl vuoto verrebbe risolto come URI file:// relativo alla
  // working directory e sfuggirebbe a HttpOverrides. Un URL http vero viene
  // intercettato e servito dal PNG finto.
  avatarUrl: 'https://example.invalid/avatar.png',
);

class _HarnessBox {
  _HarnessBox(this.bloc, this.service);

  final MarketBloc bloc;
  final _FakeMarketService service;
  bool uscito = false;
}

Future<_HarnessBox> _mostraMercatoSporco(
  WidgetTester tester, {
  Object? erroreSalvataggio,
}) async {
  final service = _FakeMarketService(
    errore: erroreSalvataggio,
    catalog: [_giocatore],
  );
  final bloc = MarketBloc(
    marketService: service,
    authService: _FakeAuthService(),
  )..add(LoadMarketDraft());
  addTearDown(bloc.close);

  final box = _HarnessBox(bloc, service);

  await tester.pumpWidget(
    AuthServiceScope(
      service: _FakeAuthService(),
      child: MaterialApp(
        home: BlocProvider.value(
          value: bloc,
          child: MarketPage(
            marketInfoStream: Stream.value((
              aperto: true,
              chiusuraAt: null,
              riaperturaTesto: null,
              riaperturaSessione: null,
            )),
            closedNoticeStore: _FakeNoticeStore(),
            // Il test non ha un GoRouter: iniettare l'uscita rende
            // osservabile CHE si esce, che e' il punto del difetto.
            onExit: () => box.uscito = true,
          ),
        ),
      ),
    ),
  );

  await _pumpFinche(
    tester,
    () => bloc.state.status != MarketStatus.loading,
    motivo: 'il caricamento del MarketBloc non è terminato',
  );

  // Rende la bozza "sporca" restando FUORI dalla modalità modifica: è la
  // condizione in cui il tasto indietro mostra l'avviso di uscita.
  bloc.add(AddPlayer(_giocatore));
  await _pumpFinche(tester, () => bloc.state.isDirty);
  await tester.pump();

  return box;
}

Future<void> _tornaIndietro(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

Future<void> _pumpFinche(
  WidgetTester tester,
  bool Function() condizione, {
  String motivo = 'condizione non raggiunta',
  int maxPump = 60,
}) async {
  for (var i = 0; i < maxPump; i++) {
    if (condizione()) return;
    await tester.pump(const Duration(milliseconds: 10));
  }
  expect(condizione(), isTrue, reason: motivo);
}
