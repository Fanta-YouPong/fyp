import 'package:flutter_bloc/flutter_bloc.dart';
import 'market_event.dart';
import 'market_state.dart';
import '../models/market_draft.dart';
import '../../../core/models/player_model.dart';
import '../../../core/services/market_service.dart';
import '../../../core/services/auth_service.dart';

class MarketBloc extends Bloc<MarketEvent, MarketState> {
  final MarketService marketService;
  final AuthService authService;

  /// Rosa completata PRIMA di entrare in modifica: serve ad "Annulla" per
  /// ripristinare lo stato originale.
  ///
  /// BLK-04: i salvataggi-bozza NON azzerano più `rosterCompletato` lato
  /// server. Una bozza su una rosa già confermata finisce in `rosterBozza`
  /// e la rosa attiva resta valida, quindi "Annulla" non deve più riparare
  /// uno stato corrotto: si limita a riconfermare la rosa originale, il che
  /// pulisce anche la bozza.
  MarketDraft? _rosaOriginale;

  MarketBloc({required this.marketService, required this.authService})
    : super(MarketState(draft: const MarketDraft(), currentCategoryIndex: 0)) {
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
    emit(state.copyWith(status: MarketStatus.loading));
    try {
      final user = authService.currentUser;
      if (user == null) throw Exception("Utente non autenticato");

      final existingPlayers = await marketService.getUserRoster(user.uid);
      final allPlayers = await marketService.getAllActivePlayers();

      final isCompleted = await marketService.isRosterCompleted(user.uid);

      emit(
        state.copyWith(
          draft: MarketDraft(players: existingPlayers),
          allPlayers: allPlayers,
          // FIX: Usiamo 'alreadyCompleted' al caricamento iniziale se la rosa è completa
          status: isCompleted
              ? MarketStatus.alreadyCompleted
              : MarketStatus.initial,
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
