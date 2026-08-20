import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';

/// Card metrica della dashboard: cifra in evidenza + etichetta.
/// Focusabile e attivabile da tastiera quando [onTap] è presente.
class MetricCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;

  /// La CIFRA, e soltanto quella: niente unità di misura saldata dentro.
  /// L'unità si passa in [unit] e viene resa con un ruolo tipografico diverso.
  final String value;

  /// Unità di misura (`PT`, `CR`): micro-dato di sistema, non parte del
  /// numero. Prima era concatenata a [value] e finiva resa a corpo pieno
  /// insieme alla cifra, che è esattamente ciò che il ruolo tecnico evita.
  final String? unit;

  /// Etichetta della metrica, in sentence case. La rende MAIUSCOLA il widget:
  /// lo slot `label` del design system è maiuscoletto **per funzione**
  /// (`POSIZIONE`, `PUNTEGGIO`), ed è l'unica eccezione al sentence case.
  /// Farlo qui evita che la regola dipenda da come ogni chiamante scrive la
  /// stringa.
  final String label;
  final VoidCallback? onTap;

  const MetricCard({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    this.unit,
    this.iconColor = AppColors.brandBlue,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: iconColor, size: 21),
                  const Spacer(),
                  if (onTap != null)
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.textDisabled,
                      size: 21,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              // La cifra è in Archivo (AppNumeric), non nel textTheme: i
              // numeri sono un asse tipografico a parte, non una variante del
              // testo. `price` è lo slot da metrica di card; `score` (46) è
              // riservato al totale di giornata.
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Flexible(
                    child: Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppNumeric.price.copyWith(
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                  if (unit != null) ...[
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      unit!,
                      style: AppTypography.technical.copyWith(
                        color: Theme.of(context).textTheme.labelSmall?.color,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                label.toUpperCase(),
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
