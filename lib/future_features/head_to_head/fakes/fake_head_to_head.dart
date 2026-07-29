import '../domain/head_to_head_match.dart';

abstract final class FakeHeadToHead {
  static const completedMatch = HeadToHeadMatch(
    id: 'fixture-match-g12',
    leagueId: 'fixture-league-01',
    giornataId: '12',
    homeName: 'Marta Spin',
    awayName: 'Luca Top',
    homeFantasyScore: 61.5,
    awayFantasyScore: 44,
    homeMatchPoints: 3,
    awayMatchPoints: 0,
    sourceExecutionId: 'fixture-execution-g12-v1',
    status: HeadToHeadMatchStatus.completed,
    awayUsedOfficeScore: true,
  );

  static const drawMatch = HeadToHeadMatch(
    id: 'fixture-match-g13',
    leagueId: 'fixture-league-01',
    giornataId: '13',
    homeName: 'Marta Spin',
    awayName: 'Luca Top',
    homeFantasyScore: 57,
    awayFantasyScore: 57,
    homeMatchPoints: 1,
    awayMatchPoints: 1,
    sourceExecutionId: 'fixture-execution-g13-v1',
    status: HeadToHeadMatchStatus.completed,
  );
}
