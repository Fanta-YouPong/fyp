import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/diagnostics/market_load_trace.dart';
import 'market_event.dart';
import 'market_state.dart';
import '../models/market_draft.dart';
import '../../../core/models/player_model.dart';
import '../../../core/services/market_service.dart';
import '../../../core/services/auth_service.dart';

class MarketBloc extends Bloc<MarketEvent, MarketState> {
  final MarketService marketService;
  final AuthService authService;
  final MarketLoadTrace trace;

  /// Rosa completata PRIMA di entrare in modifica: serve ad "Annulla" per
  /// ripristinare lo stato originale.
  ///
  /// BLK-04: i salvataggi-bozza NON azzerano più `rosterCompletato` lato
  /// server. Una bozza su una rosa già confermata finisce in `rosterBozza`
  /// e la rosa attiva resta valida, quindi "Annulla" non deve più riparare
  /// uno stato corrotto: si limita a riconfermare la rosa originale, il che
  /// pulisce anche la bozza.
  MarketDraft? _rosaOriginale;

  /// Tetto all'INTERO caricamento del mercato.
  ///
  /// Le tre letture di [_onLoadMarketDraft] erano attese senza alcun limite.
  /// Il `try/catch` intercetta le eccezioni, non una Future che non completa:
  /// bastava che una lettura restasse pendente (sessione in refresh, socket
  /// che non si chiude) perché lo stato restasse `loading` per sempre — e
  /// perché `close()`, che attende gli handler ancora in volo, non terminasse
  /// più, lasciando il bloc appeso anche dopo l'uscita dalla rotta.
  /// Diagnosi FYP-CORE-B02.
  ///
  /// Copre la sequenza intera e non la singola lettura: la garanzia che serve
  /// è che il CARICAMENTO termini, non che termini ogni suo pezzo.
  static const kLoadTimeout = Duration(seconds: 15);

  /// Iniettabile nei test, come `AppPrefetch.budget` e
  /// `AuthNotifier.profileTimeout`.
  final Duration loadTimeout;

  MarketBloc({
    required this.marketService,
    required this.authService,
    this.loadTimeout = kLoadTimeout,
    MarketLoadTrace? trace,
  }) : trace = trace ?? MarketLoadTrace.disabled,
       super(
         MarketState(
           draft: const MarketDraft(),
           currentCategoryIndex: 0,
           status: MarketStatus.notLoaded,
         ),
       ) {
    on<LoadMarketDraft>(_onLoadMarketDraft);
    on<AddPlayer>(_onAddPlayer);
    on<RemovePlayer>(_onRemovePlayer);
    on<SaveDraft>(_onSaveDraft);
    on<ConfirmCategory>(_onConfirmCategory);
    on<ConfirmMarket>(_onConfirmMarket);
    on<EditMarket>(_onEditMarket);
    on<CancelEdit>(_onCancelEdit);
    on<PreviousCategory>((event, emit) {
      if (state.currentCategoryIndex > 0) {
        emit(
          state.copyWith(currentCategoryIndex: state.currentCategoryIndex - 1),
        );
      }
    });
  }

  Future<void> _onLoadMarketDraft(
    LoadMarketDraft event,
    Emitter<MarketState> emit,
  ) async {
    // Lo span del caricamento apre PRIMA di tutto e chiude su ogni uscita:
    // e' l'evento terminale della trace, uno solo per load (lo span si
    // autoprotegge dalla doppia chiusura).
    final loadSpan = trace.start(
      MarketTracePhase.bloc,
      MarketTraceOperation.loadMarketDraft,
    );
    trace.snapshot(
      MarketTracePhase.bloc,
      MarketTraceOperation.blocTransition,
      state: MarketTraceState.loading,
    );
    emit(state.copyWith(status: MarketStatus.loading));
    try {
      final user = authService.currentUser;
      if (user == null) throw Exception("Utente non autenticato");

      // Il tetto sta FUORI dalla sequenza osservata: gli span delle singole
      // letture restano dentro `_leggiMercato`, così il limite vale sulla
      // somma e non per chiamata (FYP-CORE-B02-FIX), mentre la timeline per
      // fase resta intera (FYP-CORE-002).
      final dati = await _leggiMercato(user.uid).timeout(loadTimeout);

      trace.snapshot(
        MarketTracePhase.bloc,
        MarketTraceOperation.blocTransition,
        state: dati.completata
            ? MarketTraceState.alreadyCompleted
            : MarketTraceState.initial,
      );
      emit(
        state.copyWith(
          draft: MarketDraft(players: dati.roster),
          allPlayers: dati.catalogo,
          // FIX: Usiamo 'alreadyCompleted' al caricamento iniziale se la rosa è completa
          status: dati.completata
              ? MarketStatus.alreadyCompleted
              : MarketStatus.initial,
          isDirty: false,
          isEditMode: false,
        ),
      );
      loadSpan.end(athleteCount: dati.catalogo.length);
    } on TimeoutException {
      // Stessa frase già usata da `rosterSaveErrorMessage` per un backend
      // irraggiungibile: all'utente il caso è lo stesso.
      _terminaInErroreDiCaricamento(
        emit,
        loadSpan,
        MarketTraceErrorCategory.timeout,
        'Server non raggiungibile. Controlla la connessione e riprova.',
      );
    } catch (e) {
      _terminaInErroreDiCaricamento(
        emit,
        loadSpan,
        _traceErrorCategory(e),
        e.toString(),
      );
    }
  }

