import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/animations/fyp_loader/fyp_loader_spec.dart';

/// Verifiche sulla timeline: sono i vincoli del pacchetto tradotti in
/// asserzioni, e coprono la sostanza dei requisiti senza montare widget.
void main() {
  group('ingresso', () {
    test('la scena entra in dissolvenza da 0,18 a 1,0 entro 150 ms', () {
      expect(FypLoaderSpec.globalOpacity(0), closeTo(0.18, 0.001));
      expect(FypLoaderSpec.globalOpacity(150), closeTo(1.0, 0.001));
      expect(FypLoaderSpec.globalOpacity(1400), closeTo(1.0, 0.001));
    });
  });

  group('ribaltamento', () {
    test('resta a 0° prima dei 560 ms e a 180° dai 1.080 ms', () {
      expect(FypLoaderSpec.flipAngle(0), 0);
      expect(FypLoaderSpec.flipAngle(559), 0);
      expect(FypLoaderSpec.flipAngle(1080), closeTo(180, 0.001));
      expect(FypLoaderSpec.flipAngle(1400), closeTo(180, 0.001));
    });

    test('passa per 90° attorno alla metà del segmento', () {
      // Curves.easeInOutCubic di Flutter è una Bézier — Cubic(0.645, 0.045,
      // 0.355, 1.0) — non la cubica matematica, quindi non è perfettamente
      // simmetrica: il taglio a 90° cade attorno agli 810 ms invece che a 820.
      // Sul WebP di riferimento i 90° erano misurati a ~805 ms, quindi questa
      // asimmetria avvicina il risultato all'originale.
      var crossing = -1.0;
      for (var t = 560.0; t <= 1080; t += 0.5) {
        if (FypLoaderSpec.flipAngle(t) >= 90) {
          crossing = t;
          break;
        }
      }
      expect(crossing, inInclusiveRange(795, 825));
    });

    test('è monotono crescente', () {
      var previous = -1.0;
      for (var t = 0.0; t <= 1400; t += 5) {
        final theta = FypLoaderSpec.flipAngle(t);
        expect(theta, greaterThanOrEqualTo(previous), reason: 't = $t');
        previous = theta;
      }
    });

    test('i nove keyframe del JSON sono campioni lineari, non la curva', () {
      // Questo è il presupposto che ci permette di sostituire i nove keyframe
      // con un solo Tween più easeInOutCubic: se cadesse, la sostituzione non
      // sarebbe più equivalente al pacchetto.
      final checkpoints = <double, double>{
        560: 0,
        646.7: 30,
        733.3: 60,
        791.1: 80,
        820: 90,
        848.9: 100,
        906.7: 120,
        993.3: 150,
        1080: 180,
      };
      checkpoints.forEach((ms, degrees) {
        expect(
          (ms - 560) / 520,
          closeTo(degrees / 180, 0.002),
          reason: 'il keyframe a $ms ms non è lineare nel tempo normalizzato',
        );
      });
    });
  });

  group('visibilità delle facce', () {
    test('fronte e retro non sono MAI visibili insieme', () {
      for (var theta = 0.0; theta <= 180; theta += 0.25) {
        final front = FypLoaderSpec.frontOpacity(theta);
        final back = FypLoaderSpec.backOpacity(theta);
        expect(
          front > 0 && back > 0,
          isFalse,
          reason: 'theta = $theta → fronte $front, retro $back',
        );
      }
    });

    test('all\'inizio si vede solo il fronte rosso', () {
      expect(FypLoaderSpec.frontOpacity(0), 1);
      expect(FypLoaderSpec.edgeOpacity(0), 0);
      expect(FypLoaderSpec.backOpacity(0), 0);
    });

    test('a 90° si vede solo il bordo', () {
      expect(FypLoaderSpec.frontOpacity(90), 0);
      expect(FypLoaderSpec.edgeOpacity(90), 1);
      expect(FypLoaderSpec.backOpacity(90), 0);
    });

    test('alla fine si vede solo il retro nero', () {
      expect(FypLoaderSpec.frontOpacity(180), 0);
      expect(FypLoaderSpec.edgeOpacity(180), 0);
      expect(FypLoaderSpec.backOpacity(180), 1);
    });

    test('le uniche sovrapposizioni sono fronte↔bordo e bordo↔retro', () {
      expect(FypLoaderSpec.frontOpacity(86), closeTo(0.5, 0.001));
      expect(FypLoaderSpec.edgeOpacity(86), closeTo(0.5, 0.001));
      expect(FypLoaderSpec.edgeOpacity(94), closeTo(0.5, 0.001));
      expect(FypLoaderSpec.backOpacity(94), closeTo(0.5, 0.001));
    });

    test('non c\'è nessun salto istantaneo di opacità', () {
      double maxJump(double Function(double) channel) {
        var worst = 0.0;
        for (var theta = 0.0; theta < 180; theta += 0.1) {
          final delta = (channel(theta + 0.1) - channel(theta)).abs();
          if (delta > worst) worst = delta;
        }
        return worst;
      }

      // 0,1° su una finestra di 8° vale 0,0125: qualunque scalino sarebbe
      // molto più grande.
      expect(maxJump(FypLoaderSpec.frontOpacity), lessThan(0.02));
      expect(maxJump(FypLoaderSpec.edgeOpacity), lessThan(0.02));
      expect(maxJump(FypLoaderSpec.backOpacity), lessThan(0.02));
    });
  });

  group('pallina e impatto', () {
    test('cade dall\'alto fino al punto di contatto', () {
      expect(FypLoaderSpec.ballY(0), closeTo(0.105, 0.0001));
      expect(FypLoaderSpec.ballY(150), closeTo(0.105, 0.0001));
      expect(FypLoaderSpec.ballY(450), closeTo(0.36639, 0.0001));
    });

    test('la caduta accelera invece di essere lineare', () {
      final metaTempo = FypLoaderSpec.ballY(300);
      final metaSpazio = (0.105 + 0.36639) / 2;
      // Con easeInCubic a metà tempo lo spazio percorso è molto minore.
      expect(metaTempo, lessThan(metaSpazio));
    });

    test('si comprime all\'impatto nei valori previsti', () {
      expect(FypLoaderSpec.ballScaleX(495), closeTo(1.12, 0.001));
      expect(FypLoaderSpec.ballScaleY(495), closeTo(0.82, 0.001));
      expect(FypLoaderSpec.ballScaleX(1.0), 1.0);
      expect(FypLoaderSpec.ballScaleY(560), closeTo(1.0, 0.001));
    });

    test('la deformazione è breve e ha il picco a 495 ms', () {
      var start = -1.0;
      var end = -1.0;
      var peak = -1.0;
      var minScale = 2.0;
      for (var t = 400.0; t <= 700; t += 1) {
        final scale = FypLoaderSpec.ballScaleY(t);
        if (scale < minScale) {
          minScale = scale;
          peak = t;
        }
        final compressa = scale < 0.999;
        if (compressa && start < 0) start = t;
        if (!compressa && start >= 0 && end < 0) end = t;
      }
      expect(peak, closeTo(495, 1));
      // I keyframe del pacchetto vanno da 450 a 560: schiacciamento in 45 ms,
      // recupero in 65. La finestra totale resta ben sotto i 120 ms.
      expect(end - start, lessThan(120));
      expect(minScale, closeTo(0.82, 0.001));
    });

    test('rimbalza verso l\'alto e recupera la forma', () {
      expect(FypLoaderSpec.ballY(850), closeTo(0.085, 0.0001));
      expect(FypLoaderSpec.ballY(1400), closeTo(0.072, 0.0001));
      expect(FypLoaderSpec.ballScaleX(1400), 1.0);
      expect(FypLoaderSpec.ballScaleY(1400), 1.0);
    });

    test(
      'la racchetta reagisce con una piccola traslazione e inclinazione',
      () {
        expect(FypLoaderSpec.paddleDy(450), 0);
        expect(FypLoaderSpec.paddleDy(495), closeTo(4, 0.001));
        expect(FypLoaderSpec.paddleDy(560), closeTo(0, 0.001));
        expect(FypLoaderSpec.paddleTilt(495), closeTo(4, 0.001));
        expect(FypLoaderSpec.paddleTilt(575), closeTo(0, 0.001));
        expect(FypLoaderSpec.paddleTilt(1400), 0);
      },
    );

    test('le linee d\'impatto restano visibili per meno di 100 ms', () {
      var visibleFrom = -1.0;
      var visibleTo = -1.0;
      for (var t = 0.0; t <= 1400; t += 1) {
        if (FypLoaderSpec.impactOpacity(t) > 0) {
          if (visibleFrom < 0) visibleFrom = t;
          visibleTo = t;
        }
      }
      expect(visibleFrom, greaterThanOrEqualTo(455));
      expect(visibleTo - visibleFrom, lessThan(100));
      expect(FypLoaderSpec.impactOpacity(472), closeTo(1.0, 0.001));
    });
  });

  group('logo', () {
    test('compare progressivamente fra 900 e 1.300 ms', () {
      expect(FypLoaderSpec.logoOpacity(899), 0);
      expect(FypLoaderSpec.logoOpacity(1100), greaterThan(0));
      expect(FypLoaderSpec.logoOpacity(1100), lessThan(1));
      expect(FypLoaderSpec.logoOpacity(1300), closeTo(1.0, 0.001));
      expect(FypLoaderSpec.logoOpacity(1400), closeTo(1.0, 0.001));
    });

    test('sale dal basso di non più di 8 px', () {
      expect(FypLoaderSpec.logoDy(900), closeTo(8, 0.001));
      expect(FypLoaderSpec.logoDy(1300), closeTo(0, 0.001));
      for (var t = 0.0; t <= 1400; t += 10) {
        expect(FypLoaderSpec.logoDy(t), inInclusiveRange(0, 8));
      }
    });
  });

  group('attesa prolungata', () {
    test('non muove nulla durante l\'animazione principale', () {
      expect(FypLoaderSpec.idleBallDy(0), 0);
      expect(FypLoaderSpec.idleBallDy(1400), 0);
    });

    test('la pallina deriva di pochi px e il logo resta fermo', () {
      expect(FypLoaderSpec.idleBallDy(3000), closeTo(-3, 0.001));
      expect(FypLoaderSpec.logoOpacity(3000), closeTo(1.0, 0.001));
      expect(FypLoaderSpec.flipAngle(3000), closeTo(180, 0.001));
    });
  });

  group('geometria della scena', () {
    test('il canvas racchetta resta dentro la scena', () {
      final scene = FypLoaderSpec.sceneSize(FypLoaderSpec.paddleCanvas);
      expect(scene, greaterThan(FypLoaderSpec.paddleCanvas));
      final dy = FypLoaderSpec.paddleCenterDy(FypLoaderSpec.paddleCanvas);
      expect(dy + FypLoaderSpec.paddleCanvas / 2, lessThan(scene / 2));
    });

    test('il logo resta dentro la scena', () {
      const canvas = FypLoaderSpec.paddleCanvas;
      final scene = FypLoaderSpec.sceneSize(canvas);
      final bottom =
          FypLoaderSpec.paddleCenterDy(canvas) +
          FypLoaderSpec.logoBelowPaddle * canvas +
          FypLoaderSpec.logoSize / 2;
      expect(bottom, lessThan(scene / 2));
    });
  });

  group('politica temporale', () {
    test('la scena si conclude solo alla fine, col logo visibile', () {
      expect(FypLoaderSpec.exitSceneMs, FypLoaderSpec.mainMs);
      expect(
        FypLoaderSpec.logoOpacity(FypLoaderSpec.exitSceneMs),
        closeTo(1.0, 0.001),
      );
      expect(
        FypLoaderSpec.flipAngle(FypLoaderSpec.exitSceneMs),
        closeTo(180, 0.001),
      );
    });

    test('accelerare entro la scadenza non cade su una rotazione in corso', () {
      // È il motivo per cui la scadenza coincide con l'inizio del
      // ribaltamento: fino a lì la racchetta è ferma e piatta sul rosso.
      const deadline = FypLoaderSpec.accelerationDeadlineMs;
      expect(FypLoaderSpec.flipAngle(deadline), 0);
      expect(FypLoaderSpec.paddleDy(deadline), closeTo(0, 0.001));
      expect(FypLoaderSpec.impactOpacity(deadline), 0);
      // Il rientro dalla botta si esaurisce a 575 ms, quindi qui resta un
      // residuo di inclinazione: 0,05° non è distinguibile a occhio.
      expect(FypLoaderSpec.paddleTilt(deadline), lessThan(0.1));
    });

    test('il fattore di accelerazione accorcia senza stravolgere', () {
      expect(FypLoaderSpec.speedUpFactor, greaterThan(1.0));
      expect(FypLoaderSpec.speedUpFactor, lessThan(2.5));
      // Caso misurato sul dispositivo: pronto a 400 ms.
      const readyAt = 400.0;
      final wall =
          readyAt +
          (FypLoaderSpec.mainMs - readyAt) / FypLoaderSpec.speedUpFactor;
      expect(wall, lessThan(FypLoaderSpec.mainMs));
      expect(wall, greaterThan(800));
    });
  });
}
