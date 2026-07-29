import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/future_features/feature_management/domain/feature_context.dart';
import 'package:fyp/future_features/feature_management/domain/feature_gate.dart';
import 'package:fyp/future_features/feature_management/domain/feature_key.dart';
import 'package:fyp/future_features/feature_management/domain/feature_policy.dart';
import 'package:fyp/future_features/feature_management/domain/feature_stage.dart';
import 'package:fyp/future_features/feature_management/fakes/fake_feature_gate.dart';

void main() {
  const context = FeatureContext(userId: 'fixture-user-01');

  test('the foundation gate denies every future feature by default', () {
    final gate = FakeFeatureGate.closed();

    for (final key in FeatureKey.values) {
      final decision = gate.evaluate(key, context);
      expect(decision.allowed, isFalse);
      expect(decision.reason, 'foundation-default-deny');
    }
  });

  test('kill switch wins over allow-list and full rollout', () {
    final gate = FeatureGate({
      FeatureKey.privateLeagues: const FeaturePolicy(
        stage: FeatureStage.enabled,
        killSwitch: true,
        rolloutPercentage: 100,
        allowList: {'fixture-user-01'},
      ),
    });

    final decision = gate.evaluate(FeatureKey.privateLeagues, context);

    expect(decision.allowed, isFalse);
    expect(decision.reason, 'kill-switch');
  });

  test('allow-list grants access while an internal policy remains closed', () {
    final gate = FeatureGate({
      FeatureKey.news: const FeaturePolicy(
        stage: FeatureStage.testUsers,
        allowList: {'fixture-user-01'},
      ),
    });

    expect(gate.evaluate(FeatureKey.news, context).allowed, isTrue);
    expect(
      gate
          .evaluate(
            FeatureKey.news,
            const FeatureContext(userId: 'fixture-user-02'),
          )
          .allowed,
      isFalse,
    );
  });

  test('percentage rollout is deterministic for the same user and feature', () {
    final gate = FeatureGate({
      FeatureKey.headToHead: const FeaturePolicy(
        stage: FeatureStage.percentageRollout,
        rolloutPercentage: 37,
      ),
    });

    final first = gate.evaluate(FeatureKey.headToHead, context);
    final retry = gate.evaluate(FeatureKey.headToHead, context);

    expect(retry, first);
  });
}
