import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';

/// Taglia della pastiglia di variazione.
///
/// Non è una scala libera: `sm` è la variazione che accompagna un numero in
/// una card o in una riga, `md` è quella che sta accanto al totale di giornata
/// sulla card di comando, dove deve reggere il confronto con una cifra da 46.
enum DeltaChipSize { sm, md }

/// Variazione di posizione in classifica: freccia + numero, in cifre tabulari.
///
/// **Lo zero non si nasconde.** Una posizione invariata è un'informazione, e
/// far sparire la pastiglia farebbe sembrare che il dato manchi. A zero la
/// pastiglia è neutra e scrive `–`.
///
/// **Il colore non è mai l'unico segnale**: accanto alla tinta c'è sempre la
/// freccia (`▲` / `▼` / `–`) e la cifra. Le frecce sono caratteri e non icone
/// perché appartengono al numero, non all'interfaccia: il design system le
/// elenca fra i segni che «compaiono nei numeri».
///
/// [onBrand] cambia l'intera coppia di colori, non l'opacità: sopra il navy i
/// fondi tenui chiari sparirebbero e l'inchiostro scuro non si leggerebbe.
class DeltaChip extends StatelessWidget {
  const DeltaChip({
    super.key,
    required this.value,
    this.label,
    this.size = DeltaChipSize.sm,
    this.onBrand = false,
  });

  /// Posizioni guadagnate (positivo) o perse (negativo).
  final int value;

  /// Etichetta a destra della cifra (`POSIZIONI`). In Manrope, non in Archivo:
  /// è una parola, non un numero.
  final String? label;

  final DeltaChipSize size;

  /// `true` quando la pastiglia sta sopra la superficie navy di comando.
  final bool onBrand;

  ({Color fondo, Color inchiostro}) get _tono {
    if (value > 0) {
      return onBrand
          ? (fondo: AppColors.successBright, inchiostro: AppColors.brandDark)
          : (fondo: AppColors.successSoft, inchiostro: AppColors.successInk);
    }
    if (value < 0) {
      return onBrand
          ? (fondo: AppColors.onBrandVeil, inchiostro: Colors.white)
          : (fondo: AppColors.errorSoft, inchiostro: AppColors.errorInk);
    }
    return onBrand
        ? (fondo: AppColors.onBrandVeil, inchiostro: AppColors.onBrandMuted)
        : (fondo: AppColors.surfaceDim, inchiostro: AppColors.textTertiary);
  }

  String get _freccia => value > 0
      ? '▲'
      : value < 0
      ? '▼'
      : '–';

  @override
  Widget build(BuildContext context) {
    final grande = size == DeltaChipSize.md;
    final tono = _tono;
    final testo = AppNumeric.delta.copyWith(
      color: tono.inchiostro,
      fontSize: grande ? 13 : 11,
      letterSpacing: grande ? 0.52 : 0, // .04em a 13px
    );

    return Container(
      height: grande ? 32 : 20,
      padding: EdgeInsets.symmetric(horizontal: grande ? 12 : 6),
      decoration: BoxDecoration(
        color: tono.fondo,
        borderRadius: BorderRadius.circular(AppRadius.xs),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(_freccia, style: testo.copyWith(fontSize: grande ? 11 : 9)),
          const SizedBox(width: AppSpacing.xs),
          Text('${value.abs()}', style: testo),
          if (label != null) ...[
            const SizedBox(width: AppSpacing.xs),
            Text(
              label!,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: grande ? 13 : 11,
                letterSpacing: grande ? 0.52 : 0,
                height: 1,
                color: tono.inchiostro,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
