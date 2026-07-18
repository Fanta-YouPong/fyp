import 'package:flutter/material.dart';

import '../../../core/models/schieramento_window.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/date_format_it.dart';

/// Barra della scadenza SEMPRE visibile durante composizione e modifica:
/// l'utente che sta scegliendo i giocatori vede quanto tempo gli resta.
/// Sotto le 24 ore il tono passa ad "attenzione".
class DeadlineBanner extends StatelessWidget {
  final FinestraSchieramento finestra;

  const DeadlineBanner({super.key, required this.finestra});

  @override
  Widget build(BuildContext context) {
    final termine = finestra.termine;
    if (!finestra.aperta || termine == null) return const SizedBox.shrink();

    final remaining = termine.difference(DateTime.now());
    final urgent = remaining < const Duration(hours: 24);
    final color = urgent ? AppColors.warning : AppColors.brandDark;
    final background = urgent ? AppColors.warningSoft : AppColors.brandBlueSoft;
    final giornata = finestra.giornataTarget;

    return Semantics(
      label:
          'Scadenza formazione: ${formatScadenzaIt(termine)}, '
          'tra ${formatCountdown(remaining)}',
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          0,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Row(
          children: [
            Icon(Icons.timer_outlined, size: 18, color: color),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                '${giornata != null ? 'Giornata ${giornata.numero} · ' : ''}'
                'si blocca ${formatScadenzaIt(termine)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'tra ${formatCountdown(remaining)}',
              style: TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
