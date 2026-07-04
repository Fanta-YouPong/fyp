import '../../../core/models/user_model.dart';

abstract class LeaderboardState {}

class LeaderboardLoading extends LeaderboardState {}

class LeaderboardLoaded extends LeaderboardState {
  final List<UserModel> users;
  LeaderboardLoaded(this.users);
}

class LeaderboardError extends LeaderboardState {
  final String message;
  LeaderboardError(this.message);
}