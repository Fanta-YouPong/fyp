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

  MarketBloc({
    required this.marketService,
    required this.authService,
    MarketLoadTrace? trace,
  }) : trace = trace ?? MarketLoadTrace.disabled,
       super(MarketState(draft: const MarketDraft(), currentCategoryIndex: 0)) {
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

      final rosterSpan = trace.start(
        MarketTracePhase.query,
        MarketTraceOperation.userRoster,
      );
      late final List<PlayerModel> existingPlayers;
      try {
        existingPlayers = await marketService.getUserRoster(user.uid);
        rosterSpan.end(athleteCount: existingPlayers.length);
      } catch (error) {
        rosterSpan.error(_traceErrorCategory(error));
        rethrow;
      }

      final catalogSpan = trace.start(
        MarketTracePhase.query,
        MarketTraceOperation.catalog,
      );
      late final List<PlayerModel> allPlayers;
      try {
        allPlayers = await marketService.getAllActivePlayers();
        catalogSpan.end(athleteCount: allPlayers.length);
      } catch (error) {
        catalogSpan.error(_traceErrorCategory(error));
        rethrow;
      }

      final completedSpan = trace.start(
        MarketTracePhase.query,
        MarketTraceOperation.rosterCompleted,
      );
      late final bool isCompleted;
      try {
        isCompleted = await marketService.isRosterCompleted(user.uid);
        completedSpan.end();
      } catch (error) {
        completedSpan.error(_traceErrorCategory(error));
        rethrow;
      }

      final status = isCompleted
          ? MarketStatus.alreadyCompleted
          : MarketStatus.initial;
      trace.snapshot(
        MarketTracePhase.bloc,
        MarketTraceOperation.blocTransition,
        state: isCompleted
            ? MarketTraceState.alreadyCompleted
            : MarketTraceState.initial,
      );

      emit(
        state.copyWith(
          draft: MarketDraft(players: existingPlayers),
          allPlayers: allPlayers,
          // FIX: Usiamo 'alreadyCompleted' al caricamento iniziale se la rosa è completa
          status: status,
          isDirty: false,
          isEditMode: false,
        ),
      );
      loadSpan.end();
    } catch (e) {
      trace.snapshot(
        MarketTracePhase.bloc,
        MarketTraceOperation.blocTransition,
        state: MarketTraceState.error,
      );
      emit(
        state.copyWith(status: MarketStatus.error, errorMessage: e.toString()),
      );
      loadSpan.error(_traceErrorCategory(e));
    }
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

  void _onEditMarket(EditMarket event, Emitter<MarketState> emit) {
    _rosaOriginale = state.draft; // snapshot della rosa completata
    emit(
      state.copyWith(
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

MarketTraceErrorCategory _traceErrorCategory(Object error) {
  if (error is! FirebaseException) return MarketTraceErrorCategory.unknown;

  switch (error.code) {
    case 'unavailable':
      return MarketTraceErrorCategory.unavailable;
    case 'permission-denied':
      return MarketTraceErrorCategory.permissionDenied;
    case 'unauthenticated':
      return MarketTraceErrorCategory.unauthenticated;
    case 'cancelled':
      return MarketTraceErrorCategory.cancelled;
    case 'invalid-argument':
      return MarketTraceErrorCategory.invalidArgument;
    case 'deadline-exceeded':
      return MarketTraceErrorCategory.deadlineExceeded;
    case 'not-found':
      return MarketTraceErrorCategory.notFound;
    case 'already-exists':
      return MarketTraceErrorCategory.alreadyExists;
    case 'resource-exhausted':
      return MarketTraceErrorCategory.resourceExhausted;
    case 'failed-precondition':
      return MarketTraceErrorCategory.failedPrecondition;
    case 'aborted':
      return MarketTraceErrorCategory.aborted;
    case 'out-of-range':
      return MarketTraceErrorCategory.outOfRange;
    case 'unimplemented':
      return MarketTraceErrorCategory.unimplemented;
    case 'internal':
      return MarketTraceErrorCategory.internal;
    case 'data-loss':
      return MarketTraceErrorCategory.dataLoss;
    default:
      return MarketTraceErrorCategory.unknown;
  }
}
