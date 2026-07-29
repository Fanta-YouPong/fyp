import 'package:flutter/material.dart';

import '../../../shared/presentation/future_feature_badges.dart';
import '../../fakes/fake_news.dart';

class NewsDemoCard extends StatelessWidget {
  const NewsDemoCard({super.key});

  @override
  Widget build(BuildContext context) {
    final article = FakeNews.published.toPublicProjection()!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const FutureFeatureBadge(
              label: 'Proiezione pubblica sanitizzata',
              icon: Icons.article_outlined,
            ),
            const SizedBox(height: 12),
            Text('Notizie', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(article.title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(article.bodyBlocks.first),
            const SizedBox(height: 8),
            Text(
              'La richiesta push è solo metadato; nessun invio è attivo.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
