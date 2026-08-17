import 'feature_context.dart';
import 'feature_decision.dart';
import 'feature_key.dart';
import 'feature_policy.dart';
import 'feature_stage.dart';

class FeatureGate {
  FeatureGate(Map<FeatureKey, FeaturePolicy> policies)
    : _policies = Map.unmodifiable(policies);

  final Map<FeatureKey, FeaturePolicy> _policies;

  FeatureDecision evaluate(FeatureKey key, FeatureContext context) {
    final policy = _policies[key];
    if (policy == null) {
      return const FeatureDecision.deny('foundation-default-deny');
    }
    if (policy.killSwitch) {
      return const FeatureDecision.deny('kill-switch');
    }
    if (policy.allowList.contains(context.userId)) {
      return const FeatureDecision.allow('allow-list');
    }
    if (policy.stage == FeatureStage.adminOnly && context.isAdmin) {
      return const FeatureDecision.allow('admin-only');
    }
    if (policy.stage == FeatureStage.enabled ||
        policy.stage == FeatureStage.publicBeta) {
      return const FeatureDecision.allow('stage-enabled');
    }
    if (policy.stage == FeatureStage.percentageRollout &&
        _bucket('${key.name}:${context.userId}') < policy.rolloutPercentage) {
      return const FeatureDecision.allow('percentage-rollout');
    }
    return FeatureDecision.deny('stage-${policy.stage.name}');
  }

  int _bucket(String value) {
    var hash = 0x811c9dc5;
    for (final codeUnit in value.codeUnits) {
      hash ^= codeUnit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash % 100;
  }
}
