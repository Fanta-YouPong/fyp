import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Tinte della «scena di marca»: le schermate a tutto schermo sul blu del
/// marchio (avvio, aggiornamento obbligatorio).
///
/// Lo sfondo è lo stesso gradiente dello splash nativo, così passare da una
/// all'altra non produce lampi. Stanno nel tema perché i widget non leggano
/// `AppColors` da sé.
abstract final class BrandScene {
  static const Gradient sfondo = RadialGradient(
    radius: 0.9,
    colors: [AppColors.loaderBgCenter, AppColors.loaderBgEdge],
  );

  /// Testo principale sul blu.
  static const Color inchiostro = AppColors.surface;

  /// Testo secondario sul blu.
  static const Color inchiostroTenue = AppColors.onBrandMuted;

  /// Righe tecniche, le meno importanti.
  static const Color inchiostroDebole = AppColors.onBrandFaint;

  /// Riquadri traslucidi sopra lo sfondo.
  static const Color riquadro = Color(0x1AFFFFFF);
  static const Color bordoRiquadro = Color(0x26FFFFFF);

  /// Pulsante principale: bianco pieno con testo blu marchio.
  static const Color azione = AppColors.surface;
  static const Color suAzione = AppColors.brandDark;

  /// Spunta delle novità.
  static const Color spunta = AppColors.successBright;
}
