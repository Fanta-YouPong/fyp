import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/models/giornata_score_model.dart';

/// Card "Ultima Giornata": mostra il punteggio reale dell'ultimo score
/// calcolato. Se non esiste alcuno score, la card non viene renderizzata.
class LastMatchdayCard extends StatefulWidget {
  final String uid;
  final Future<GiornataScoreModel?> Function()? loadScore;
  final ValueChanged<String>? onOpenMatchday;
  const LastMatchdayCard({
    super.key,
    required this.uid,
    this.loadScore,
    this.onOpenMatchday,
  });

  @override
  State<LastMatchdayCard> createState() => _LastMatchdayCardState();
}

class _LastMatchdayCardState extends State<LastMatchdayCard> {
  late Future<GiornataScoreModel?> _scoreFuture;

  @override
  void initState() {
    super.initState();
    _scoreFuture = _loadScore();
  }

  @override
  void didUpdateWidget(LastMatchdayCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid || oldWidget.loadScore != widget.loadScore) {
      _scoreFuture = _loadScore();
    }
  }

  Future<GiornataScoreModel?> _loadScore() => widget.loadScore?.call() ?? _lastScore();

  Future<GiornataScoreModel?> _lastScore() async {
    final snap = await FirebaseFirestore.instance
        .collection('users')
        .doc(widget.uid)
        .collection('scores')
        .orderBy('calcolatoAt', descending: true)
        .limit(1)
        .get();
    if (snap.docs.isEmpty) return null;
    return GiornataScoreModel.fromFirestore(snap.docs.first);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<GiornataScoreModel?>(
      future: _scoreFuture,
      builder: (context, snapshot) {
        final score = snapshot.data;
        if (score == null) return const SizedBox.shrink(); // nascosta se assente
        final segno = score.punti >= 0 ? '+ ' : '- ';
        final valore = score.punti.abs().toStringAsFixed(1);
        return Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: _lastMatchdayButton(InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              if (widget.onOpenMatchday != null) {
                widget.onOpenMatchday!(score.giornataId);
                return;
              }
              context.go('/team?giornata=${Uri.encodeQueryComponent(score.giornataId)}');
            },
            child: Ink(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Colors.green.shade50, shape: BoxShape.circle),
                    child: Icon(Icons.trending_up_rounded, color: Colors.green.shade600, size: 28),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text('Ultima Giornata', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black87)),
                        Text('Tocca per il dettaglio', style: TextStyle(color: Colors.grey, fontSize: 13)),
                      ],
                    ),
                  ),
                  Text('$segno$valore', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 24, color: Colors.green.shade600)),
                  const SizedBox(width: 8),
                  Icon(Icons.chevron_right_rounded, color: Colors.grey.shade400),
                ],
              ),
            ),
          )),
        );
      },
    );
  }
}

Widget _lastMatchdayButton(Widget child) => Semantics(
      key: const Key('last-matchday-card-action'),
      button: true,
      child: child,
    );
