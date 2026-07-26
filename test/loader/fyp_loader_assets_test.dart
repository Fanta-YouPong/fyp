import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/animations/fyp_loader/fyp_loader_animation.dart';
import 'package:fyp/core/animations/fyp_loader/fyp_loader_spec.dart';

/// Dimensioni dichiarate in `docs/loader/ASSET_REPORT.md`. Verificarle qui
/// significa accorgersi subito sia di un percorso sbagliato in pubspec.yaml sia
/// della sostituzione di un asset con uno di formato diverso: gli altri test
/// del loader girano con il precaching disattivato e non toccherebbero il
/// bundle, quindi un refuso passerebbe inosservato fino al runtime.
const _expected = <String, ({int width, int height})>{
  FypLoaderSpec.paddleFront: (width: 512, height: 512),
  FypLoaderSpec.paddleEdge: (width: 512, height: 512),
  FypLoaderSpec.paddleBack: (width: 512, height: 512),
  FypLoaderSpec.ball: (width: 96, height: 96),
  FypLoaderSpec.impactLines: (width: 128, height: 96),
  FypLoaderSpec.fallback: (width: 600, height: 600),
  FypLoaderSpec.logo: (width: 1024, height: 1024),
};

Future<ui.Image> _decode(String asset) async {
  final data = await rootBundle.load(asset);
  final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
  final frame = await codec.getNextFrame();
  return frame.image;
}

void main() {
  testWidgets('ogni asset del loader è nel bundle con le misure attese', (
    tester,
  ) async {
    await tester.runAsync(() async {
      for (final entry in _expected.entries) {
        final image = await _decode(entry.key);
        addTearDown(image.dispose);
        expect(
          (width: image.width, height: image.height),
          entry.value,
          reason: entry.key,
        );
      }
    });
  });

  testWidgets('la lista usata per il precaching è completa e caricabile', (
    tester,
  ) async {
    await tester.runAsync(() async {
      for (final asset in FypLoaderSpec.animatedAssets) {
        // Solleverebbe se il percorso non fosse dichiarato in pubspec.yaml.
        await rootBundle.load(asset);
      }
    });

    // Il fallback non è fra gli asset animati ma deve essere nel bundle:
    // senza, la modalità movimento ridotto resterebbe vuota.
    expect(
      FypLoaderSpec.animatedAssets.contains(FypLoaderSpec.fallback),
      isFalse,
    );
    await tester.runAsync(() => rootBundle.load(FypLoaderSpec.fallback));
  });

  testWidgets('fronte e retro condividono canvas e proporzioni', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final front = await _decode(FypLoaderSpec.paddleFront);
      final back = await _decode(FypLoaderSpec.paddleBack);
      final edge = await _decode(FypLoaderSpec.paddleEdge);
      addTearDown(front.dispose);
      addTearDown(back.dispose);
      addTearDown(edge.dispose);

      // Il modello di ribaltamento presuppone che i tre livelli siano
      // sovrapponibili senza ritagli o riallineamenti indipendenti.
      expect(front.width, back.width);
      expect(front.height, back.height);
      expect(front.width, edge.width);
      expect(front.height, edge.height);
    });
  });

  testWidgets('il percorso di produzione monta la scena con gli asset veri', (
    tester,
  ) async {
    // Qui il precaching è ATTIVO, come in produzione: verifica l'intera catena
    // provider → decodifica → livelli disegnati, che gli altri widget test
    // scavalcano di proposito per restare deterministici.
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: FypLoaderAnimation(ready: false, onExitPointReached: () {}),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pump();

    expect(find.byKey(FypLoaderAnimation.frontKey), findsOneWidget);
    expect(find.byKey(FypLoaderAnimation.ballKey), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
