import 'package:flutter_bloc/flutter_bloc.dart';
import '../services/leaderboard_service.dart';
import 'leaderboard_event.dart';
import 'leaderboard_state.dart';

class LeaderboardBloc extends Bloc<LeaderboardEvent, LeaderboardState> {
  final LeaderboardService _leaderboardService;

  LeaderboardBloc(this._leaderboardService) : super(LeaderboardLoading()) {
    on<LoadLeaderboard>(_onLoadLeaderboard);
  }

  Future<void> _onLoadLeaderboard(LoadLeaderboard event, Emitter<LeaderboardState> emit) async {
    emit(LeaderboardLoading());
    try {
      // Sfruttiamo emit.forEach per mantenere una connessione real-time:
      // Se il punteggio di un utente cambia nel db, la classifica si aggiorna da sola.
      await emit.forEach(
        _leaderboardService.getLeaderboard(),
        onData: (users) => LeaderboardLoaded(users),
        onError: (error, stackTrace) => LeaderboardError(error.toString()),
      );
    } catch (e) {
      emit(LeaderboardError(e.toString()));
    }
  }
}