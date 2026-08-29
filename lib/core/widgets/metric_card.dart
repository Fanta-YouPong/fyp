import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import 'delta_chip.dart';

/// Card metrica: **etichetta sopra, cifra, riga di contesto sotto**.
///
/// L'ordine non è decorativo. Prima c'era una fila di icone in cima e
/// l'etichetta in fondo, sotto il numero: la card si leggeva dal basso, e due
/// card affiancate mostravano due icone diverse come prima cosa invece dei due
/// dati che si stanno confrontando. Nel design system l'etichetta apre — dice
/// *di che numero si tratta* — la cifra è il centro, e la riga di contesto
/// chiude con la scala su cui leggerla («su 1.204», «6 giornate»).
///
/// Tre ruoli tipografici distinti, non tre dimensioni dello stesso:
/// - la CIFRA è in Archivo ([AppNumeric.price]) con cifre tabulari;
/// - l'UNITÀ (`PT`, `CR`) è micro-dato di sistema ([AppTypography.technical]),
///   non parte del numero;
/// - l'ETICHETTA è nello slot `label` maiuscoletto, che il widget applica da
///   sé perché la regola non dipenda da come ogni chiamante scrive la stringa.
///
/// L'icona è stata rimossa: nel design system la card metrica non ne ha. Il
/// chevron resta, e solo quando [onTap] c'è davvero — una card che porta
/// altrove deve dirlo, e l'icona da sola non è un'affordance.
class MetricCard extends StatelessWidget {
  /// La CIFRA, e soltanto quella: niente unità di misura saldata dentro.
  final String value;

  /// Unità di misura (`PT`, `CR`).
  final String? unit;

  /// Etichetta della metrica, in sentence case: la rende MAIUSCOLA il widget.
  final String label;

  /// Riga di contesto sotto la cifra: la scala su cui leggerla.
  final String? sub;

  /// Variazione da mostrare accanto alla cifra. `null` ⇒ nessuna pastiglia:
  /// **non si scrive uno zero quando il dato non c'è** — zero significa
  /// «invariato», che è un'altra cosa.
  final int? delta;

  /// La cifra passa all'inchiostro di brand: è la metrica principale della
  /// coppia. Una sola per riga, altrimenti non è più principale.
  final bool brand;

  final VoidCallback? onTap;

  const MetricCard({
    super.key,
    required this.value,
    required this.label,
    this.unit,
    this.sub,
    this.delta,
    this.brand = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label.toUpperCase(),
                      style: testo.labelSmall?.copyWith(
                        color: AppColors.textTertiary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (onTap != null)
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.textDisabled,
                      size: 18,
                    ),
                ],
              ),
              const SizedBox(height: 6),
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
                        color: brand
                            ? AppColors.brandDark
                            : Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                  if (unit != null) ...[
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      unit!,
                      style: AppTypography.technical.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                  if (delta != null) ...[
                    const SizedBox(width: AppSpacing.sm),
                    DeltaChip(value: delta!),
                  ],
                ],
              ),
              if (sub != null) ...[
                const SizedBox(height: 6),
                Text(
                  sub!,
                  style: testo.bodySmall?.copyWith(
                    color: AppColors.textTertiary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
