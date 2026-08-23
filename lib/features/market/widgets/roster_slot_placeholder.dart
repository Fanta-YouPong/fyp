import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/category_badge.dart';
import '../../../core/widgets/dashed_border.dart';

/// Slot di rosa ancora da riempire.
///
/// Prima, con la categoria vuota, restava una scritta grigia al centro di uno
/// schermo bianco: non diceva quanti giocatori servissero né dove sarebbero
/// finiti. Questi riquadri danno alla rosa una forma fin dall'inizio — si
/// vedono i posti da occupare e quanti ne restano — invece di riempire lo
/// spazio per decoro.
///
/// **Contorno tratteggiato**, che nel design system significa una cosa sola:
/// «qui manca qualcuno». Era un bordo pieno su fondo attenuato, cioè il
/// linguaggio di una riga *disabilitata* — e uno slot libero non è disabilitato,
/// è vuoto. La sigla di categoria è quella condivisa: il vincolo da rispettare
/// si legge con lo stesso segno che l'atleta porterà quando arriverà.
///
/// Deliberatamente NON interattivi: l'acquisto passa dal bottone «Scegli» in
/// alto, e uno slot che sembrasse premibile senza esserlo sarebbe peggio di uno
/// slot muto.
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
    final testo = Theme.of(context).textTheme;
    return Semantics(
      label: 'Slot libero $numero di $categoriaª categoria',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: DashedBorder(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppLayout.minTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  CategoryBadge(
                    categoria: categoria,
                    size: CategoryBadgeSize.md,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      numero == 1
                          ? 'Prossimo posto libero'
                          : 'Posto libero · $numero°',
                      style: testo.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textTertiary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
