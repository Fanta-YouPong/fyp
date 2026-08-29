import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/widgets/metric_card.dart';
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
        // Attesa e "nessuna posizione" sono stati diversi e vanno distinti:
        // prima erano entrambi "-", quindi durante il caricamento la card
        // affermava che l'utente non era in classifica.
        final String value;
        if (snapshot.connectionState == ConnectionState.waiting) {
          value = '…';
        } else {
          // Nessuna classifica ancora / utente non presente ⇒ "-".
          final rank = snapshot.data;
          value = rank == null ? '-' : '$rank°';
        }
        return MetricCard(
          value: value,
          label: 'Posizione',
          // La metrica principale della coppia: la cifra passa
          // all'inchiostro di brand. Una sola per riga.
          brand: true,
          sub: 'classifica generale',
          onTap: () => context.go('/leaderboard'),
        );
      },
    );
  }
}
