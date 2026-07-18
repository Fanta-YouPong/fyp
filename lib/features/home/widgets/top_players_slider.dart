import 'package:flutter/material.dart';

import '../../../core/models/player_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/player_avatar_circle.dart';
import '../../../core/widgets/skeletons.dart';
import '../../../core/widgets/vote_badge.dart';
import '../../team/services/lineup_service.dart';

/// Slider "Top player" dalla rosa reale dell'utente: i 5 con il rank
/// migliore, con la media punti REALE quando esiste (0 = mai sceso in
/// campo ⇒ SV, convenzione della scala ufficiale).
class TopPlayersSlider extends StatefulWidget {
  final String uid;
  const TopPlayersSlider({super.key, required this.uid});

  @override
  State<TopPlayersSlider> createState() => _TopPlayersSliderState();
}

class _TopPlayersSliderState extends State<TopPlayersSlider> {
  final LineupService _service = LineupService();
  late Future<List<PlayerModel>> _rosterFuture;

  @override
  void initState() {
    super.initState();
    _rosterFuture = _service.getRosterPlayers(widget.uid);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 172,
      child: FutureBuilder<List<PlayerModel>>(
        future: _rosterFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: 3,
              itemBuilder: (_, __) => Container(
                width: 120,
                margin: const EdgeInsets.only(right: AppSpacing.md),
                child: const SkeletonBox(height: 160, radius: AppRadius.lg),
              ),
            );
          }
          final roster = List<PlayerModel>.from(
            snapshot.data ?? const <PlayerModel>[],
          )..sort((a, b) => a.rank.compareTo(b.rank));
          final top = roster.take(5).toList();
          if (top.isEmpty) {
            return Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Nessun giocatore in rosa.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            );
          }
          return ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: top.length,
            itemBuilder: (context, index) => _playerCard(context, top[index]),
          );
        },
      ),
    );
  }

  Widget _playerCard(BuildContext context, PlayerModel p) {
    return Container(
      width: 120,
      margin: const EdgeInsets.only(right: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          PlayerAvatarCircle(avatarUrl: p.avatarUrl, name: p.nome, radius: 22),
          const SizedBox(height: AppSpacing.sm),
          Text(
            p.nome,
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontSize: 13, height: 1.2),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
          Text(
            '${p.categoria}ª cat.',
            style: Theme.of(context).textTheme.labelSmall,
          ),
          const Spacer(),
          VoteBadge(
            value: p.punteggioMedio == 0 ? null : p.punteggioMedio,
            caption: 'Media',
            compact: true,
          ),
        ],
      ),
    );
  }
}
