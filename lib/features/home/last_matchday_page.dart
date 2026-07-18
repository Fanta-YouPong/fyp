import 'package:flutter/material.dart';

import '../../core/layout/responsive.dart';
import '../../core/models/giornata_score_model.dart';
import '../../core/models/player_model.dart';
import '../../core/services/scores_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/error_messages.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/player_avatar_circle.dart';
import '../../core/widgets/skeletons.dart';
import '../../core/widgets/vote_badge.dart';

/// Dettaglio REALE dell'ultima giornata calcolata: per ogni titolare il voto
/// finale dal motore punteggi, con le annotazioni di sostituzione e voto
/// d'ufficio. (Sostituisce la vecchia pagina con dati mock.)
class LastMatchdayPage extends StatefulWidget {
  final GiornataScoreModel score;

  const LastMatchdayPage({super.key, required this.score});

  @override
  State<LastMatchdayPage> createState() => _LastMatchdayPageState();
}

class _LastMatchdayPageState extends State<LastMatchdayPage> {
  late Future<Map<String, PlayerModel>> _playersFuture;

  @override
  void initState() {
    super.initState();
    _playersFuture = ScoresService().playersOfScore(widget.score);
  }

  @override
  Widget build(BuildContext context) {
    final punti = widget.score.punti;
    return Scaffold(
      appBar: AppBar(title: const Text('Dettaglio giornata')),
      body: ContentWidth(
        child: FutureBuilder<Map<String, PlayerModel>>(
          future: _playersFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SkeletonList(count: 8);
            }
            if (snapshot.hasError) {
              return ErrorState(
                message: friendlyError(snapshot.error!),
                onRetry: () => setState(() {
                  _playersFuture = ScoresService().playersOfScore(widget.score);
                }),
              );
            }
            final players = snapshot.data ?? const {};
            return ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                _buildTotaleCard(context, punti),
                const SizedBox(height: AppSpacing.lg),
                for (final det in widget.score.dettaglio)
                  _buildDetailRow(context, det, players[det.playerId]),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTotaleCard(BuildContext context, double punti) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.brandDark,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'Totale giornata',
            style: TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            punti.toStringAsFixed(1),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(
    BuildContext context,
    ScoreDetail det,
    PlayerModel? player,
  ) {
    final nome = player?.nome ?? 'Giocatore non in listino';
    final note = <String>[
      if (det.sostituito) 'Sostituito dalla panchina',
      if (det.votoPolitico) 'Voto d\'ufficio',
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          PlayerAvatarCircle(avatarUrl: player?.avatarUrl ?? '', name: nome),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nome,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontSize: 15),
                ),
                if (player != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    '${player.categoria}ª cat. · ${player.sesso}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                if (note.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    note.join(' · '),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.warning,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          VoteBadge(value: det.votoFinale),
        ],
      ),
    );
  }
}
