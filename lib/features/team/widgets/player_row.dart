import 'package:flutter/material.dart';
import '../../../core/models/player_model.dart';
import '../../../core/theme/app_colors.dart';

/// Riga giocatore condivisa tra pagina squadra, selettore e sheet di
/// scambio: avatar, nome, categoria e azioni parametriche a destra.
/// Con [onTap] l'intera riga è tappabile; [selected] usa il linguaggio
/// verde delle card selezionate del Mercato (sfondo tenue + bordo).
class PlayerRow extends StatelessWidget {
  final PlayerModel player;
  final List<Widget> actions;
  final int? orderIndex;
  final bool selected;
  final VoidCallback? onTap;

  const PlayerRow({
    super.key,
    required this.player,
    this.actions = const [],
    this.orderIndex,
    this.selected = false,
    this.onTap,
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
