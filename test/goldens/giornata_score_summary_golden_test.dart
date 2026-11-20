@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/giornata_score_model.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/features/scores/pagelle_logic.dart';
import 'package:fyp/features/scores/widgets/giornata_score_summary.dart';

import '../widgets/test_helpers.dart';

void main() {
  testWidgets('dettaglio rettificato a testo ingrandito', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const key = Key('score-summary');
    await tester.pumpWidget(
      testApp(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: RepaintBoundary(
              key: key,
              child: GiornataScoreSummary(
                score: const GiornataScoreModel(
                  giornataId: 'g01',
                  punti: 63.5,
                  punteggioCalcolato: 65,
                  correzioneAdmin: -1.5,
                ),
                stato: StatoPunteggio.rettificato,
                macrobonus: Future.value(12.5),
                showTotal: true,
              ),
            ),
          ),
        ),
        theme: buildAppTheme(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byKey(key),
      matchesGoldenFile('images/giornata_score_summary__large_text.png'),
    );
  });
}
