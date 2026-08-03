import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/services/sessione_sentinella.dart';
import 'package:fyp/core/widgets/sessione_scaduta_banner.dart';

void main() {
  setUp(() => SessioneSentinella.istanza.reimposta());
  tearDown(() => SessioneSentinella.istanza.reimposta());

  group('SessioneSentinella', () {
    test('parte da sessione valida', () {
      expect(SessioneSentinella.istanza.scaduta.value, isFalse);
      expect(SessioneSentinella.istanza.avviso, isNull);
    });

    test('unauthenticated segna la sessione come scaduta', () {
      SessioneSentinella.istanza.registraCodice('unauthenticated');
      expect(SessioneSentinella.istanza.scaduta.value, isTrue);
    });

    test('permission-denied NON è una sessione scaduta', () {
      // «Non sei più tu» e «sei tu ma non puoi» sono cose diverse.
      // Confonderle manderebbe a rifare l'accesso chi ha semplicemente
      // toccato qualcosa che non gli compete — e il nuovo accesso non
      // risolverebbe nulla.
      for (final code in [
        'permission-denied',
        'failed-precondition',
        'unavailable',
        'deadline-exceeded',
        'internal',
      ]) {
        SessioneSentinella.istanza.reimposta();
        SessioneSentinella.istanza.registraCodice(code);
        expect(
          SessioneSentinella.istanza.scaduta.value,
          isFalse,
          reason: '$code non deve segnalare sessione scaduta',
        );
      }
    });

    test('una chiamata riuscita riabilita la sessione', () {
      // Scenario reale: l'utente esce e rientra mentre l'app è aperta.
      // L'avviso deve sparire al primo salvataggio andato a buon fine.
      final s = SessioneSentinella.istanza;
      s.registraCodice('unauthenticated');
      s.registraSuccesso();
      expect(s.scaduta.value, isFalse);
    });

    test('non notifica quando lo stato non cambia', () {
      final s = SessioneSentinella.istanza;
      var notifiche = 0;
      void ascolta() => notifiche++;
      s.scaduta.addListener(ascolta);
      addTearDown(() => s.scaduta.removeListener(ascolta));

      s.registraSuccesso();
      s.registraCodice('unavailable');
      expect(notifiche, 0);
    });
  });

  group('assicuraSessioneValida', () {
    test('con sessione valida non fa nulla', () {
      expect(
        SessioneSentinella.istanza.assicuraSessioneValida,
        returnsNormally,
      );
    });

    test('con sessione scaduta ferma l\'azione prima che parta', () {
      // È il punto della decisione: l'utente riceve subito un messaggio che
      // dice cosa fare, invece di un'attesa seguita da un errore generico.
      SessioneSentinella.istanza.registraCodice('unauthenticated');
      expect(
        SessioneSentinella.istanza.assicuraSessioneValida,
        throwsA(isA<SessioneScadutaException>()),
      );
    });

    test('il messaggio dice cosa fare, non cosa è successo', () {
      // «Token non valido» è vero e inutile: non suggerisce alcuna azione.
      expect('${const SessioneScadutaException()}', contains('Esci e rientra'));
      expect(kSessioneScadutaMessage, isNot(contains('token')));
    });
  });

  group('SessioneScadutaBanner', () {
    testWidgets('non occupa spazio con la sessione valida', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: SessioneScadutaBanner())),
      );
      expect(find.textContaining('sessione'), findsNothing);
    });

    testWidgets('compare quando la sessione scade', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: SessioneScadutaBanner())),
      );
      SessioneSentinella.istanza.registraCodice('unauthenticated');
      await tester.pump();

      expect(find.textContaining('Esci e rientra'), findsOneWidget);
    });

    testWidgets('sparisce dopo un rientro riuscito', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: SessioneScadutaBanner())),
      );
      SessioneSentinella.istanza.registraCodice('unauthenticated');
      await tester.pump();
      SessioneSentinella.istanza.registraSuccesso();
      await tester.pump();

      expect(find.textContaining('Esci e rientra'), findsNothing);
    });
  });
}
