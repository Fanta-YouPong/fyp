import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Tono dell'arco dell'anello.
enum BudgetRingTone { successo, avviso, errore, neutro }

/// **Anello di completamento della rosa**: quanti slot su quanti.
///
/// L'arco **è un dato**, non una decorazione: conta il valore che mostra, non
/// la tecnica con cui è disegnato. Il design system lo esprime con un
/// `conic-gradient` CSS, che Flutter non ha; qui è un arco disegnato a mano —
/// scostamento di piattaforma già registrato in `docs/design-deviations.md`.
///
/// Il numero al centro è comunque scritto: un anello senza cifra costringe a
/// stimare un angolo, e il colore non è mai l'unico segnale.
class BudgetRing extends StatelessWidget {
  const BudgetRing({
    super.key,
    required this.filled,
    required this.total,
    this.tone = BudgetRingTone.successo,
    this.size = 78,
    this.onBrand = true,
    this.caption,
  });

  final int filled;
  final int total;
  final BudgetRingTone tone;
  final double size;

  /// `true` quando l'anello sta sopra la superficie navy: cambia la traccia e
  /// il fondo del disco interno.
  final bool onBrand;

  /// Didascalia sotto la cifra. Default: «di N».
  final String? caption;

  Color get _arco => switch (tone) {
    BudgetRingTone.successo =>
      onBrand ? AppColors.successBright : AppColors.successInk,
    BudgetRingTone.avviso => AppColors.warning,
    BudgetRingTone.errore => AppColors.error,
    BudgetRingTone.neutro => AppColors.silver,
  };

  @override
  Widget build(BuildContext context) {
    final frazione = total > 0 ? (filled / total).clamp(0.0, 1.0) : 0.0;
    final spessore = (size * 0.115).roundToDouble();
    return Semantics(
      label: '$filled slot su $total',
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(
            frazione: frazione,
            arco: _arco,
            traccia: onBrand ? AppColors.onBrandVeil : AppColors.ringTrack,
            spessore: spessore,
          ),
          // `FittedBox` in riduzione: l'anello ha un diametro fisso, e con il
          // testo di sistema al 200% cifra e didascalia ne uscivano. Il
          // margine e' lo spessore dell'arco, cosi' il testo non lo copre.
          child: Padding(
            padding: EdgeInsets.all(spessore),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$filled',
                    style: AppNumeric.price.copyWith(
                      fontSize: (size * 0.28).roundToDouble(),
                      color: onBrand ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    caption ?? 'di $total',
                    style: TextStyle(
                      fontSize: (size * 0.13).roundToDouble(),
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                      color: onBrand
                          ? AppColors.onBrandMuted
                          : AppColors.textTertiary,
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

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.frazione,
    required this.arco,
    required this.traccia,
    required this.spessore,
  });

  final double frazione;
  final Color arco;
  final Color traccia;
  final double spessore;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(
      spessore / 2,
      spessore / 2,
      size.width - spessore,
      size.height - spessore,
    );
    final base = Paint()
      ..color = traccia
      ..style = PaintingStyle.stroke
      ..strokeWidth = spessore;
    canvas.drawArc(rect, 0, 2 * math.pi, false, base);

    if (frazione <= 0) return;
    final avanzamento = Paint()
      ..color = arco
      ..style = PaintingStyle.stroke
      ..strokeWidth = spessore
      ..strokeCap = StrokeCap.round;
    // Parte da mezzogiorno e gira in senso orario, come si legge un quadrante.
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * frazione,
      false,
      avanzamento,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.frazione != frazione ||
      old.arco != arco ||
      old.traccia != traccia ||
      old.spessore != spessore;
}
