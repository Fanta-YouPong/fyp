import 'package:flutter/material.dart';

import '../../../shared/presentation/future_feature_badges.dart';

class RolloutDemoCard extends StatelessWidget {
  const RolloutDemoCard({super.key});

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FutureFeatureBadge(
            label: 'Gate predefinito: negato',
            icon: Icons.toggle_off_outlined,
          ),
          const SizedBox(height: 12),
          Text(
            'Rollout controllato',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          const Text(
            'Kill switch → ambiente → versione → prerequisiti → '
            'ruolo/allow-list → percentuale deterministica.',
          ),
        ],
      ),
    ),
  );
}
