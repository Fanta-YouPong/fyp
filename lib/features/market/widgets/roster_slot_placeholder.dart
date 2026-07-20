import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';

/// Slot di rosa ancora da riempire.
///
/// Prima, con la categoria vuota, restava una scritta grigia al centro di uno
/// schermo bianco: non diceva quanti giocatori servissero né dove sarebbero
/// finiti. Questi riquadri danno alla rosa una forma fin dall'inizio — si
/// vedono i posti da occupare e quanti ne restano — invece di riempire lo
/// spazio per decoro.
///
/// Deliberatamente NON interattivi e visivamente più leggeri delle card dei
/// giocatori: bordo tratteggiato, nessuna ombra, nessun ripple. L'acquisto
/// passa dal pulsante "Cerca" in alto, e uno slot che sembrasse premibile
/// senza esserlo sarebbe peggio di uno slot muto.
///
/// Sono compatti (48 px, il minimo tocco del design system) perché una
/// categoria da 10 posti vuoti non deve diventare una pagina da scorrere.
class RosterSlotPlaceholder extends StatelessWidget {
  const RosterSlotPlaceholder({
    super.key,
    required this.categoria,
    required this.numero,
  });

  /// Categoria dello slot, mostrata perché è il vincolo che l'utente deve
  /// rispettare per completare la rosa.
  final int categoria;

  /// Posizione dello slot fra quelli liberi (1 = il prossimo).
  final int numero;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Slot libero $numero di $categoriaª categoria',
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        constraints: const BoxConstraints(minHeight: AppLayout.minTouchTarget),
        decoration: BoxDecoration(
          color: AppColors.surfaceDim,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border, style: BorderStyle.solid),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.person_outline_rounded,
                size: 18,
                color: AppColors.textDisabled,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                'Posto libero · $categoriaª categoria',
                style: const TextStyle(
                  color: AppColors.textDisabled,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
