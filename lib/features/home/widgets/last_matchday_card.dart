import 'package:flutter/material.dart';

import '../../../core/models/giornata_score_model.dart';
import '../../../core/services/scores_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../last_matchday_page.dart';

/// Card "Ultima giornata": punteggio reale dell'ultimo score calcolato.
/// Se non esiste alcuno score, la card non viene renderizzata.
class LastMatchdayCard extends StatefulWidget {
  final String uid;
  const LastMatchdayCard({super.key, required this.uid});

  @override
  State<LastMatchdayCard> createState() => _LastMatchdayCardState();
}

class _LastMatchdayCardState extends State<LastMatchdayCard> {
  late Future<GiornataScoreModel?> _scoreFuture;

  @override
  void initState() {
    super.initState();
    _scoreFuture = ScoresService().lastScore(widget.uid);
  }

  @override
  void didUpdateWidget(LastMatchdayCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) {
      _scoreFuture = ScoresService().lastScore(widget.uid);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<GiornataScoreModel?>(
      future: _scoreFuture,
      builder: (context, snapshot) {
        final score = snapshot.data;
        if (score == null) {
          return const SizedBox.shrink(); // nascosta se assente
        }
        final positivo = score.punti >= 0;
        final colore = positivo ? AppColors.success : AppColors.error;
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
          child: Material(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              onTap: () {
                Navigator.of(context, rootNavigator: true).push(
                  MaterialPageRoute(
                    builder: (_) => LastMatchdayPage(score: score),
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: positivo
                            ? AppColors.successSoft
                            : AppColors.errorSoft,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        positivo
                            ? Icons.trending_up_rounded
                            : Icons.trending_down_rounded,
                        color: colore,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ultima giornata',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Tocca per il dettaglio dei voti',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Text(
                      score.punti.toStringAsFixed(1),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 24,
                        color: colore,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.textDisabled,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
