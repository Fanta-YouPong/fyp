import 'dart:async';

abstract class LeaderboardEvent {}

/// Carica le chip (giornate pubblicate) e la classifica generale.
class LoadLeaderboard extends LeaderboardEvent {
  final String currentUserId;

  LoadLeaderboard(this.currentUserId);
}

/// Seleziona una chip: 'generale' oppure l'id di una giornata calcolata.
/// Le classifiche già caricate restano in cache (nessuna chiamata
/// duplicata al ritorno sulla stessa chip).
class SelectClassifica extends LeaderboardEvent {
  final String tabId;

  SelectClassifica(this.tabId);
}

/// Ricarica forzata della chip corrente (pull-to-refresh).
class RefreshClassifica extends LeaderboardEvent {
  RefreshClassifica([this.completed]);

  final Completer<void>? completed;
}
