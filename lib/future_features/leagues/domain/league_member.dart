enum LeagueMemberRole { owner, admin, member }

enum LeagueMemberStatus { active, left, removed, banned }

class LeagueMember {
  const LeagueMember({
    required this.userId,
    required this.displayName,
    required this.role,
    required this.status,
  });

  final String userId;
  final String displayName;
  final LeagueMemberRole role;
  final LeagueMemberStatus status;

  bool get canParticipate => status == LeagueMemberStatus.active;
}
