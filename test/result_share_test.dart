import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/features/result_share/result_share.dart';

void main() {
  testWidgets('esporta una PNG nei due formati richiesti', (tester) async {
    final key = GlobalKey();
    for (final format in ResultShareFormat.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 180,
              child: RepaintBoundary(
                key: key,
                child: ResultShareCard(
                  result: const ShareableResult(
                    competition: 'Coppa d’Autunno',
                    team: 'Squadra con un nome molto lungo per la prova',
                    points: 208.5,
                    rank: 2,
                  ),
                  format: format,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final imageSize = await tester.runAsync(() async {
        final bytes = await captureResultPng(key);
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        final size = Size(
          frame.image.width.toDouble(),
          frame.image.height.toDouble(),
        );
        frame.image.dispose();
        codec.dispose();
        return size;
      });
      expect(imageSize, Size(1080, format.height.toDouble()));
      expect(tester.takeException(), isNull);
    }
  });
}
