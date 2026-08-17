import 'package:flutter/material.dart';

import '../../../shared/presentation/future_feature_badges.dart';
import '../../../shared/presentation/season_header.dart';
import '../../../shared/presentation/user_identity_tile.dart';
import '../../fakes/fake_leagues.dart';

class LeagueDemoCard extends StatelessWidget {
  const LeagueDemoCard({super.key});

  @override
  Widget build(BuildContext context) {
    final league = FakeLeagues.privateLeague;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const FutureFeatureBadge(
              label: 'Preview non raggiungibile',
              icon: Icons.lock_outline,
            ),
            const SizedBox(height: 12),
            const SeasonHeader(
              title: 'Leghe private',
              seasonLabel: 'Stagione dimostrativa 2026',
            ),
            const SizedBox(height: 12),
            Text(league.name, style: Theme.of(context).textTheme.titleMedium),
            Text(
              '${FakeLeagues.members.length}/${league.maxMembers} membri · '
              'accesso su approvazione',
            ),
            const SizedBox(height: 8),
            for (final member in FakeLeagues.members)
              UserIdentityTile(
                name: member.displayName,
                subtitle: member.role.name,
              ),
          ],
        ),
      ),
    );
  }
}
