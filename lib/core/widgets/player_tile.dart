import 'package:flutter/material.dart';

import '../models/player_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';
import 'player_avatar_circle.dart';
import 'vote_badge.dart';

/// Riga giocatore UNIFICATA per squadra, formazione, mercato e classifica.
///
/// Slot parametrici:
/// - [orderIndex]: numero d'ordine (panchina);
/// - [selected]: linguaggio verde condiviso (sfondo tenue + bordo);
/// - [disabledReason]: la riga appare attenuata e SPIEGA perché non è
///   selezionabile (mai un divieto muto);
/// - [showPrice]/[showAverage]: dati mostrati nel sottotitolo/badge;
/// - [trailing]: azioni a destra (bottoni, icone di stato).
class PlayerTile extends StatelessWidget {
  final PlayerModel player;
  final List<Widget> trailing;
  final int? orderIndex;
  final bool selected;
  final String? disabledReason;
  final bool showPrice;
  final bool showAverage;
  final VoidCallback? onTap;

  const PlayerTile({
    super.key,
    required this.player,
    this.trailing = const [],
    this.orderIndex,
    this.selected = false,
    this.disabledReason,
    this.showPrice = false,
    this.showAverage = false,
    this.onTap,
  });

  bool get _disabled => disabledReason != null;

  @override
  Widget build(BuildContext context) {
    final subtitleParts = <String>[
      '${player.categoria}ª cat.',
      player.sesso,
      if (showPrice) '${player.prezzo} CR',
    ];

    final tile = Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      decoration: BoxDecoration(
        color: selected ? AppColors.selectedSoft : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: selected
              ? AppColors.selected.withValues(alpha: 0.45)
              : AppColors.border,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: _disabled ? null : onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: [
                if (orderIndex != null) ...[
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: AppColors.surfaceDim,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$orderIndex',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
                PlayerAvatarCircle(
                  avatarUrl: player.avatarUrl,
                  name: player.nome,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        player.nome,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(
                          context,
                        ).textTheme.titleSmall?.copyWith(fontSize: 15),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitleParts.join(' · '),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (disabledReason != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          disabledReason!,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: AppColors.warning,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (showAverage) ...[
                  const SizedBox(width: AppSpacing.sm),
                  // Media VIVA da `stats.media` (scritta dalla publish), non il
                  // campo legacy `punteggioMedio` del seed: quest'ultimo resta
                  // fermo al valore di import e mostrerebbe un dato falso.
                  // `null` = mai sceso in campo a voto, il badge mostra S.V.
                  VoteBadge(
                    value: player.media,
                    caption: 'Media',
                    size: VoteBadgeSize.sm,
                  ),
                ],
                ...trailing,
              ],
            ),
          ),
        ),
      ),
    );

    if (!_disabled) return tile;
    return Opacity(opacity: 0.55, child: tile);
  }
}
