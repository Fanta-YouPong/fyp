import 'package:equatable/equatable.dart';
import '../models/market_draft.dart';
import '../../../core/models/player_model.dart';

enum MarketStatus {
  notLoaded,
  initial,
  loading,
  saved,
  completed,
  alreadyCompleted,

  /// Fallimento di un'AZIONE dell'utente (salvataggio, conferma, annullamento)
  /// mentre la rosa è già a schermo: si segnala con uno snackbar e la schermata
  /// resta dov'è, perché il lavoro in corso non deve sparire.
  error,

  /// Fallimento del CARICAMENTO iniziale: non c'è nulla da mostrare, quindi
  /// la schermata diventa un errore con "Riprova". Distinto da [error] perché
  /// i due casi hanno rimedi diversi (FYP-CORE-B02-FIX).
  loadError,
}

class MarketState extends Equatable {
  final MarketDraft draft;
  final List<PlayerModel> allPlayers; // NUOVO: Tutti i giocatori disponibili
  final int currentCategoryIndex;
  final MarketStatus status;
  final String? errorMessage;
  final bool isDirty;
  final bool isEditMode;

  MarketState({
    this.draft = const MarketDraft(),
    this.allPlayers = const [], // Inizializzazione
    this.currentCategoryIndex = 0,
    this.status = MarketStatus.initial,
    this.errorMessage,
    this.isDirty = false,
    this.isEditMode = false,
  });

  /// Budget matematicamente minimo per completare la rosa (LOGICA F2).
  ///
  /// `late final`: calcolato UNA sola volta per emissione di stato, al primo
  /// accesso. Il vecchio getter rifaceva a ogni build uno scan annidato su
  /// tutto il catalogo (con 1400 giocatori = jank visibile).
  late final int minRequiredBudget = _computeMinRequiredBudget();

  int _computeMinRequiredBudget() {
    final draftedIds = draft.players.map((p) => p.id).toSet();

    // Un solo passaggio sul catalogo: prezzi disponibili per categoria.
    final pricesByCat = <int, List<int>>{1: [], 2: [], 3: [], 4: []};
    for (final p in allPlayers) {
      if (!draftedIds.contains(p.id)) {
        pricesByCat[p.categoria]?.add(p.prezzo);
      }
    }

    var totalMin = 0;
    for (var cat = 1; cat <= 4; cat++) {
      final requiredCount = MarketDraft.categoryLimits[cat] ?? 0;
      final missing = requiredCount - draft.getPlayersByCategory(cat).length;
      if (missing <= 0) continue;

      final prices = pricesByCat[cat]!..sort();
      for (var i = 0; i < missing && i < prices.length; i++) {
        totalMin += prices[i];
      }
    }
    return totalMin;
  }

  MarketState copyWith({
    MarketDraft? draft,
    List<PlayerModel>? allPlayers,
    int? currentCategoryIndex,
    MarketStatus? status,
    String? errorMessage,
    bool? isDirty,
    bool? isEditMode,
  }) {
    return MarketState(
      draft: draft ?? this.draft,
      allPlayers: allPlayers ?? this.allPlayers,
      currentCategoryIndex: currentCategoryIndex ?? this.currentCategoryIndex,
      status: status ?? this.status,
      errorMessage: errorMessage ?? this.errorMessage,
      isDirty: isDirty ?? this.isDirty,
      isEditMode: isEditMode ?? this.isEditMode,
    );
  }

  @override
  List<Object?> get props => [
    draft,
    allPlayers,
    currentCategoryIndex,
    status,
    errorMessage,
    isDirty,
    isEditMode,
  ];
}
