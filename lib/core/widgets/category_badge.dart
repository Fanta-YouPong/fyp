import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// Taglia della sigla di categoria.
enum CategoryBadgeSize {
  /// Micro-sigla dentro una riga o una card compatta: 20 di altezza.
  sm,

  /// Sigla che fa da segno principale a sinistra di una riga: 40×40.
  md,
}

/// Sigla della categoria dell'atleta (`1ª`…`4ª`): fondo tenue della categoria
/// e inchiostro accoppiato.
///
/// L'inchiostro **non** è la tinta: la tinta è quella del dorso della riga e,
/// scritta sul proprio fondo tenue, non regge il contrasto AA. La tripletta
/// tinta / soft / ink è il modello del sistema, non un vezzo.
class CategoryBadge extends StatelessWidget {
  const CategoryBadge({
    super.key,
    required this.categoria,
    this.size = CategoryBadgeSize.sm,
  });

  final int categoria;
  final CategoryBadgeSize size;

  @override
  Widget build(BuildContext context) {
    final c = categoria >= 1 && categoria <= 4 ? categoria : 4;
    final (altezza, largMin, corpo, raggio) = switch (size) {
      CategoryBadgeSize.sm => (20.0, 22.0, 11.0, AppRadius.xs),
      CategoryBadgeSize.md => (40.0, 40.0, 15.0, AppRadius.sm),
    };
    return Semantics(
      label: '$cª categoria',
      excludeSemantics: true,
      child: Container(
        height: altezza,
        constraints: BoxConstraints(minWidth: largMin),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: AppColors.categoriaSoft(c),
          borderRadius: BorderRadius.circular(raggio),
        ),
        child: Center(
          widthFactor: 1,
          child: Text(
            '$cª',
            style: TextStyle(
              color: AppColors.categoriaInk(c),
              fontWeight: FontWeight.w800,
              fontSize: corpo,
              height: 1,
            ),
          ),
        ),
      ),
    );
  }
}
