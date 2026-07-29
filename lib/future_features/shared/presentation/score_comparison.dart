import 'package:flutter/material.dart';

class ScoreComparison extends StatelessWidget {
  const ScoreComparison({
    required this.homeLabel,
    required this.homeScore,
    required this.awayLabel,
    required this.awayScore,
    super.key,
  });

  final String homeLabel;
  final double homeScore;
  final String awayLabel;
  final double awayScore;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    spacing: 16,
    runSpacing: 8,
    children: [
      _Score(label: homeLabel, score: homeScore),
      Text('VS', style: Theme.of(context).textTheme.labelLarge),
      _Score(label: awayLabel, score: awayScore),
    ],
  );
}

class _Score extends StatelessWidget {
  const _Score({required this.label, required this.score});

  final String label;
  final double score;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$label, ${score.toStringAsFixed(1)} punti',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        Text(
          score.toStringAsFixed(1),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
      ],
    ),
  );
}
