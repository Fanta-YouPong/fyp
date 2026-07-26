import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/features/bootstrap/startup.dart';
import 'package:fyp/features/bootstrap/startup_error_app.dart';

void main() {
  group('classificazione degli errori di avvio', () {
    test('un timeout è un timeout', () {
      expect(
        classifyStartupError(TimeoutException('scaduto')),
        BootstrapFailure.timeout,
      );
    });

    test('i codici di rete di Firebase diventano "rete assente"', () {
      for (final code in [
        'network-request-failed',
        'unavailable',
        'network-error',
      ]) {
        expect(
          classifyStartupError(FirebaseException(plugin: 'core', code: code)),
          BootstrapFailure.network,
          reason: code,
        );
      }
    });

    test('gli altri errori Firebase sono di inizializzazione', () {
      expect(
        classifyStartupError(FirebaseException(plugin: 'core', code: 'no-app')),
        BootstrapFailure.initialization,
      );
    });

    test('un errore qualsiasi non viene frainteso', () {
      expect(
        classifyStartupError(StateError('boom')),
        BootstrapFailure.initialization,
      );
      expect(classifyStartupError('stringa'), BootstrapFailure.initialization);
    });
  });

  group('messaggi mostrati all\'utente', () {
    test('esistono per ogni causa e sono comprensibili', () {
      for (final failure in BootstrapFailure.values) {
        final message = bootstrapFailureMessage(failure);
        expect(message, isNotEmpty, reason: failure.name);
        expect(message, contains('iprova'), reason: failure.name);
      }
    });

    test('non contengono gergo tecnico né stack trace', () {
      for (final failure in BootstrapFailure.values) {
        final message = bootstrapFailureMessage(failure);
        for (final leak in [
          'Exception',
          'Error',
          'FirebaseException',
          '#0',
          'package:',
          'null',
        ]) {
          expect(
            message.contains(leak),
            isFalse,
            reason: '${failure.name} espone "$leak"',
          );
        }
      }
    });
  });

  group('schermata di avvio fallito', () {
    testWidgets('mostra il messaggio e il pulsante', (tester) async {
      await tester.pumpWidget(
        FypStartupErrorApp(
          failure: BootstrapFailure.network,
          onRetry: () async {},
        ),
      );

      expect(find.text('RIPROVA'), findsOneWidget);
      expect(find.textContaining('Nessuna connessione'), findsOneWidget);
      expect(find.byIcon(Icons.wifi_off_rounded), findsOneWidget);
    });

    testWidgets('il tocco rilancia l\'avvio una sola volta', (tester) async {
      var attempts = 0;
      final gate = Completer<void>();

      await tester.pumpWidget(
        FypStartupErrorApp(
          failure: BootstrapFailure.initialization,
          onRetry: () {
            attempts++;
            return gate.future;
          },
        ),
      );

      await tester.tap(find.text('RIPROVA'));
      await tester.pump();

      expect(attempts, 1);
      // Mentre il tentativo è in corso il pulsante è disabilitato: nessun
      // secondo avvio in parallelo.
      expect(find.text('RIPROVO…'), findsOneWidget);
      final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(button.onPressed, isNull);

      gate.complete();
      await tester.pump();
      expect(attempts, 1);
    });

    testWidgets('a tentativo concluso il pulsante torna disponibile', (
      tester,
    ) async {
      var attempts = 0;
      await tester.pumpWidget(
        FypStartupErrorApp(
          failure: BootstrapFailure.timeout,
          onRetry: () async => attempts++,
        ),
      );

      await tester.tap(find.text('RIPROVA'));
      await tester.pumpAndSettle();

      expect(attempts, 1);
      expect(find.text('RIPROVA'), findsOneWidget);

      await tester.tap(find.text('RIPROVA'));
      await tester.pumpAndSettle();
      expect(attempts, 2);
    });
  });
}
