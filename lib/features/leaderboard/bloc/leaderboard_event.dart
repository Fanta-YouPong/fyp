abstract class LeaderboardEvent {}

class LoadLeaderboard extends LeaderboardEvent {
  final String currentUserId;
  
  LoadLeaderboard(this.currentUserId);
}