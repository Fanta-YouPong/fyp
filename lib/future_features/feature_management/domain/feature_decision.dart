class FeatureDecision {
  const FeatureDecision({required this.allowed, required this.reason});

  const FeatureDecision.allow(this.reason) : allowed = true;

  const FeatureDecision.deny(this.reason) : allowed = false;

  final bool allowed;
  final String reason;

  @override
  bool operator ==(Object other) =>
      other is FeatureDecision &&
      other.allowed == allowed &&
      other.reason == reason;

  @override
  int get hashCode => Object.hash(allowed, reason);
}
