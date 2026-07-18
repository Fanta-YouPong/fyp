import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/schieramento_window.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/date_format_it.dart';
import '../../../core/widgets/finestra_builder.dart';

/// Card della prossima giornata: countdown e stato del bottone derivano
/// dalla FINESTRA DI SCHIERAMENTO (blocco a dataInizio−15min, regola
/// ufficiale) — la stessa fonte di verità di pagina Squadra e banner
/// home, così le UI non si contraddicono mai. FinestraBuilder porta già
/// stream del calendario e tick al minuto per il countdown.
class NextMatchdayCard extends StatelessWidget {
  const NextMatchdayCard({super.key});

  @override
  Widget build(BuildContext context) {
    return FinestraBuilder(
      builder: (context, finestra) {
        if (finestra.giornataTarget == null) return _emptyState(context);
        return _matchdayCard(context, finestra);
      },
    );
  }

  Widget _matchdayCard(BuildContext context, FinestraSchieramento finestra) {
    final giornata = finestra.giornataTarget!;
    final aperta = finestra.aperta;
    final termine = finestra.termine;
    // A finestra chiusa la giornata NON è necessariamente iniziata (chiude
    // 15 minuti prima): "Bloccata" è sempre vero, "In corso" no.
    final statoChip = aperta && termine != null
        ? 'tra ${formatCountdown(termine.difference(DateTime.now()))}'
        : 'Bloccata';
    final sottotitolo = aperta
        ? (termine == null
              ? 'Scadenza da definire'
              : 'Si blocca ${formatScadenzaIt(termine)}')
        : (finestra.prossimaApertura == null
              ? 'Giornata in corso'
              : 'Riapre ${formatScadenzaIt(finestra.prossimaApertura!)}');
    return Semantics(
      label: 'Giornata ${giornata.numero}: $sottotitolo',
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.xl),
        decoration: BoxDecoration(
          color: AppColors.brandDark,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Giornata ${giornata.numero}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        aperta ? Icons.timer_outlined : Icons.lock_rounded,
                        color: Colors.white,
                        size: 16,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        statoChip,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              sottotitolo,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.85),
                fontSize: 14,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: aperta ? () => context.go('/team') : null,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.brandDark,
                  disabledBackgroundColor: Colors.white.withValues(alpha: 0.25),
                  disabledForegroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 48),
                ),
                child: Text(
                  aperta ? 'Schiera la formazione' : 'Formazione bloccata',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.event_busy_rounded,
            color: AppColors.textDisabled,
            size: 28,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              'Calendario in arrivo: nessuna giornata in programma.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}
