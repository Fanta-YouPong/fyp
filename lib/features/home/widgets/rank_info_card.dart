import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../leaderboard/services/leaderboard_service.dart';

/// Card "Posizione": mostra la posizione REALE dell'utente dalla classifica
/// generale pubblicata. Finché non c'è un primo calcolo (o l'utente non
/// compare ancora in classifica) mostra "-", mai una posizione inventata
/// da utenti senza punteggio.
class RankInfoCard extends StatefulWidget {
  final String uid;
  const RankInfoCard({super.key, required this.uid});

  @override
  State<RankInfoCard> createState() => _RankInfoCardState();
}

class _RankInfoCardState extends State<RankInfoCard> {
  final LeaderboardService _service = LeaderboardService();
  late Future<int?> _rankFuture;

  @override
  void initState() {
    super.initState();
    _rankFuture = _service.getGeneraleRank(widget.uid);
  }

  @override
  void didUpdateWidget(RankInfoCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) {
      _rankFuture = _service.getGeneraleRank(widget.uid);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<int?>(
      future: _rankFuture,
      builder: (context, snapshot) {
        // Nessuna classifica ancora / utente non presente ⇒ "-".
        final rank = snapshot.data;
        final value = rank == null ? '-' : '$rank°';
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
