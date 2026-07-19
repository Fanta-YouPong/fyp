import 'package:flutter/material.dart';
import '../../../core/models/player_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/score_colors.dart';

/// Riga giocatore condivisa tra pagina squadra, selettore e sheet di
/// scambio: avatar, nome, categoria, media voto e azioni parametriche a
/// destra. Con [onTap] l'intera riga è tappabile; [onLongPress] apre la
/// scheda giocatore senza rubare il tap all'azione principale (nel
/// selettore il tap schiera/toglie, quindi la scheda non può stare lì).
/// [selected] usa il linguaggio verde delle card selezionate del Mercato.
class PlayerRow extends StatelessWidget {
  final PlayerModel player;
  final List<Widget> actions;
  final int? orderIndex;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Media voto viva accanto alla categoria: serve a scegliere la
  /// formazione senza uscire dalla schermata.
  final bool showMedia;

  const PlayerRow({
    super.key,
    required this.player,
    this.actions = const [],
    this.orderIndex,
    this.selected = false,
    this.onTap,
    this.onLongPress,
    this.showMedia = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: selected ? AppColors.selectedSoft : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selected
              ? AppColors.selected.withValues(alpha: 0.4)
              : AppColors.border,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          key: Key('lineup-player-${player.id}'),
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                if (orderIndex != null) ...[
                  SizedBox(
                    width: 24,
                    child: Text(
                      '$orderIndexº',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                CircleAvatar(
                  backgroundImage: player.avatarUrl.trim().isNotEmpty
                      ? NetworkImage(player.avatarUrl)
                      : null,
                  backgroundColor: AppColors.brandBlue.withValues(alpha: 0.1),
                  child: player.avatarUrl.trim().isEmpty
                      ? const Icon(
                          Icons.person_outline_rounded,
                          color: AppColors.brandBlue,
                        )
                      : null,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        player.nome,
                        softWrap: true,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      if (showMedia)
                        Row(
                          children: [
                            Text(
                              'Cat: ${player.categoria}ª ${player.sesso}',
                              style: const TextStyle(
                                color: AppColors.textDisabled,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            _MediaChip(media: player.media),
                          ],
                        )
                      else
                        Text(
                          'Cat: ${player.categoria}ª ${player.sesso}',
                          style: TextStyle(
                            color: AppColors.textDisabled,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                ...actions,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Media voto compatta: usa la scala colori unica, `null` ⇒ S.V.
class _MediaChip extends StatelessWidget {
  const _MediaChip({required this.media});

  final double? media;

  @override
  Widget build(BuildContext context) {
    final colore = scoreColor(media);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 1,
      ),
      decoration: BoxDecoration(
        color: colore.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        media == null ? 'S.V.' : media!.toStringAsFixed(1),
        style: TextStyle(
          color: colore,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
