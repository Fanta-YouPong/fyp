import 'package:flutter/material.dart';

import '../../../shared/presentation/future_feature_badges.dart';
import '../../../shared/presentation/score_comparison.dart';
import '../../fakes/fake_head_to_head.dart';

class HeadToHeadDemoCard extends StatelessWidget {
  const HeadToHeadDemoCard({super.key});

  @override
  Widget build(BuildContext context) {
    final match = FakeHeadToHead.completedMatch;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const FutureFeatureBadge(label: 'Punteggi autorevoli riusati'),
            const SizedBox(height: 12),
            Text(
              'Testa a testa',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text('Giornata ${match.giornataId} · risultato dimostrativo'),
            const SizedBox(height: 16),
            ScoreComparison(
              homeLabel: match.homeName,
              homeScore: match.homeFantasyScore,
              awayLabel: match.awayName,
              awayScore: match.awayFantasyScore,
            ),
            const SizedBox(height: 8),
            Text(
              'Il 44 d’ufficio è marcato; il punteggio non viene ricalcolato.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
