import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/animations/fyp_loader/fyp_loader_spec.dart';
import 'package:fyp/features/bootstrap/fyp_startup_screen.dart';

/// Schermata d'avvio (segnalazione del titolare del 10/10/2026): sembrava
/// bloccata — nessun segno di attività per 2,5 secondi — e strana — un
/// quadrato più scuro attorno all'immagine.
void main() {
  Widget app({bool senzaMovimento = false}) => MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: senzaMovimento),
      child: const FypStartupScreen(precacheAssets: false),
    ),
  );

  testWidgets("sotto la scena c'è il segno che l'app sta lavorando", (
    tester,
  ) async {
    await tester.pumpWidget(app());
    expect(find.byKey(FypStartupScreen.sceneKey), findsOneWidget);
    expect(find.byKey(FypStartupScreen.indicatoreKey), findsOneWidget);
  });

  testWidgets('con le animazioni ridotte niente indicatore che gira', (
    tester,
  ) async {
    await tester.pumpWidget(app(senzaMovimento: true));
    expect(find.byKey(FypStartupScreen.sceneKey), findsOneWidget);
    expect(find.byKey(FypStartupScreen.indicatoreKey), findsNothing);
  });

  testWidgets("l'indicatore non sposta la scena dal centro dello schermo", (
    tester,
  ) async {
    await tester.pumpWidget(app());
    final schermo = tester.getCenter(find.byType(FypStartupScreen));
    final scena = tester.getCenter(find.byKey(FypStartupScreen.sceneKey));
    expect(scena.dy, closeTo(schermo.dy, 0.5));
  });

  test(
    "l'immagine sfuma ai bordi: niente quadrato attorno alla scena",
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final dati = await rootBundle.load(FypLoaderSpec.fallback);
      final codec = await ui.instantiateImageCodec(dati.buffer.asUint8List());
      final immagine = (await codec.getNextFrame()).image;
      final pixel = (await immagine.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      int alfa(int x, int y) =>
          pixel.getUint8((y * immagine.width + x) * 4 + 3);

      final w = immagine.width;
      final h = immagine.height;
      // Angoli e bordi trasparenti: sotto c'è il gradiente della schermata.
      for (final (x, y) in [
        (0, 0),
        (w - 1, 0),
        (0, h - 1),
        (w - 1, h - 1),
        (w ~/ 2, 0),
        (0, h ~/ 2),
      ]) {
        expect(alfa(x, y), 0, reason: 'bordo ($x, $y)');
      }
      // Il centro, dove stanno racchetta e logo, resta pieno.
      expect(alfa(w ~/ 2, h ~/ 2), 255);
    },
  );
}
