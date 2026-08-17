import '../domain/feature_gate.dart';

abstract final class FakeFeatureGate {
  static FeatureGate closed() => FeatureGate(const {});
}
