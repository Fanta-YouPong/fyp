import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/models/giornata_score_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';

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
        // Segno, icona e colore derivano dallo STESSO dato: prima il segno
        // seguiva il punteggio ma icona e colore erano fissi in verde, quindi
        // un punteggio negativo si presentava come un miglioramento.
        final positivo = score.punti >= 0;
        final segno = positivo ? '+ ' : '- ';
        final valore = score.punti.abs().toStringAsFixed(1);
        final colore = positivo ? AppColors.success : AppColors.error;
        final coloreSoft =
            positivo ? AppColors.successSoft : AppColors.errorSoft;
        final icona = positivo
            ? Icons.trending_up_rounded
            : Icons.trending_down_rounded;
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
          child: _lastMatchdayButton(InkWell(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            onTap: () {
              if (widget.onOpenMatchday != null) {
                widget.onOpenMatchday!(score.giornataId);
                return;
              }
              context.go(
                '/team?giornata=${Uri.encodeQueryComponent(score.giornataId)}',
              );
            },
            child: Ink(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: coloreSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icona, color: colore, size: 28),
                  ),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ultima Giornata',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          'Tocca per il dettaglio',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '$segno$valore',
                    style: Theme.of(context).textTheme.headlineMedium
                        ?.copyWith(color: colore),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textDisabled,
                  ),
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
