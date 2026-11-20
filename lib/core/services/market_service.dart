import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import '../diagnostics/market_load_trace.dart';
import '../models/account_deletion_errors.dart';
import '../account_status/account_status.dart';
import '../app_mode/app_mode_errors.dart';
import '../../features/market/models/market_draft.dart';
import '../constants/backend.dart';
import '../models/player_model.dart';
import '../models/aperture_personali.dart';
import '../models/stato_beta.dart';
import 'aperture_personali_service.dart';
import 'players_query.dart';
import 'regole_sentinella.dart';
import 'sessione_sentinella.dart';
import 'season_service.dart';

/// Stato del mercato osservabile dal client.
///
/// I due testi hanno significato DIVERSO e non sono intercambiabili:
///
///   [riaperturaTesto]     etichetta di stato del mercato (in beta vale
///                         "Mercato beta aperto"/"chiuso"): NON descrive una
///                         riapertura e non va mai mostrata come tale;
///   [riaperturaSessione]  descrizione della prossima sessione di riapertura
///                         (es. "la sessione di riparazione di gennaio"),
///                         configurata in `config/market`. Se manca, la UI
///                         non deve inventare alcuna data.
typedef MarketInfo = ({
  bool aperto,
  DateTime? chiusuraAt,
  String? riaperturaTesto,
  String? riaperturaSessione,
});

/// Traduce l'errore di `saveRoster` in un messaggio per il giocatore. Puro e
/// testabile; simmetrico a `lineupSaveErrorMessage`.
String rosterSaveErrorMessage(String code, String? message, [Object? details]) {
  // Account sospeso/bannato: blocco personale, ha la precedenza su tutto.
  if (isUserBlockedDetails(details)) return kUserBlockedMessage;

  // Sospensione da modalità operativa (readOnly/manutenzione): ha la precedenza
  // sul motivo del validatore, che qui non è nemmeno stato raggiunto.
  if (isAppModeBlockDetails(details)) return kAppModeBlockMessage;

  // Cancellazione in corso (#61): il gioco e' sospeso perche' l'utente ha
  // chiesto di eliminare l'account. Sta QUI, accanto al blocco di
  // moderazione, perche' e' la stessa specie di rifiuto — personale e non
  // rimediabile ritentando — ma DOPO, perche' un account sospeso che ha anche
  // chiesto la cancellazione deve leggere della sospensione: e' quella che
  // gli impedisce di annullare.
  //
  // Il messaggio dice che si puo' annullare dal profilo. NON dice «contatta
  // l'assistenza»: sarebbe mandare l'utente a chiedere a un umano un gesto
  // che puo' fare da solo in due tocchi.
  if (accountDeletionErrorCode(details) ==
      AccountDeletionErrorCodes.deletionPending) {
    return accountDeletionErrorMessage(code, message, details);
  }

  if (code == 'deadline-exceeded' || code == 'unavailable') {
    return 'Server non raggiungibile. Controlla la connessione e riprova.';
  }
  // failed-precondition porta il motivo leggibile dal validatore server.
  return message ?? 'Salvataggio della rosa non riuscito. Riprova.';
}

class MarketService {
  MarketService({FirebaseFirestore? firestore, MarketLoadTrace? trace})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _trace = trace ?? MarketLoadTrace.disabled;

  final FirebaseFirestore _firestore;
  final MarketLoadTrace _trace;

  /// Timeout esplicito sulle callable: senza, un backend irraggiungibile
  /// lascia la UI in attesa fino a ~70s (percepito come blocco infinito).
  static const _callableTimeout = Duration(seconds: 20);

  // Salvataggio SERVER-AUTHORITATIVE: la callable valida budget/limiti e
  // scrive lei roster/budgetResiduo/rosterCompletato (le rules vietano la
  // scrittura diretta dal client). [uid] resta in firma per compatibilità:
  // il server usa l'utente autenticato.
  Future<void> saveUserDraft(
    String uid,
    MarketDraft draft,
    bool isComplete,
  ) async {
    final playerIds = draft.players.map((p) => p.id).toList();
    // Sessione già nota come scaduta: si ferma qui. Lasciar partire una
    // chiamata che sappiamo fallirà regala all'utente un'attesa e poi un
    // errore generico, invece di dirgli subito cosa fare.
    SessioneSentinella.istanza.assicuraSessioneValida();
    try {
      final res = await FirebaseFunctions.instanceFor(region: kFunctionsRegion)
          .httpsCallable(
            'saveRoster',
            options: HttpsCallableOptions(timeout: _callableTimeout),
          )
          .call<Map<String, dynamic>>({
            'playerIds': playerIds,
            'confirm': isComplete,
          });
      // X-03: il server allega la firma delle regole che ha applicato. La
      // risposta veniva scartata: questo controllo non costa una chiamata in
      // più, usa quella che c'è già.
      RegoleSentinella.istanza.registra(res.data['regoleFirma']);
      SessioneSentinella.istanza.registraSuccesso();
    } on FirebaseFunctionsException catch (e) {
      SessioneSentinella.istanza.registraCodice(e.code);
      throw Exception(rosterSaveErrorMessage(e.code, e.message, e.details));
    }
  }