  /// Unica uscita di errore del caricamento: emette lo stato recuperabile e
  /// chiude la trace con la categoria. Tenerla in un solo punto è ciò che
  /// garantisce "un solo evento terminale per load".
  void _terminaInErroreDiCaricamento(
    Emitter<MarketState> emit,
    MarketTraceSpan loadSpan,
    MarketTraceErrorCategory categoria,
    String messaggio,
  ) {
    trace.snapshot(
      MarketTracePhase.bloc,
      MarketTraceOperation.blocTransition,
      state: MarketTraceState.loadError,
    );
    emit(
      state.copyWith(status: MarketStatus.loadError, errorMessage: messaggio),
    );
    loadSpan.error(categoria);
  }

  /// Le tre letture del mercato come UNA operazione, così il tetto vale sulla
  /// somma. Restano sequenziali: `isRosterCompleted` e `getUserRoster` leggono
  /// lo stesso documento e il catalogo è servito dalla cache di sessione.
  Future<
    ({List<PlayerModel> roster, List<PlayerModel> catalogo, bool completata})
  >
  _leggiMercato(String uid) async {
    final rosterSpan = trace.start(
      MarketTracePhase.query,
      MarketTraceOperation.userRoster,
    );
    late final List<PlayerModel> roster;
    try {
      roster = await marketService.getUserRoster(uid);
      rosterSpan.end(athleteCount: roster.length);
    } catch (error) {
      rosterSpan.error(_traceErrorCategory(error));
      rethrow;
    }

    final catalogSpan = trace.start(
      MarketTracePhase.query,
      MarketTraceOperation.catalog,
    );
    late final List<PlayerModel> catalogo;
    try {
      catalogo = await marketService.getAllActivePlayers();
      catalogSpan.end(athleteCount: catalogo.length);
    } catch (error) {
      catalogSpan.error(_traceErrorCategory(error));
      rethrow;
    }

    final completedSpan = trace.start(
      MarketTracePhase.query,
      MarketTraceOperation.rosterCompleted,
    );
    late final bool completata;
    try {
      completata = await marketService.isRosterCompleted(uid);
      completedSpan.end();
    } catch (error) {
      completedSpan.error(_traceErrorCategory(error));
      rethrow;
    }

    return (roster: roster, catalogo: catalogo, completata: completata);
  }

  Future<void> _onAddPlayer(AddPlayer event, Emitter<MarketState> emit) async {
    final newPlayers = List<PlayerModel>.from(state.draft.players)
      ..add(event.player);
    emit(
      state.copyWith(
        draft: state.draft.copyWith(players: newPlayers),
        isDirty: true,
      ),
    );
  }

  Future<void> _onRemovePlayer(
    RemovePlayer event,
    Emitter<MarketState> emit,
  ) async {
    final newPlayers = List<PlayerModel>.from(state.draft.players)
      ..remove(event.player);
    emit(
      state.copyWith(
        draft: state.draft.copyWith(players: newPlayers),
        isDirty: true,
      ),
    );
  }

  Future<void> _onSaveDraft(SaveDraft event, Emitter<MarketState> emit) async {
    if (!state.isDirty) return;

    emit(state.copyWith(status: MarketStatus.loading));
    try {
      final user = authService.currentUser;
      if (user == null) throw Exception("Utente non autenticato");

      await marketService.saveUserDraft(user.uid, state.draft, false);

      emit(state.copyWith(status: MarketStatus.saved, isDirty: false));
    } catch (e) {
      emit(
        state.copyWith(status: MarketStatus.error, errorMessage: e.toString()),
      );
    }
  }

  Future<void> _onConfirmCategory(
    ConfirmCategory event,
    Emitter<MarketState> emit,
  ) async {
    emit(state.copyWith(status: MarketStatus.loading));
    try {
      final user = authService.currentUser;
      if (user == null) throw Exception("Utente non autenticato");

      if (state.isDirty) {
        await marketService.saveUserDraft(user.uid, state.draft, false);
      }

      if (state.currentCategoryIndex < 3) {
        emit(
          state.copyWith(
            currentCategoryIndex: state.currentCategoryIndex + 1,
            status: MarketStatus.initial,
            isDirty: false,
          ),
        );
      }
    } catch (e) {
      emit(
        state.copyWith(status: MarketStatus.error, errorMessage: e.toString()),
      );
    }
  }

