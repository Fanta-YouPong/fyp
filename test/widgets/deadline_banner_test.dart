import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/schieramento_window.dart';
import 'package:fyp/features/team/widgets/deadline_banner.dart';

import 'test_helpers.dart';

void main() {
  group('DeadlineBanner', () {
    testWidgets('finestra aperta: giornata, scadenza e countdown', (
      tester,
    ) async {
      final termine = DateTime.now().add(const Duration(days: 2, hours: 3));
      final giornata = FantagiornataModel(
        id: 'g5',
        numero: 5,
        dataInizio: termine.add(const Duration(minutes: 15)),
      );
      await tester.pumpWidget(
        testApp(
          DeadlineBanner(
            finestra: FinestraSchieramento(
              aperta: true,
              termine: termine,
              giornataTarget: giornata,
            ),
          ),
        ),
      );
      expect(find.textContaining('Giornata 5'), findsOneWidget);
      expect(find.textContaining('si blocca'), findsOneWidget);
      expect(find.textContaining('tra '), findsOneWidget);
    });

    testWidgets('finestra chiusa: il banner non viene renderizzato', (
      tester,
    ) async {
      await tester.pumpWidget(
        testApp(
          const DeadlineBanner(finestra: FinestraSchieramento(aperta: false)),
        ),
      );
      expect(find.byType(Container), findsNothing);
    });
  });
}
