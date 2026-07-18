import 'package:flutter_bloc/flutter_bloc.dart';
import '../services/leaderboard_service.dart';
import 'leaderboard_event.dart';
import 'leaderboard_state.dart';

class LeaderboardBloc extends Bloc<LeaderboardEvent, LeaderboardState> {
  final LeaderboardService _leaderboardService;

  LeaderboardBloc(this._leaderboardService) : super(LeaderboardLoading()) {
    on<LoadLeaderboard>(_onLoadLeaderboard);
  }

  Future<void> _onLoadLeaderboard(
    LoadLeaderboard event,
    Emitter<LeaderboardState> emit,
  ) async {
    emit(LeaderboardLoading());
    try {
      // Abbandoniamo lo stream (emit.forEach) a favore di un singolo fetch mirato
      final result = await _leaderboardService.getLeaderboard(
        event.currentUserId,
      );

      emit(
        LeaderboardLoaded(
          topUsers: result.topUsers,
          isCurrentUserInTop: result.isCurrentUserInTop,
          currentUserOutsideTop: result.currentUserOutsideTop,
          currentUserRank: result.currentUserRank,
        ),
      );
    } catch (e) {
      emit(LeaderboardError(e.toString()));
    }
  }
}
