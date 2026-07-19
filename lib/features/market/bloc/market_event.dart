import 'package:equatable/equatable.dart';
import '../../../core/models/player_model.dart';

abstract class MarketEvent extends Equatable {
  const MarketEvent();
  @override
  List<Object> get props => [];
}

class LoadMarketDraft extends MarketEvent {}

class PreviousCategory extends MarketEvent {}

class AddPlayer extends MarketEvent {
  final PlayerModel player;
  const AddPlayer(this.player);
  @override
  List<Object> get props => [player];
}

class RemovePlayer extends MarketEvent {
  final PlayerModel player;
  const RemovePlayer(this.player);
  @override
  List<Object> get props => [player];
}

/// Salva silenziosamente su Firestore lo stato attuale senza avanzare
class SaveDraft extends MarketEvent {}

/// Salva su Firestore e sposta l'utente alla categoria successiva
class ConfirmCategory extends MarketEvent {}

/// Salva l'intero roster e imposta rosterCompletato = true
class ConfirmMarket extends MarketEvent {}

class EditMarket extends MarketEvent {}

/// Annulla la modifica in corso e ripristina la rosa originale completata.
class CancelEdit extends MarketEvent {}
