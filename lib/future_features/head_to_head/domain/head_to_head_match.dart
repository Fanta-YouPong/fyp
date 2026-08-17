enum HeadToHeadMatchStatus {
  scheduled,
  awaitingScores,
  completed,
  recalculated,
}

class HeadToHeadMatch {
  const HeadToHeadMatch({
    required this.id,
    required this.leagueId,
    required this.giornataId,
    required this.homeName,
    required this.awayName,
    required this.homeFantasyScore,
    required this.awayFantasyScore,
    required this.homeMatchPoints,
    required this.awayMatchPoints,
    required this.sourceExecutionId,
    required this.status,
    this.homeUsedOfficeScore = false,
    this.awayUsedOfficeScore = false,
  });

  final String id;
  final String leagueId;
  final String giornataId;
  final String homeName;
  final String awayName;
  final double homeFantasyScore;
  final double awayFantasyScore;
  final int homeMatchPoints;
  final int awayMatchPoints;
  final String sourceExecutionId;
  final HeadToHeadMatchStatus status;
  final bool homeUsedOfficeScore;
  final bool awayUsedOfficeScore;
}
