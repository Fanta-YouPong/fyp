class FeatureContext {
  const FeatureContext({
    required this.userId,
    this.isAdmin = false,
    this.leagueId,
    this.seasonId,
  });

  final String userId;
  final bool isAdmin;
  final String? leagueId;
  final String? seasonId;
}