  // Recupera il roster attuale per la modalità "Modifica"
  Future<List<PlayerModel>> getUserRoster(String uid) async {
    final userDoc = await _getUserDocument(uid);
    if (!userDoc.exists) return [];

    // BLK-04: modificando una rosa GIA' confermata il server non tocca piu'
    // `roster`, ma salva la modifica in corso in `rosterBozza`. Qui si legge
    // SOLO `roster`, cioe' la rosa in gara. Restituire la bozza quando
    // esisteva (#85) faceva mostrare nel riepilogo una squadra mai
    // confermata, e «Annulla» la riconfermava credendola l'originale. La
    // modifica in corso si riprende da [getRosterBozza], quando l'utente
    // rientra in modifica.
    final selectionSpan = _trace.start(
      MarketTracePhase.mapping,
      MarketTraceOperation.rosterIdSelection,
    );
    late final List<String> rosterIds;
    try {
      final data = userDoc.data();
      rosterIds = List<String>.from(data?['roster'] ?? const []);
      selectionSpan.end(athleteCount: rosterIds.length);
    } catch (_) {
      selectionSpan.error(MarketTraceErrorCategory.unknown);
      rethrow;
    }
    // Lettura mirata per id (no scansione dell'intera collection players).
    return fetchPlayersByIds(_firestore, rosterIds, trace: _trace);
  }

  /// La modifica in corso su una rosa gia' confermata (`rosterBozza`), vuota
  /// se non ce n'e'. Serve solo a riprendere la modifica: la rosa in gara e'
  /// quella di [getUserRoster].
  Future<List<PlayerModel>> getRosterBozza(String uid) async {
    final userDoc = await _getUserDocument(uid);
    if (!userDoc.exists) return [];
    final bozzaIds = List<String>.from(
      userDoc.data()?['rosterBozza'] ?? const [],
    );
    return fetchPlayersByIds(_firestore, bozzaIds, trace: _trace);
  }

  // Cache di sessione del catalogo: il mercato lo richiede a ogni apertura ma
  // il listino cambia di rado (import admin). Evita full-scan ripetuti
  // (con ~1400 giocatori = tempo e letture Firestore sprecate).
  static List<PlayerModel>? _catalogCache;
  static DateTime? _catalogCacheAt;
  static const _catalogTtl = Duration(minutes: 5);

  @visibleForTesting
  static void resetCatalogCacheForTest() {
    _catalogCache = null;
    _catalogCacheAt = null;
  }

  // Recupera tutti i giocatori attivi (catalogo completo necessario al mercato)
  Future<List<PlayerModel>> getAllActivePlayers() async {
    final cachedAt = _catalogCacheAt;
    if (_catalogCache != null &&
        cachedAt != null &&
        DateTime.now().difference(cachedAt) < _catalogTtl) {
      _trace.snapshot(
        MarketTracePhase.query,
        MarketTraceOperation.catalog,
        athleteCount: _catalogCache!.length,
        temperature: MarketTraceTemperature.warm,
      );
      return _catalogCache!;
    }
    final querySpan = _trace.start(
      MarketTracePhase.query,
      MarketTraceOperation.firestoreCatalog,
    );
    final playerDocs = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
    var source = MarketTraceSource.cache;
    try {
      // The full query can stall on mobile networks when Firestore returns
      // the whole ~1,400-player catalog in one response. Categories are
      // indexed independently, so load them concurrently in bounded pages.
      // This keeps responses small without a new backend index or dependency.
      const pageSize = 200;
      final categoryPages = await Future.wait([
        for (var category = 1; category <= 4; category++)
          _readPlayersInCategory(category, pageSize),
      ]);
      for (final pages in categoryPages) {
        playerDocs.addAll(pages.docs);
        if (pages.source == MarketTraceSource.server) {
          source = MarketTraceSource.server;
        }
      }
      querySpan.end(
        documentCount: playerDocs.length,
        temperature: MarketTraceTemperature.cold,
        source: source,
      );
    } catch (_) {
      querySpan.error(MarketTraceErrorCategory.unknown);
      rethrow;
    }
    _trace.snapshot(
      MarketTracePhase.indices,
      MarketTraceOperation.firestoreCatalog,
      state: MarketTraceState.notExposedByClientSdk,
    );
    final mappingSpan = _trace.start(
      MarketTracePhase.mapping,
      MarketTraceOperation.catalogDeserialization,
    );
    late final List<PlayerModel> players;
    try {
      players = playerDocs.map(PlayerModel.fromFirestore).toList();
      mappingSpan.end(
        athleteCount: players.length,
        temperature: MarketTraceTemperature.cold,
      );
    } catch (_) {
      mappingSpan.error(MarketTraceErrorCategory.unknown);
      rethrow;
    }
    _catalogCache = players;
    _catalogCacheAt = DateTime.now();
    return players;
  }

