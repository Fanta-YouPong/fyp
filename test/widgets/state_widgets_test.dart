import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/widgets/empty_state.dart';
import 'package:fyp/core/widgets/error_state.dart';
import 'package:fyp/core/widgets/status_banner.dart';

import 'test_helpers.dart';

void main() {
  group('EmptyState', () {
    testWidgets('titolo, messaggio e azione', (tester) async {
      var pressed = false;
      await tester.pumpWidget(
        testApp(
          EmptyState(
            icon: Icons.inbox_outlined,
            title: 'Niente qui',
            message: 'Aggiungi qualcosa.',
            action: FilledButton(
              onPressed: () => pressed = true,
              child: const Text('Aggiungi'),
            ),
          ),
        ),
      );
      expect(find.text('Niente qui'), findsOneWidget);
      expect(find.text('Aggiungi qualcosa.'), findsOneWidget);
      await tester.tap(find.text('Aggiungi'));
      expect(pressed, isTrue);
    });
  });

  group('ErrorState', () {
    testWidgets('messaggio e retry funzionante', (tester) async {
      var retried = false;
      await tester.pumpWidget(
        testApp(
          ErrorState(
            message: 'Connessione assente.',
            onRetry: () => retried = true,
          ),
        ),
      );
      expect(find.text('Connessione assente.'), findsOneWidget);
      await tester.tap(find.text('Riprova'));
      expect(retried, isTrue);
    });

    testWidgets('senza onRetry non mostra il bottone', (tester) async {
      await tester.pumpWidget(testApp(const ErrorState(message: 'Errore.')));
      expect(find.text('Riprova'), findsNothing);
    });
  });

  group('StatusBanner', () {
    testWidgets('warning con titolo, messaggio e azione', (tester) async {
      var pressed = false;
      await tester.pumpWidget(
        testApp(
          StatusBanner(
            kind: StatusKind.warning,
            title: 'Attenzione',
            message: 'Qualcosa da completare.',
            action: FilledButton(
              onPressed: () => pressed = true,
              child: const Text('Vai'),
            ),
          ),
        ),
      );
      expect(find.text('Attenzione'), findsOneWidget);
      expect(find.text('Qualcosa da completare.'), findsOneWidget);
      await tester.tap(find.text('Vai'));
      expect(pressed, isTrue);
    });
  });
}