  Future<void> _onConfirmMarket(
    ConfirmMarket event,
    Emitter<MarketState> emit,
  ) async {
    if (!state.draft.isRosterComplete) {
      emit(
        state.copyWith(
          status: MarketStatus.error,
          errorMessage: "Roster non valido",
        ),
      );
      return;
    }

    emit(state.copyWith(status: MarketStatus.loading));
    try {
      final user = authService.currentUser;
      if (user == null) throw Exception("Utente non autenticato");

      await marketService.saveUserDraft(user.uid, state.draft, true);

      emit(state.copyWith(status: MarketStatus.completed, isDirty: false));
    } catch (e) {
      emit(
        state.copyWith(status: MarketStatus.error, errorMessage: e.toString()),
      );
    }
  }

  /// Classifica un errore in una categoria CHIUSA. Il messaggio dell'eccezione
  /// non entra mai nella trace: solo il codice diventa un valore di enum.
  static MarketTraceErrorCategory _traceErrorCategory(Object error) {
    if (error is TimeoutException) return MarketTraceErrorCategory.timeout;
    if (error is! FirebaseException) return MarketTraceErrorCategory.unknown;

    return switch (error.code) {
      'unavailable' => MarketTraceErrorCategory.unavailable,
      'permission-denied' => MarketTraceErrorCategory.permissionDenied,
      'unauthenticated' => MarketTraceErrorCategory.unauthenticated,
      'cancelled' => MarketTraceErrorCategory.cancelled,
      'invalid-argument' => MarketTraceErrorCategory.invalidArgument,
      'deadline-exceeded' => MarketTraceErrorCategory.deadlineExceeded,
      'not-found' => MarketTraceErrorCategory.notFound,
      'already-exists' => MarketTraceErrorCategory.alreadyExists,
      'resource-exhausted' => MarketTraceErrorCategory.resourceExhausted,
      'failed-precondition' => MarketTraceErrorCategory.failedPrecondition,
      'aborted' => MarketTraceErrorCategory.aborted,
      'out-of-range' => MarketTraceErrorCategory.outOfRange,
      'unimplemented' => MarketTraceErrorCategory.unimplemented,
      'internal' => MarketTraceErrorCategory.internal,
      'data-loss' => MarketTraceErrorCategory.dataLoss,
      _ => MarketTraceErrorCategory.unknown,
    };
  }

  Future<void> _onEditMarket(
    EditMarket event,
    Emitter<MarketState> emit,
  ) async {
    // Snapshot della rosa CONFERMATA: il caricamento legge solo `roster`
    // (#85), quindi e' davvero la squadra in gara e «Annulla» puo' tornarci.
    _rosaOriginale = state.draft;

    // Una modifica salvata come bozza e mai confermata riprende da dove era
    // rimasta. Se la lettura fallisce si modifica la rosa confermata: la
    // bozza resta sul server e la prossima conferma la sostituisce.
    var draft = state.draft;
    final user = authService.currentUser;
    if (user != null) {
      try {
        final bozza = await marketService.getRosterBozza(user.uid);
        if (bozza.isNotEmpty) draft = MarketDraft(players: bozza);
      } catch (_) {}
    }

    emit(
      state.copyWith(
        draft: draft,
        status: MarketStatus.initial,
        currentCategoryIndex: 0,
        isDirty: false,
        isEditMode: true, // FLAG ATTIVATO: L'utente sta modificando
      ),
    );
  }

  /// Annulla la modifica: riconferma la rosa originale e torna al riepilogo.
  /// Nessuna delle modifiche viene mantenuta; la riconferma cancella anche
  /// `rosterBozza` lato server. `rosterCompletatoAt` NON viene risposto
  /// (BLK-04), quindi annullare una modifica non altera l'idoneità.
  Future<void> _onCancelEdit(
    CancelEdit event,
    Emitter<MarketState> emit,
  ) async {
    final original = _rosaOriginale;
    if (original == null) {
      emit(
        state.copyWith(
          status: MarketStatus.alreadyCompleted,
          isEditMode: false,
          isDirty: false,
        ),
      );
      return;
    }
    emit(state.copyWith(status: MarketStatus.loading));
    try {
      final user = authService.currentUser;
      if (user == null) throw Exception("Utente non autenticato");
      await marketService.saveUserDraft(user.uid, original, true);
      emit(
        state.copyWith(
          draft: original,
          status: MarketStatus.alreadyCompleted,
          isDirty: false,
          isEditMode: false,
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(status: MarketStatus.error, errorMessage: e.toString()),
      );
    }
  }
}
