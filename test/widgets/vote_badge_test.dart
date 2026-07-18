import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/theme/app_colors.dart';
import 'package:fyp/core/widgets/vote_badge.dart';

import 'test_helpers.dart';

void main() {
  group('VoteBadge', () {
    testWidgets('null ⇒ SV con semantica "senza voto"', (tester) async {
      await tester.pumpWidget(testApp(const VoteBadge(value: null)));
      expect(find.text('SV'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('senza voto')), findsOneWidget);
    });

    testWidgets('valore numerico mostrato con un decimale', (tester) async {
      await tester.pumpWidget(testApp(const VoteBadge(value: 7.25)));
      expect(find.text('7.3'), findsOneWidget);
    });

    testWidgets('caption "Media" visibile e inclusa nella semantica', (
      tester,
    ) async {
      await tester.pumpWidget(
        testApp(const VoteBadge(value: 6.0, caption: 'Media')),
      );
      expect(find.text('Media'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Media 6.0')), findsOneWidget);
    });

    testWidgets('colore dalla scala ufficiale (>=10 verde scuro)', (
      tester,
    ) async {
      await tester.pumpWidget(testApp(const VoteBadge(value: 10)));
      final text = tester.widget<Text>(find.text('10.0'));
      expect(text.style?.color, AppColors.voteDarkGreen);
    });
  });
}
