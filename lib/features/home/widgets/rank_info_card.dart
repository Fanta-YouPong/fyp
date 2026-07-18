import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/metric_card.dart';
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
        return MetricCard(
          icon: Icons.leaderboard_rounded,
          value: value,
          label: 'Posizione',
          onTap: () => context.go('/leaderboard'),
        );
      },
    );
  }
}