  Future<
    ({
      List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
      MarketTraceSource source,
    })
  >
  _readPlayersInCategory(int category, int pageSize) async {
    final docs = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
    var source = MarketTraceSource.cache;
    DocumentSnapshot<Map<String, dynamic>>? cursor;
    while (true) {
      Query<Map<String, dynamic>> query = _firestore
          .collection('players')
          .where('categoria', isEqualTo: category)
          .where('isActive', isEqualTo: true)
          .orderBy(FieldPath.documentId);
      if (cursor != null) query = query.startAfterDocument(cursor);

      // Il budget minimo richiede tutte le categorie. Una cache locale
      // parziale, per esempio dopo un primo accesso offline, non dimostra
      // che l'ultima pagina sia stata raggiunta.
      final page = await query
          .limit(pageSize)
          .get(const GetOptions(source: Source.server));
      docs.addAll(page.docs);
      final pageSource = _snapshotSource(page.metadata);
      if (pageSource == MarketTraceSource.server) {
        source = MarketTraceSource.server;
      }
      _trace.snapshot(
        MarketTracePhase.query,
        MarketTraceOperation.firestoreCatalog,
        documentCount: page.docs.length,
        temperature: MarketTraceTemperature.cold,
        source: pageSource,
      );
      if (page.docs.length < pageSize) break;
      cursor = page.docs.last;
    }
    return (docs: docs, source: source);
  }

  // STREAM PER STATO MERCATO
  // Ascolta in tempo reale se l'admin ha aperto o chiuso il mercato.
  // Specchia il DOPPIO enforcement del server (flag + scadenza unica
  // `chiusuraAt`): se la scadenza è passata il mercato è chiuso anche se
  // il tick dell'orchestratore non ha ancora commutato il flag.
  Stream<bool> get isMercatoApertoStream =>
      marketInfoStream.map((info) => info.aperto);

  /// Stato completo del mercato: flag effettivo, scadenza unica e i due testi
  /// configurabili (vedi [MarketInfo]). Nessuna data è hardcodata nel client.
  ///
  /// Combina DUE fonti, perché il server fa lo stesso:
  ///
  ///   `config/market`    flag e scadenza unica (la regola ordinaria);
  ///   `config/statoBeta` l'eventuale override manuale di un amministratore.
  ///
  /// Prima leggeva solo la prima. Un `forcedClosed` dal pannello NON tocca
  /// `isMercatoAperto`: l'app continuava a mostrare "Modifica rosa", l'utente
  /// componeva la rosa e il salvataggio veniva rifiutato dal server. Al
  /// contrario, un `forcedOpen` su un mercato scaduto nascondeva il comando
  /// mentre il server lo avrebbe accettato.
  ///
  /// Resta una PROIEZIONE: il permesso vero lo concede `saveRoster`, che
  /// ricalcola dalle fonti autorevoli. Serve a non promettere all'utente
  /// un'azione che verrà rifiutata.
  Stream<MarketInfo> get marketInfoStream {
    final beta = _beta ?? SeasonService().statoBetaStream;
    return _combina(
      _firestore.collection('config').doc('market').snapshots(),
      beta,
      // Terza fonte: le aperture per utente (eccezione personale o apertura
      // ristretta), come le applica `saveRoster`.
      AperturePersonaliService().stream,
    );
  }

  /// Stream dei controlli beta, iniettabile nei test.
  Stream<StatoBeta>? get _beta => statoBetaStreamOverride;

  /// Sostituibile nei test: senza, servirebbe Firebase inizializzato.
  static Stream<StatoBeta>? statoBetaStreamOverride;

