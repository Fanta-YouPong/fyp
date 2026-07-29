import '../contracts/league_contract.dart';
import '../domain/league.dart';
import '../domain/league_member.dart';

abstract final class FakeLeagues {
  static const privateLeague = League(
    id: 'fixture-league-01',
    name: 'Pong del venerdì',
    seasonId: 'fixture-season-2026',
    ruleSetVersion: 'global-v1',
    maxMembers: LeagueContract.initialMemberLimit,
    isPrivate: true,
    joinApprovalRequired: true,
  );

  static const members = <LeagueMember>[
    LeagueMember(
      userId: 'fixture-user-owner',
      displayName: 'Marta Spin',
      role: LeagueMemberRole.owner,
      status: LeagueMemberStatus.active,
    ),
    LeagueMember(
      userId: 'fixture-user-member',
      displayName: 'Luca Top',
      role: LeagueMemberRole.member,
      status: LeagueMemberStatus.active,
    ),
  ];

  static const removedMember = LeagueMember(
    userId: 'fixture-user-removed',
    displayName: 'Utente rimosso',
    role: LeagueMemberRole.member,
    status: LeagueMemberStatus.removed,
  );
}
