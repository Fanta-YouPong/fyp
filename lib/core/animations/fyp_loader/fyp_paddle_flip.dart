import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'fyp_loader_spec.dart';

/// Trasformazione del ribaltamento della racchetta, isolata dal widget perché
/// è la parte geometricamente più delicata e va verificata senza montare nulla.
///
/// La racchetta ruota attorno al proprio manico, il cui asse giace a 22,5°
/// orari sullo schermo. Il pacchetto documenta il modello come compressione
/// dell'asse perpendicolare di `|cos theta|`; qui usiamo la forma tridimensionale
/// equivalente — allineamento dell'asse, `rotateX`, ritorno — che con
/// [FypLoaderSpec.perspective] a 0 degenera **esattamente** nel modello
/// ortografico documentato, e con un valore piccolo aggiunge lo scorcio reale.
///
/// L'angolo efficace usa `|cos theta|` e non `cos theta` con segno: fronte e
/// retro condividono la stessa identica maschera alpha (differenza verificata:
/// 0 pixel), quindi il retro NON è la sagoma specchiata. Un ribaltamento con
/// segno produrrebbe un doppio specchiamento e disallineerebbe il manico.
class FypPaddleFlip {
  FypPaddleFlip._();

  /// Inclinazione oltre la quale la racchetta sarebbe più sottile del minimo
  /// consentito e sparirebbe per un frame.
  static final double _maxTilt = math.acos(FypLoaderSpec.minPerpendicularScale);

  /// Scala dell'asse perpendicolare al manico: `max(|cos theta|, 0.035)`.
  ///
  /// È la forma ortografica del modello; la matrice 3D produce la stessa
  /// compressione.
  static double perpendicularScale(double thetaDegrees) {
    final c = math.cos(thetaDegrees * math.pi / 180).abs();
    return math.max(c, FypLoaderSpec.minPerpendicularScale);
  }

  /// Angolo effettivo di `rotateX`, in radianti: ripiegato attorno ai 90° e
  /// limitato in modo che la compressione non scenda sotto il minimo.
  static double effectiveTilt(double thetaDegrees) {
    final folded = thetaDegrees <= 90 ? thetaDegrees : 180 - thetaDegrees;
    return math.min(folded * math.pi / 180, _maxTilt);
  }

  /// Matrice del ribaltamento, da applicare attorno al pivot normalizzato
  /// (0,5, 0,5) — cioè con `Transform(alignment: Alignment.center)`.
  static Matrix4 matrix(double thetaDegrees) {
    final axis = FypLoaderSpec.axisDegrees * math.pi / 180;
    return Matrix4.identity()
      ..setEntry(3, 2, FypLoaderSpec.perspective)
      ..rotateZ(axis)
      ..rotateX(effectiveTilt(thetaDegrees))
      ..rotateZ(-axis);
  }
}
