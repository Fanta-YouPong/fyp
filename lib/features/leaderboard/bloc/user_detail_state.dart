import '../../../core/models/fantagiornata_model.dart';
import '../services/user_giornata_repository.dart';

abstract class UserDetailState {}

class UserDetailLoading extends UserDetailState {}

/// Nessuna giornata calcolata: non c'è dettaglio da mostrare.
class UserDetailNessunaGiornata extends UserDetailState {}

class UserDetailError extends UserDetailState {
  UserDetailError(this.message);

  final String message;
}

class UserDetailLoaded extends UserDetailState {
  UserDetailLoaded({
    required this.giornate,
    required this.selectedGid,
    required this.detail,
    this.loadingGiornata = false,
  });

  /// Giornate calcolate (crescente) per il selettore.
  final List<FantagiornataModel> giornate;
  final String selectedGid;
  final UserGiornataDetail detail;

  /// true mentre si carica una giornata diversa (senza spinner a pieno foglio).
  final bool loadingGiornata;

  UserDetailLoaded copyWith({
    String? selectedGid,
    UserGiornataDetail? detail,
    bool? loadingGiornata,
  }) {
    return UserDetailLoaded(
      giornate: giornate,
      selectedGid: selectedGid ?? this.selectedGid,
      detail: detail ?? this.detail,
      loadingGiornata: loadingGiornata ?? this.loadingGiornata,
    );
  }
}
