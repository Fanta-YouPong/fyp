import '../../../core/models/user_model.dart';

abstract class LeaderboardState {}

class LeaderboardLoading extends LeaderboardState {}

class LeaderboardLoaded extends LeaderboardState {
  final List<UserModel> topUsers;
  final bool isCurrentUserInTop;
  final UserModel? currentUserOutsideTop;
  final int? currentUserRank;

  LeaderboardLoaded({
    required this.topUsers,
    required this.isCurrentUserInTop,
    this.currentUserOutsideTop,
    this.currentUserRank,
  });
}

class LeaderboardError extends LeaderboardState {
  final String message;
  LeaderboardError(this.message);
}
