import 'package:equatable/equatable.dart';
import '../models/market_draft.dart';
import '../../../core/models/player_model.dart';

enum MarketStatus { initial, loading, saved, completed, alreadyCompleted, error }

class MarketState extends Equatable {
  final MarketDraft draft;
  final List<PlayerModel> allPlayers; // NUOVO: Tutti i giocatori disponibili
  final int currentCategoryIndex;
  final MarketStatus status;
  final String? errorMessage;
  final bool isDirty;
  final bool isEditMode;

  const MarketState({
    this.draft = const MarketDraft(),
    this.allPlayers = const [], // Inizializzazione
    this.currentCategoryIndex = 0,
    this.status = MarketStatus.initial,
    this.errorMessage,
    this.isDirty = false,
    this.isEditMode = false,
  });

  // LOGICA F2: Calcola il budget matematicamente minimo per finire il mercato
  int get minRequiredBudget {
    int totalMin = 0;
    
    for (int cat = 1; cat <= 4; cat++) {
      final requiredCount = MarketDraft.categoryLimits[cat] ?? 0;
      final currentCount = draft.getPlayersByCategory(cat).length;
      final missing = requiredCount - currentCount;
      
      if (missing > 0) {
        // Prende i giocatori di questa categoria non ancora acquistati
        final availableInCat = allPlayers.where((p) => 
          p.categoria == cat && !draft.players.any((dp) => dp.id == p.id)
        ).toList();
        
        // Ordina dal più economico al più costoso
        availableInCat.sort((a, b) => a.prezzo.compareTo(b.prezzo));
        
        // Somma il prezzo dei giocatori meno costosi necessari
        for (int i = 0; i < missing && i < availableInCat.length; i++) {
          totalMin += availableInCat[i].prezzo;
        }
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
  List<Object?> get props => [draft, allPlayers, currentCategoryIndex, status, errorMessage, isDirty, isEditMode];
}