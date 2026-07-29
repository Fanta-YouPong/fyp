import 'package:flutter/material.dart';

import '../feature_management/presentation/demo/rollout_demo_card.dart';
import '../head_to_head/presentation/demo/head_to_head_demo_card.dart';
import '../leagues/presentation/demo/league_demo_card.dart';
import '../news/presentation/demo/news_demo_card.dart';

class FutureFeaturesGallery extends StatelessWidget {
  const FutureFeaturesGallery({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Anteprima isolata · dati fittizi',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          const Text(
            'Questa galleria non è collegata a route, Firebase o beta.',
          ),
          const SizedBox(height: 16),
          const RolloutDemoCard(),
          const LeagueDemoCard(),
          const HeadToHeadDemoCard(),
          const NewsDemoCard(),
        ],
      ),
    ),
  );
}
