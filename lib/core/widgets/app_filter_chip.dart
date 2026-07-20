import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Chip di filtro dell'app, con lo stesso aspetto ovunque.
///
/// Prima Rosa e Migliori giocatori usavano ChoiceChip e FilterChip grezzi con
/// colori impostati caso per caso, quindi lo stato "selezionato" era diverso da
/// una schermata all'altra. Qui la selezione è un pieno tenue di marca con
/// bordo pieno: leggibile a colpo d'occhio, e distinta dal non selezionato
/// (superficie neutra, bordo sottile) senza affidarsi al solo colore — cambia
/// anche lo spessore del bordo e il peso del testo, per chi distingue male le
/// tinte.
class AppFilterChip extends StatelessWidget {
  const AppFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.enabled = true,
  });

  final String label;
  final bool selected;

  /// `null` per disabilitare (es. le categorie finché non si sceglie il sesso).
  /// Uno stato disabilitato esplicito è meglio di una chip che sembra premibile
  /// e non fa nulla.
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final attivabile = enabled && onTap != null;
    final Color sfondo;
    final Color bordo;
    final Color testo;

    if (!attivabile) {
      sfondo = AppColors.surfaceDim;
      bordo = AppColors.border;
      testo = AppColors.textDisabled;
    } else if (selected) {
      sfondo = AppColors.brandBlueSoft;
      bordo = AppColors.brandBlue;
      testo = AppColors.brandBlue;
    } else {
      sfondo = AppColors.surface;
      bordo = AppColors.border;
      testo = AppColors.textSecondary;
    }

    return Semantics(
      button: true,
      selected: selected,
      enabled: attivabile,
      label: label,
      child: Material(
        color: sfondo,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          onTap: attivabile ? onTap : null,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: bordo, width: selected ? 1.6 : 1),
            ),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected) ...[
                  const Icon(
                    Icons.check_rounded,
                    size: 16,
                    color: AppColors.brandBlue,
                  ),
                  const SizedBox(width: 5),
                ],
                Text(
                  label,
                  style: TextStyle(
                    color: testo,
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
