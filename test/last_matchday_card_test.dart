import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/giornata_score_model.dart';
import 'package:fyp/core/router/app_router.dart';
import 'package:fyp/features/home/widgets/last_matchday_card.dart';

void main() {
  test('team route reads the decoded giornata query parameter', () {
    expect(teamGiornataFromUri(Uri.parse('/team?giornata=g%2003')), 'g 03');
    expect(teamGiornataFromUri(Uri.parse('/team')), isNull);
  });

  testWidgets('opens the exact giornata shown by the card', (tester) async {
    final opened = <String>[];
    const score = GiornataScoreModel(giornataId: 'g03', punti: 8.5);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LastMatchdayCard(
            uid: 'u1',
            loadScore: () async => score,
            onOpenMatchday: opened.add,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ultima Giornata'), findsOneWidget);
    // Numeri all'italiana: virgola sui decimali.
    expect(find.text('+ 8,5'), findsOneWidget);
    final semantics = tester.getSemantics(
      find.byKey(const Key('last-matchday-card-action')),
    );
    expect(semantics.flagsCollection.isButton, isTrue);
    expect(semantics.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    await tester.tap(find.text('Ultima Giornata'));

    expect(opened, ['g03']);
  });
}
