import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/future_features/leagues/contracts/league_contract.dart';
import 'package:fyp/future_features/leagues/domain/league_member.dart';
import 'package:fyp/future_features/leagues/fakes/fake_leagues.dart';

void main() {
  test('private-league fixtures expose approved limits and lifecycle', () {
    final league = FakeLeagues.privateLeague;

    expect(league.isPrivate, isTrue);
    expect(league.maxMembers, LeagueContract.initialMemberLimit);
    expect(league.ruleSetVersion, isNotEmpty);
    expect(league.seasonId, isNotEmpty);
    expect(LeagueContract.defaultInviteLifetime, const Duration(days: 7));
  });

  test('membership distinguishes role from participation state', () {
    final owner = FakeLeagues.members.first;
    final removed = FakeLeagues.removedMember;

    expect(owner.role, LeagueMemberRole.owner);
    expect(owner.status, LeagueMemberStatus.active);
    expect(removed.status, LeagueMemberStatus.removed);
    expect(removed.canParticipate, isFalse);
  });
}
