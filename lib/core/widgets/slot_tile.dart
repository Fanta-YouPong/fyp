import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import 'dashed_border.dart';

/// Stato di un contatore di slot.
enum SlotTileState {
  /// Quota raggiunta.
  completo,

  /// La categoria su cui si sta lavorando adesso.
  attivo,

  /// Mancano ancora atleti.
  incompleto,

  /// Nessuno slot ancora riempito.
  vuoto,
}

/// **Contatore di slot per categoria**: quanti ne hai su quanti ne servono.
///
/// Il numero è sempre scritto per esteso (`8/10`), mai un solo valore da
/// interpretare e mai una barra senza cifre: il colore non è l'unico segnale,
/// e qui il segnale principale è proprio il rapporto.
///
/// `attivo` è l'unico stato che usa la superficie navy. Se due tessere fossero
/// attive insieme la schermata avrebbe due blocchi scuri: chi le compone ne
/// tiene una sola.
class SlotTile extends StatelessWidget {
  const SlotTile({
    super.key,
    required this.filled,
    required this.total,
    required this.label,
    this.state = SlotTileState.incompleto,
    this.onTap,
  });

  final int filled;
  final int total;

  /// Sigla della categoria (`1ª`…`4ª`).
  final String label;

  final SlotTileState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (fondo, inchiostro) = switch (state) {
      SlotTileState.completo => (AppColors.successSoft, AppColors.successInk),
      SlotTileState.attivo => (AppColors.brandDark, Colors.white),
      SlotTileState.incompleto => (AppColors.warningSoft, AppColors.warningInk),
      SlotTileState.vuoto => (AppColors.surface, AppColors.textTertiary),
    };

    final contenuto = Container(
      constraints: const BoxConstraints(minHeight: AppLayout.minTouchTarget),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '$filled/$total',
            style: AppNumeric.rank.copyWith(color: inchiostro),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.22, // .02em a 11px
              height: 1.2,
              color: state == SlotTileState.attivo
                  ? AppColors.onBrandMuted
                  : inchiostro,
            ),
          ),
        ],
      ),
    );

    final tessera = state == SlotTileState.vuoto
        ? DashedBorder(child: contenuto)
        : contenuto;

    final semantica = Semantics(
      label: '$label: $filled slot su $total',
      excludeSemantics: true,
      button: onTap != null,
      child: tessera,
    );

    if (onTap == null) return semantica;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: semantica,
      ),
    );
  }
}
