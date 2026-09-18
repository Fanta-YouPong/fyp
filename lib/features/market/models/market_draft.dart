import 'package:equatable/equatable.dart';
import '../../../core/constants/fyp_rules.dart';
import '../../../core/models/player_model.dart';

// MarketDraft estende Equatable per garantire l'aggiornamento dinamico della UI.
// I vincoli di rosa sono centralizzati in FypRules (unica fonte di verità).
class MarketDraft extends Equatable {
  static const int maxBudget = FypRules.maxBudget;
  static const int totalRosterSize = FypRules.totalRosterSize;
  static const Map<int, int> categoryLimits = FypRules.rosterCategoryLimits;

  final List<PlayerModel> players;

  const MarketDraft({this.players = const []});

  int get totalCost => players.fold(0, (sum, p) => sum + p.prezzo);

  /// L'istanza presente nel draft con questo id, oppure `null` se non c'e'
  /// piu' (#50.4). La riga del mercato e' costruita su uno stato che al
  /// momento del tocco puo' essere gia' cambiato: un `firstWhere` senza
  /// `orElse` lancerebbe «Bad state: No element».
  PlayerModel? istanzaDi(String playerId) {
    for (final p in players) {
      if (p.id == playerId) return p;
    }
    return null;
  }

  int get remainingBudget => maxBudget - totalCost;

  /// Restituisce i giocatori appartenenti a una specifica categoria (1, 2, 3, o 4)
  List<PlayerModel> getPlayersByCategory(int category) {
    return players.where((p) => p.categoria == category).toList();
  }

  /// Verifica se la categoria corrente ha raggiunto l'esatto numero di giocatori richiesti
  bool isCategoryComplete(int category) {
    final count = getPlayersByCategory(category).length;
    final requiredCount = categoryLimits[category] ?? 0;
    return count == requiredCount;
  }

  /// Verifica la validità globale della bozza prima del salvataggio finale
  bool get isRosterComplete {
    if (players.length != totalRosterSize) return false;
    if (totalCost > maxBudget) return false;

    for (int i = 1; i <= 4; i++) {
      if (!isCategoryComplete(i)) return false;
    }
    return true;
  }

  MarketDraft copyWith({List<PlayerModel>? players}) {
    return MarketDraft(players: players ?? this.players);
  }

  // Permette a BLoC di riconoscere le variazioni nella lista giocatori
  @override
  List<Object?> get props => [players];
}
