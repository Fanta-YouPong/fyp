import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../leaderboard/services/leaderboard_service.dart';

/// Card "Posizione" con rank reale. Fetch una sola volta per [punteggio]
/// (evita refetch a ogni rebuild dello StreamBuilder genitore).
class RankInfoCard extends StatefulWidget {
  final double punteggio;
  const RankInfoCard({super.key, required this.punteggio});

  @override
  State<RankInfoCard> createState() => _RankInfoCardState();
}

class _RankInfoCardState extends State<RankInfoCard> {
  final LeaderboardService _service = LeaderboardService();
  late Future<int> _rankFuture;

  @override
  void initState() {
    super.initState();
    _rankFuture = _service.getUserRank(widget.punteggio);
  }

  @override
  void didUpdateWidget(RankInfoCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.punteggio != widget.punteggio) {
      _rankFuture = _service.getUserRank(widget.punteggio);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<int>(
      future: _rankFuture,
      builder: (context, snapshot) {
        final value = snapshot.hasData ? '${snapshot.data}°' : '—';
        return GestureDetector(
          onTap: () => context.go('/leaderboard'),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.leaderboard_rounded, color: AppColors.electricBlue, size: 28),
                const SizedBox(height: 12),
                Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.black87)),
                Text('Posizione', style: TextStyle(fontSize: 14, color: Colors.grey.shade600)),
              ],
            ),
          ),
        );
      },
    );
  }
}
