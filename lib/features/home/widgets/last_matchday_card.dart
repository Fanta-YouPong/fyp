import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/models/giornata_score_model.dart';
import '../../../core/services/scores_repository.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/score_format.dart';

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
  /// `late`: costruire il repository tocca FirebaseFirestore.instance, che in
  /// un widget test non e' inizializzato. Con loadScore iniettato il ramo `??`
  /// non lo raggiunge mai, quindi non deve nemmeno esistere.
  late final ScoresRepository _repo = ScoresRepository();
  late Future<GiornataScoreModel?> _scoreFuture;

  @override
  void initState() {
    super.initState();
    _scoreFuture = _loadScore();
  }

  @override
  void didUpdateWidget(LastMatchdayCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid ||
        oldWidget.loadScore != widget.loadScore) {
      _scoreFuture = _loadScore();
    }
  }

  /// La query locale era identica, riga per riga, a
  /// `ScoresRepository.latestScore`: stessa collection, stesso orderBy,
  /// stesso limit. Duplicarla significava avere due punti da aggiornare
  /// insieme, e la fonte unica delle letture punteggi è il repository.
  Future<GiornataScoreModel?> _loadScore() =>
      widget.loadScore?.call() ?? _repo.latestScore(widget.uid);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<GiornataScoreModel?>(
      future: _scoreFuture,
      builder: (context, snapshot) {
        final score = snapshot.data;
        // Nascosta se assente.
        if (score == null) {
          return const SizedBox.shrink();
        }
        // Segno, icona e colore derivano dallo STESSO dato: prima il segno
        // seguiva il punteggio ma icona e colore erano fissi in verde, quindi
        // un punteggio negativo si presentava come un miglioramento.
        final positivo = score.punti >= 0;
        final segno = positivo ? '+ ' : '- ';
        // Stesso formattatore delle metric card: sulla stessa schermata
        // questo numero stava a pochi pixel dalle pastiglie del voto, che
        // scrivono `13,0`, e leggeva `57.0` col punto.
        final valore = formattaPunti(score.punti.abs());
        final colore = positivo ? AppColors.successInk : AppColors.error;
        final coloreSoft = positivo
            ? AppColors.successSoft
            : AppColors.errorSoft;
        final icona = positivo
            ? Icons.trending_up_rounded
            : Icons.trending_down_rounded;
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
          child: _lastMatchdayButton(
            InkWell(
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
                      style: Theme.of(
                        context,
                      ).textTheme.headlineMedium?.copyWith(color: colore),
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

Widget _lastMatchdayButton(Widget child) => Semantics(
  key: const Key('last-matchday-card-action'),
  button: true,
  child: child,
);
