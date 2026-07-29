class League {
  const League({
    required this.id,
    required this.name,
    required this.seasonId,
    required this.ruleSetVersion,
    required this.maxMembers,
    required this.isPrivate,
    required this.joinApprovalRequired,
  });

  final String id;
  final String name;
  final String seasonId;
  final String ruleSetVersion;
  final int maxMembers;
  final bool isPrivate;
  final bool joinApprovalRequired;
}
