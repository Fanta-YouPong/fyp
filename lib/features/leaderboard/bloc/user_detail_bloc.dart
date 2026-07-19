import 'package:flutter_bloc/flutter_bloc.dart';

import '../services/user_giornata_repository.dart';
import 'user_detail_event.dart';
import 'user_detail_state.dart';

/// Dettaglio squadra di un altro utente, giornata per giornata. I voti
/// reali vengono dai dati pubblici (results + snapshot + entry classifica):
/// nessuna lettura degli scores privati altrui. Il caso d'ufficio è
/// riconosciuto dal flag/assenza di formazione, mai dal totale.
class UserDetailBloc extends Bloc<UserDetailEvent, UserDetailState> {
  UserDetailBloc(this._repo, this.userId) : super(UserDetailLoading()) {
    on<LoadUserDetail>(_onLoad);
    on<ChangeUserGiornata>(_onChange);
  }

  final UserGiornataRepository _repo;
  final String userId;

  Future<void> _onLoad(
    LoadUserDetail event,
    Emitter<UserDetailState> emit,
  ) async {
    emit(UserDetailLoading());
    try {
      final giornate = await _repo.giornateCalcolate();
      if (giornate.isEmpty) {
        emit(UserDetailNessunaGiornata());
        return;
      }
      final gid = giornate.last.id; // default: ultima calcolata
      final detail = await _repo.load(userId, gid);
      emit(
        UserDetailLoaded(giornate: giornate, selectedGid: gid, detail: detail),
      );
    } catch (e) {
      emit(UserDetailError(e.toString()));
    }
  }

  Future<void> _onChange(
    ChangeUserGiornata event,
    Emitter<UserDetailState> emit,
  ) async {
    final s = state;
    if (s is! UserDetailLoaded || event.gid == s.selectedGid) return;
    emit(s.copyWith(selectedGid: event.gid, loadingGiornata: true));
    try {
      final detail = await _repo.load(userId, event.gid);
      emit(
        s.copyWith(
          selectedGid: event.gid,
          detail: detail,
          loadingGiornata: false,
        ),
      );
    } catch (e) {
      emit(UserDetailError(e.toString()));
    }
  }
}
