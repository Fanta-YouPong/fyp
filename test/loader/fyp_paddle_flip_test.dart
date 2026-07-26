import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/animations/fyp_loader/fyp_loader_spec.dart';
import 'package:fyp/core/animations/fyp_loader/fyp_paddle_flip.dart';

const double _axis = FypLoaderSpec.axisDegrees * math.pi / 180;

/// Versore perpendicolare all'asse del manico: è la direzione che l'occhio
/// legge come spessore della racchetta.
final Offset _perpendicular = Offset(-math.sin(_axis), math.cos(_axis));

/// Versore lungo l'asse del manico.
final Offset _along = Offset(math.cos(_axis), math.sin(_axis));

double _projectedLength(double theta, Offset direction) {
  final m = FypPaddleFlip.matrix(theta);
  final origin = MatrixUtils.transformPoint(m, Offset.zero);
  return (MatrixUtils.transformPoint(m, direction) - origin).distance;
}

void main() {
  group('scala perpendicolare', () {
    test('vale 1 alle facce piene', () {
      expect(FypPaddleFlip.perpendicularScale(0), closeTo(1.0, 0.0001));
      expect(FypPaddleFlip.perpendicularScale(180), closeTo(1.0, 0.0001));
    });

    test('segue |cos theta| nelle zone intermedie', () {
      for (final theta in [30.0, 60.0, 120.0, 150.0]) {
        expect(
          FypPaddleFlip.perpendicularScale(theta),
          closeTo(math.cos(theta * math.pi / 180).abs(), 0.0001),
          reason: 'theta = $theta',
        );
      }
    });

    test('non scende sotto il minimo a 90°', () {
      expect(
        FypPaddleFlip.perpendicularScale(90),
        FypLoaderSpec.minPerpendicularScale,
      );
    });

    test('è simmetrica attorno ai 90°', () {
      for (var d = 0.0; d <= 90; d += 1) {
        expect(
          FypPaddleFlip.perpendicularScale(90 - d),
          closeTo(FypPaddleFlip.perpendicularScale(90 + d), 0.0001),
          reason: 'scostamento $d',
        );
      }
    });
  });

  group('inclinazione efficace', () {
    test('si ripiega attorno ai 90° perché il retro non è specchiato', () {
      expect(
        FypPaddleFlip.effectiveTilt(60),
        closeTo(FypPaddleFlip.effectiveTilt(120), 0.0001),
      );
      expect(FypPaddleFlip.effectiveTilt(0), 0);
      expect(FypPaddleFlip.effectiveTilt(180), 0);
    });

    test('è limitata in modo da rispettare la scala minima', () {
      final maxTilt = math.acos(FypLoaderSpec.minPerpendicularScale);
      for (var theta = 0.0; theta <= 180; theta += 0.5) {
        expect(
          FypPaddleFlip.effectiveTilt(theta),
          lessThanOrEqualTo(maxTilt + 1e-9),
        );
      }
    });
  });

  group('matrice', () {
    test('non comprime nulla alle facce piene', () {
      expect(_projectedLength(0, _perpendicular), closeTo(1.0, 0.001));
      expect(_projectedLength(180, _perpendicular), closeTo(1.0, 0.001));
    });

    test('comprime come |cos theta| nelle zone intermedie', () {
      // Con vettori unitari la divisione prospettica è trascurabile: qui si
      // verifica che il modello 3D coincida con quello ortografico documentato.
      for (final theta in [30.0, 60.0, 120.0, 150.0]) {
        expect(
          _projectedLength(theta, _perpendicular),
          closeTo(math.cos(theta * math.pi / 180).abs(), 0.002),
          reason: 'theta = $theta',
        );
      }
    });

    test('a 90° resta una traccia visibile invece di sparire', () {
      final thickness = _projectedLength(90, _perpendicular);
      expect(thickness, greaterThan(0.03));
      expect(thickness, lessThan(0.05));
    });

    test('non trasla il pivot', () {
      final origin = MatrixUtils.transformPoint(
        FypPaddleFlip.matrix(45),
        Offset.zero,
      );
      expect(origin.distance, closeTo(0, 1e-9));
    });

    test('non altera la forma del manico', () {
      for (final theta in [0.0, 45.0, 90.0, 135.0, 180.0]) {
        expect(
          _projectedLength(theta, _along),
          closeTo(1.0, 0.001),
          reason: 'la forma del manico cambia a theta = $theta',
        );
      }
    });

    test('la compressione varia senza scatti', () {
      var previous = _projectedLength(0, _perpendicular);
      for (var theta = 0.5; theta <= 180; theta += 0.5) {
        final current = _projectedLength(theta, _perpendicular);
        expect(
          (current - previous).abs(),
          lessThan(0.02),
          reason: 'scatto a theta = $theta',
        );
        previous = current;
      }
    });

    test('la voce prospettica è davvero attiva alle dimensioni reali', () {
      // Con una sola rotateZ + scale la riga prospettica sarebbe inerte,
      // perché tutti i vertici avrebbero z = 0. Con rotateX i due bordi della
      // racchetta si proiettano a distanze diverse: è lo scorcio.
      final m = FypPaddleFlip.matrix(60);
      final half = _perpendicular * (FypLoaderSpec.paddleCanvas / 2);
      final center = MatrixUtils.transformPoint(m, Offset.zero);
      final near = (MatrixUtils.transformPoint(m, half) - center).distance;
      final far = (MatrixUtils.transformPoint(m, -half) - center).distance;
      expect((near - far).abs(), greaterThan(1.0));
    });
  });
}