  Stream<MarketInfo> _combina(
    Stream<DocumentSnapshot<Map<String, dynamic>>> mercato,
    Stream<StatoBeta> beta,
    Stream<AperturePersonali> aperture,
  ) {
    final controller = StreamController<MarketInfo>();
    Map<String, dynamic>? datiMercato;
    var statoBeta = StatoBeta.assente;
    var personali = AperturePersonali.assente;
    var mercatoRicevuto = false;

    void emetti() {
      // Finché non è arrivato `config/market` non si sa nulla: dire "aperto"
      // sarebbe una promessa non verificata.
      if (!mercatoRicevuto) return;
      controller.add(
        _calcola(datiMercato, statoBeta, DateTime.now(), personali),
      );
    }

    late final StreamSubscription<DocumentSnapshot<Map<String, dynamic>>> subM;
    late final StreamSubscription<StatoBeta> subB;
    late final StreamSubscription<AperturePersonali> subA;

    controller.onListen = () {
      subM = mercato.listen((s) {
        datiMercato = s.data();
        mercatoRicevuto = true;
        emetti();
      }, onError: controller.addError);
      // La proiezione è informativa: se manca si prosegue con la sola regola
      // ordinaria, che è il comportamento di prima.
      subB = beta.listen(
        (s) {
          statoBeta = s;
          emetti();
        },
        onError: (_) {
          statoBeta = StatoBeta.assente;
          emetti();
        },
      );
      // Anche le aperture per utente sono informative.
      subA = aperture.listen(
        (a) {
          personali = a;
          emetti();
        },
        onError: (_) {
          personali = AperturePersonali.assente;
          emetti();
        },
      );
    };
    controller.onCancel = () async {
      await subM.cancel();
      await subB.cancel();
      await subA.cancel();
    };
    return controller.stream;
  }

  /// Regola PURA: override valido → logica ordinaria → chiuso.
  static MarketInfo _calcola(
    Map<String, dynamic>? data,
    StatoBeta beta,
    DateTime ora, [
    AperturePersonali personali = AperturePersonali.assente,
  ]) {
    final chiusura = data?['chiusuraAt'] is Timestamp
        ? (data!['chiusuraAt'] as Timestamp).toDate()
        : null;
    final riapertura = data?['riaperturaTesto'] as String?;
    final sessione = data?['riaperturaSessione'] as String?;

    final modo = !beta.disponibile || beta.scaduto(ora)
        ? BetaMode.automatic
        : beta.marketMode;

    final bool aperto;
    if (modo == BetaMode.forcedOpen) {
      aperto = true;
    } else if (modo == BetaMode.forcedClosed) {
      aperto = false;
    } else {
      final flag = data?['isMercatoAperto'] == true;
      aperto = flag && (chiusura == null || ora.isBefore(chiusura));
    }

    // Le aperture per utente vengono DOPO la regola generale, come in
    // `saveRoster`: eccezione personale → aperto; ristretto e non ammesso →
    // chiuso.
    final perUtente = personali.mercatoPerUtente(
      aperto,
      // Con un'apertura forzata la scadenza ordinaria non vale più: mostrarla
      // farebbe apparire un conto alla rovescia che non scade nulla.
      modo == BetaMode.forcedOpen ? null : chiusura,
      ora,
    );
    return (
      aperto: perUtente.aperto,
      chiusuraAt: perUtente.chiusuraAt,
      riaperturaTesto: riapertura,
      riaperturaSessione: sessione,
    );
  }

  /// Esposta per i test: la stessa regola, senza stream.
  @visibleForTesting
  static MarketInfo statoMercato(
    Map<String, dynamic>? market,
    StatoBeta beta,
    DateTime ora, [
    AperturePersonali personali = AperturePersonali.assente,
  ]) => _calcola(market, beta, ora, personali);

  // Controlla se l'utente ha già completato la rosa in precedenza
  Future<bool> isRosterCompleted(String uid) async {
    final userDoc = await _getUserDocument(uid);
    final mappingSpan = _trace.start(
      MarketTracePhase.mapping,
      MarketTraceOperation.rosterCompletedMapping,
    );
    try {
      final completed = userDoc.exists
          ? (userDoc.data()?['rosterCompletato'] ?? false)
          : false;
      mappingSpan.end(documentCount: userDoc.exists ? 1 : 0);
      return completed;
    } catch (_) {
      mappingSpan.error(MarketTraceErrorCategory.unknown);
      rethrow;
    }
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> _getUserDocument(
    String uid,
  ) async {
    final querySpan = _trace.start(
      MarketTracePhase.query,
      MarketTraceOperation.firestoreUser,
    );
    late final DocumentSnapshot<Map<String, dynamic>> userDoc;
    try {
      userDoc = await _firestore.collection('users').doc(uid).get();
      querySpan.end(
        documentCount: userDoc.exists ? 1 : 0,
        source: _snapshotSource(userDoc.metadata),
      );
    } catch (_) {
      querySpan.error(MarketTraceErrorCategory.unknown);
      rethrow;
    }
    _trace.snapshot(
      MarketTracePhase.indices,
      MarketTraceOperation.firestoreUser,
      state: MarketTraceState.notExposedByClientSdk,
    );
    return userDoc;
  }
}

MarketTraceSource _snapshotSource(SnapshotMetadata metadata) =>
    metadata.isFromCache ? MarketTraceSource.cache : MarketTraceSource.server;
