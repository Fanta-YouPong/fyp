import 'package:flutter/material.dart';

import '../theme/score_colors.dart';
import '../theme/app_tokens.dart';

/// Badge del punteggio/voto con la scala colori ufficiale FYP.
///
/// [value] null ⇒ "SV" (senza voto). Il colore NON è mai l'unico segnale:
/// il numero è sempre visibile e la semantica è esplicita per gli screen
/// reader. [caption] opzionale chiarisce la natura del dato (es. "Media").
class VoteBadge extends StatelessWidget {
  final double? value;
  final String? caption;
  final bool compact;

  const VoteBadge({
    super.key,
    required this.value,
    this.caption,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    final color = scoreColor(value);
    final label = value == null ? 'S.V.' : value.toStringAsFixed(1);
    final semantics = StringBuffer(caption ?? 'Voto')
      ..write(' ')
      ..write(value == null ? 'senza voto' : label);

    return Semantics(
      label: semantics.toString(),
      excludeSemantics: true,
      child: Container(
        constraints: BoxConstraints(minWidth: compact ? 40 : 52),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? AppSpacing.sm : AppSpacing.md,
          vertical: compact ? AppSpacing.xs : AppSpacing.sm,
        ),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w800,
                fontSize: compact ? 14 : 17,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (caption != null)
              Text(
                caption!,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w600,
                  fontSize: 10,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
