import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/future_features/head_to_head/domain/head_to_head_match.dart';
import 'package:fyp/future_features/head_to_head/fakes/fake_head_to_head.dart';

void main() {
  test('match fixture keeps authoritative score provenance', () {
    final match = FakeHeadToHead.completedMatch;

    expect(match.sourceExecutionId, 'fixture-execution-g12-v1');
    expect(match.status, HeadToHeadMatchStatus.completed);
    expect(match.homeFantasyScore, 61.5);
    expect(match.awayFantasyScore, 44);
    expect(match.awayUsedOfficeScore, isTrue);
    expect(match.homeMatchPoints, 3);
    expect(match.awayMatchPoints, 0);
  });

  test('a draw assigns one point to both sides without changing scores', () {
    final draw = FakeHeadToHead.drawMatch;

    expect(draw.homeFantasyScore, 57);
    expect(draw.awayFantasyScore, 57);
    expect(draw.homeMatchPoints, 1);
    expect(draw.awayMatchPoints, 1);
  });
}
