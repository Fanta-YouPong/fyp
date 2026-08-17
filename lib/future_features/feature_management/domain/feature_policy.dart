import 'feature_stage.dart';

class FeaturePolicy {
  const FeaturePolicy({
    this.stage = FeatureStage.disabled,
    this.killSwitch = false,
    this.rolloutPercentage = 0,
    this.allowList = const <String>{},
  }) : assert(
         rolloutPercentage >= 0 && rolloutPercentage <= 100,
         'rolloutPercentage must be between 0 and 100',
       );

  final FeatureStage stage;
  final bool killSwitch;
  final int rolloutPercentage;
  final Set<String> allowList;
}
