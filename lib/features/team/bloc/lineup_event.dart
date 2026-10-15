import 'package:equatable/equatable.dart';
import '../../../core/models/player_model.dart';
import '../models/blocco_formazione.dart';

sealed class LineupEvent extends Equatable {
  const LineupEvent();

  @override
  List<Object?> get props => [];
}

/// Carica la rosa dell'utente e inizializza la formazione.
class LoadLineup extends LineupEvent {
  final String uid;
  const LoadLineup(this.uid);

  @override
  List<Object?> get props => [uid];
}

/// Promuove un giocatore tra i titolari.
class MovePlayerToTitolari extends LineupEvent {
  final PlayerModel player;
  const MovePlayerToTitolari(this.player);

  @override
  List<Object?> get props => [player];
}

/// Sposta un giocatore in panchina (sostituti ordinati).
class MovePlayerToPanchina extends LineupEvent {
  final PlayerModel player;
  const MovePlayerToPanchina(this.player);

  @override
  List<Object?> get props => [player];
}

/// Riporta un giocatore tra le riserve (non convocati).
class MovePlayerToRiserve extends LineupEvent {
  final PlayerModel player;
  const MovePlayerToRiserve(this.player);

  @override
  List<Object?> get props => [player];
}

/// Riordina la panchina (priorità di subentro).
class ReorderPanchina extends LineupEvent {
  final int oldIndex;
  final int newIndex;
  const ReorderPanchina(this.oldIndex, this.newIndex);

  @override
  List<Object?> get props => [oldIndex, newIndex];
}

/// Riordina la catena di subentro di un solo blocco: gli indici sono
/// posizioni DENTRO la catena del [blocco], non nella panchina globale.
class ReorderPanchinaNelBlocco extends LineupEvent {
  final BloccoFormazione blocco;
  final int oldIndex;
  final int newIndex;
  const ReorderPanchinaNelBlocco(this.blocco, this.oldIndex, this.newIndex);

  @override
  List<Object?> get props => [blocco, oldIndex, newIndex];
}

/// Panchina piena: [entrante] prende il POSTO di [uscente] nell'ordine di
/// subentro, e [uscente] torna fra i disponibili.
class ScambiaPanchinaro extends LineupEvent {
  final PlayerModel uscente;
  final PlayerModel entrante;
  const ScambiaPanchinaro({required this.uscente, required this.entrante});

  @override
  List<Object?> get props => [uscente, entrante];
}

/// Salva la formazione corrente.
class SaveLineup extends LineupEvent {
  final String uid;
  const SaveLineup(this.uid);

  @override
  List<Object?> get props => [uid];
}
