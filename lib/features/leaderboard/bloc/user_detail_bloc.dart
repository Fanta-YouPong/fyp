import 'package:flutter_bloc/flutter_bloc.dart';
import '../../team/services/lineup_service.dart';
import '../../team/models/lineup_draft.dart';
import '../../../core/models/player_model.dart';
import 'user_detail_event.dart';
import 'user_detail_state.dart';

class UserDetailBloc extends Bloc<UserDetailEvent, UserDetailState> {
  final LineupService _lineupService;

  UserDetailBloc(this._lineupService) : super(UserDetailLoading()) {
    on<LoadUserDetail>(_onLoadUserDetail);
  }

  Future<void> _onLoadUserDetail(
    LoadUserDetail event,
    Emitter<UserDetailState> emit,
  ) async {
    emit(UserDetailLoading());
    try {
      // 1. Recupero la rosa intera sfruttando la query ottimizzata (inBy) del Service
      final roster = await _lineupService.getRosterPlayers(event.userId);

      // 2. Recupero la formazione salvata (se esiste)
      final savedLineup = await _lineupService.getSavedLineup(event.userId);

      List<PlayerModel> titolari = [];
      List<PlayerModel> panchina = [];

      if (savedLineup != null) {
        // Mappiamo gli ID in PlayerModel per i Titolari
        for (var id in savedLineup.titolari) {
          // Utilizziamo un cast esplicito o gestione null-safety
          final match = roster.where((p) => p.id == id).toList();
          if (match.isNotEmpty) titolari.add(match.first);
        }

        // Mappiamo gli ID per la Panchina MANTENENDO L'ORDINE di priorità salvato nel DB
        for (var id in savedLineup.panchina) {
          final match = roster.where((p) => p.id == id).toList();
          if (match.isNotEmpty) panchina.add(match.first);
        }
      }

      // 3. Costruiamo il Draft riutilizzando il model esistente.
      // Il Draft calcolerà in automatico le "riserve" per esclusione!
      final draft = LineupDraft(
        roster: roster,
        titolari: titolari,
        panchina: panchina,
      );

      emit(UserDetailLoaded(draft));
    } catch (e) {
      emit(UserDetailError(e.toString()));
    }
  }
}
