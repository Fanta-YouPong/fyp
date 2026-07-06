import 'package:flutter/material.dart';
import '../../../core/models/player_model.dart';
import '../../../core/theme/app_colors.dart';

/// Riga giocatore condivisa tra pagina squadra, selettore e sheet di
/// scambio: avatar, nome, categoria e azioni parametriche a destra.
class PlayerRow extends StatelessWidget {
  final PlayerModel player;
  final List<Widget> actions;
  final int? orderIndex;

  const PlayerRow({
    super.key,
    required this.player,
    this.actions = const [],
    this.orderIndex,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 5,
              offset: const Offset(0, 2))
        ],
      ),
      child: Row(
        children: [
          if (orderIndex != null) ...[
            SizedBox(
                width: 24,
                child: Text('$orderIndexº',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: Colors.black54, fontWeight: FontWeight.bold))),
            const SizedBox(width: 8),
          ],
          CircleAvatar(
              backgroundImage: NetworkImage(player.avatarUrl),
              backgroundColor: AppColors.electricBlue.withValues(alpha: 0.1)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(player.nome,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.black87,
                        fontWeight: FontWeight.bold,
                        fontSize: 15)),
                Text('Cat: ${player.categoria}ª ${player.sesso}',
                    style:
                        TextStyle(color: Colors.grey.shade500, fontSize: 12)),
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}
