import 'package:flutter/material.dart';
import '../../../core/models/player_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../bootstrap/app_prefetch.dart';
import '../../team/services/lineup_service.dart';

/// Slider "Top Player" dalla rosa reale dell'utente. Nessun voto disponibile
/// ancora → badge grigio (SV). Ordina per rank migliore, mostra fino a 5.
class TopPlayersSlider extends StatefulWidget {
  final String uid;
  const TopPlayersSlider({super.key, required this.uid});

  @override
  State<TopPlayersSlider> createState() => _TopPlayersSliderState();
}

class _TopPlayersSliderState extends State<TopPlayersSlider> {
  final LineupService _service = LineupService();
  late Future<List<PlayerModel>> _rosterFuture;

  /// Rosa letta durante il loader di avvio: copre l'attesa della Future, così
  /// lo slider non mostra uno spinner appena scoperta la Home.
  List<PlayerModel>? _prefetchedRoster;

  @override
  void initState() {
    super.initState();
    _rosterFuture = _service.getRosterPlayers(widget.uid);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _prefetchedRoster ??= PrefetchScope.maybeOf(context)?.rosterPlayers;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 140,
      child: FutureBuilder<List<PlayerModel>>(
        future: _rosterFuture,
        builder: (context, snapshot) {
          // Come nella Home: `initialData` verrebbe ignorato se il prefetch
          // arrivasse dopo la prima build, quindi il ripiego sta qui.
          final data = snapshot.data ?? _prefetchedRoster;
          if (snapshot.connectionState == ConnectionState.waiting && data == null) {
            return const Center(child: CircularProgressIndicator(color: AppColors.electricBlue));
          }
          final roster = List<PlayerModel>.from(data ?? const <PlayerModel>[])
            ..sort((a, b) => a.rank.compareTo(b.rank));
          final top = roster.take(5).toList();
          if (top.isEmpty) {
            return Align(
              alignment: Alignment.centerLeft,
              child: Text('Nessun giocatore in rosa', style: TextStyle(color: Colors.grey.shade500)),
            );
          }
          return ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: top.length,
            itemBuilder: (context, index) => _playerCard(top[index]),
          );
        },
      ),
    );
  }

  Widget _playerCard(PlayerModel p) {
    const grey = AppColors.voteGrey; // SV = senza voto
    return Container(
      width: 110,
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: AppColors.electricBlue.withValues(alpha: 0.1),
            backgroundImage: p.avatarUrl.isNotEmpty ? NetworkImage(p.avatarUrl) : null,
            child: p.avatarUrl.isEmpty ? const Icon(Icons.person, color: AppColors.electricBlue) : null,
          ),
          const SizedBox(height: 8),
          Text(p.nome, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.black87), overflow: TextOverflow.ellipsis, maxLines: 1),
          Text('${p.categoria}ª Cat', style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: grey.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)),
            child: Text('SV', style: TextStyle(color: grey, fontWeight: FontWeight.bold, fontSize: 12)),
          ),
        ],
      ),
    );
  }
}
