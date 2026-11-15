// LE TRE SCHERMATE DELL'ISCRIZIONE, montate con un servizio finto.
//
// Qui si guarda ciò che la persona vede e tocca: i testi, i pulsanti
// disabilitati durante l'attesa, il reinvio con il conto alla rovescia, il
// passo della password RIPRESO al riavvio.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/signup_errors.dart';
import 'package:fyp/core/services/auth_service.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/features/signup/signup_page.dart';

import 'fake_signup_api.dart';

Future<void> _monta(
  WidgetTester tester,
  FakeSignupApi api,
  FakeTracker tracker, {
  bool riprendi = false,
}) => tester.pumpWidget(
  MaterialApp(
    theme: buildAppTheme(),
    home: SignupPage(
      api: api,
      tracker: tracker,
      riprendiDallaPassword: riprendi,
    ),
  ),
);

/// Avanza a passi finiti: gli indicatori di caricamento non si fermano mai,
/// e `pumpAndSettle` aspetterebbe per sempre.
Future<void> _avanza(WidgetTester tester, {int passi = 6}) async {
  for (var i = 0; i < passi; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Finder _campo(String etichetta) => find.widgetWithText(TextField, etichetta);

Future<void> _tocca(WidgetTester tester, String testo) async {
  await tester.ensureVisible(find.text(testo));
  await tester.tap(find.text(testo));
}

/// Porta la pagina al passo del codice.
Future<void> _alCodice(WidgetTester tester) async {
  await tester.enterText(_campo('Email'), 'chi@esempio.it');
  await _tocca(tester, 'Invia il codice');
  await _avanza(tester);
  expect(find.text('Codice di verifica'), findsOneWidget);
}

/// Porta la pagina al passo della password.
Future<void> _allaPassword(WidgetTester tester) async {
  await _alCodice(tester);
  await tester.enterText(_campo('Codice a 6 cifre'), '123456');
  await _tocca(tester, 'Verifica');
  await _avanza(tester);
  expect(find.text('Scegli la password'), findsOneWidget);
}

void main() {
  late FakeSignupApi api;
  late FakeTracker tracker;

  setUp(() {
    api = FakeSignupApi();
    tracker = FakeTracker();
  });

  group('schermata Iscriviti', () {
    testWidgets('l’assistenza è raggiungibile da email e codice', (
      tester,
    ) async {
      await _monta(tester, api, tracker);
      for (final titolo in ['Iscriviti', 'Codice di verifica']) {
        expect(find.text(titolo), findsOneWidget);
        await _tocca(tester, 'Assistenza');
        await tester.pumpAndSettle();
        expect(find.text('support@fantayoupong.it'), findsOneWidget);
        await tester.tap(find.text('Chiudi'));
        await tester.pumpAndSettle();
        if (titolo == 'Iscriviti') await _alCodice(tester);
      }
    });

    testWidgets('chiede l\'email e promette un codice a 6 cifre', (
      tester,
    ) async {
      await _monta(tester, api, tracker);
      expect(find.text('Iscriviti'), findsOneWidget);
      expect(_campo('Email'), findsOneWidget);
      expect(find.text('Invia il codice'), findsOneWidget);
      expect(find.textContaining('6 cifre'), findsOneWidget);
      expect(find.text('Hai già una password? Accedi'), findsOneWidget);
    });

    testWidgets('un\'email malformata è respinta prima della rete', (
      tester,
    ) async {
      await _monta(tester, api, tracker);
      await tester.enterText(_campo('Email'), 'non-una-email');
      await _tocca(tester, 'Invia il codice');
      await tester.pump();
      expect(find.text('Inserisci un\'email valida.'), findsOneWidget);
      expect(api.richieste, isEmpty);
    });

    testWidgets('durante la richiesta il pulsante è disabilitato', (
      tester,
    ) async {
      api.cancelloRichiesta = _cancello();
      await _monta(tester, api, tracker);
      await tester.enterText(_campo('Email'), 'chi@esempio.it');
      await _tocca(tester, 'Invia il codice');
      await tester.pump();

      final pulsante = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(pulsante.onPressed, isNull, reason: 'un doppio tocco non parte');
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(api.richieste.length, 1);

      api.cancelloRichiesta!.complete();
      await _avanza(tester);
      expect(find.text('Codice di verifica'), findsOneWidget);
    });

    testWidgets('email sconosciuta e iscritta: STESSA schermata dopo', (
      tester,
    ) async {
      // Il server risponde sempre `{ok:true}`: il servizio finto fa lo
      // stesso, e la prova fissa che la pagina non aggiunga niente.
      await _monta(tester, api, tracker);
      // Due indirizzi che non compaiono in nessun testo della pagina: l'esito
      // generico dice «se l'email è iscritta», e un'email chiamata «iscritta»
      // farebbe differire i due elenchi per la sostituzione, non per la UI.
      await tester.enterText(_campo('Email'), 'alfa@esempio.it');
      await _tocca(tester, 'Invia il codice');
      await _avanza(tester);
      final a = _testi(tester).map((t) => t.replaceAll('alfa', 'X'));

      await tester.pumpWidget(const SizedBox.shrink());
      await _monta(tester, FakeSignupApi(), FakeTracker());
      await tester.enterText(_campo('Email'), 'bravo@esempio.it');
      await _tocca(tester, 'Invia il codice');
      await _avanza(tester);
      final b = _testi(tester).map((t) => t.replaceAll('bravo', 'X'));

      expect(b.toList(), a.toList());
    });
  });

  group('schermata Codice', () {
    testWidgets('mostra l\'esito generico e l\'email usata', (tester) async {
      await _monta(tester, api, tracker);
      await _alCodice(tester);
      expect(find.text('Controlla la posta'), findsOneWidget);
      expect(find.text(kEsitoCodiceGenerico), findsOneWidget);
      expect(find.textContaining('chi@esempio.it'), findsOneWidget);
      expect(_campo('Codice a 6 cifre'), findsOneWidget);
      expect(find.text('Cambia email'), findsOneWidget);
    });

    testWidgets('il campo accetta solo cifre, al massimo sei', (tester) async {
      await _monta(tester, api, tracker);
      await _alCodice(tester);
      await tester.enterText(_campo('Codice a 6 cifre'), '12ab34567');
      final campo = tester.widget<TextField>(_campo('Codice a 6 cifre'));
      expect(campo.controller!.text, '123456');
    });

    testWidgets('meno di sei cifre: nessuna chiamata', (tester) async {
      await _monta(tester, api, tracker);
      await _alCodice(tester);
      await tester.enterText(_campo('Codice a 6 cifre'), '123');
      await _tocca(tester, 'Verifica');
      await tester.pump();
      expect(find.text('Inserisci le 6 cifre del codice.'), findsOneWidget);
      expect(api.verifiche, isEmpty);
    });

    testWidgets('il reinvio aspetta 60 secondi, poi si riabilita', (
      tester,
    ) async {
      await _monta(tester, api, tracker);
      await _alCodice(tester);

      expect(find.text('Invia di nuovo il codice (60 s)'), findsOneWidget);
      var reinvio = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Invia di nuovo il codice (60 s)'),
      );
      expect(reinvio.onPressed, isNull);

      await tester.pump(const Duration(seconds: 59));
      expect(find.text('Invia di nuovo il codice (1 s)'), findsOneWidget);

      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Invia di nuovo il codice'), findsOneWidget);
      reinvio = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Invia di nuovo il codice'),
      );
      expect(reinvio.onPressed, isNotNull);

      await _tocca(tester, 'Invia di nuovo il codice');
      await _avanza(tester);
      expect(api.richieste, ['chi@esempio.it', 'chi@esempio.it']);
      expect(find.text('Invia di nuovo il codice (60 s)'), findsOneWidget);
      // Timer ancora vivo: lo si lascia scadere per non lasciarlo pendente.
      await tester.pump(const Duration(seconds: 60));
    });

    testWidgets('codice scaduto: il reinvio diventa l\'azione principale', (
      tester,
    ) async {
      await _monta(tester, api, tracker);
      await _alCodice(tester);
      api.erroreVerifica = SignupException(
        signupErrorMessage('failed-precondition', null, const {
          'codice': SignupErrorCodes.codeInvalid,
        }),
        codice: SignupErrorCodes.codeInvalid,
      );
      await tester.enterText(_campo('Codice a 6 cifre'), '000000');
      await _tocca(tester, 'Verifica');
      await _avanza(tester);

      expect(
        find.textContaining('Codice non valido o scaduto'),
        findsOneWidget,
      );
      // Da TextButton a pulsante pieno: stessa etichetta, peso diverso.
      expect(
        find.widgetWithText(FilledButton, 'Invia di nuovo il codice (60 s)'),
        findsOneWidget,
      );
      expect(api.token, isEmpty);
      expect(tracker.inizi, 0);
      await tester.pump(const Duration(seconds: 60));
    });

    testWidgets('troppi tentativi: messaggio dedicato, nessun token', (
      tester,
    ) async {
      await _monta(tester, api, tracker);
      await _alCodice(tester);
      api.erroreVerifica = SignupException(
        signupErrorMessage('failed-precondition', null, const {
          'codice': SignupErrorCodes.tooManyAttempts,
        }),
        codice: SignupErrorCodes.tooManyAttempts,
      );
      await tester.enterText(_campo('Codice a 6 cifre'), '000000');
      await _tocca(tester, 'Verifica');
      await _avanza(tester);
      expect(find.textContaining('Troppi tentativi'), findsOneWidget);
      expect(api.token, isEmpty);
      await tester.pump(const Duration(seconds: 60));
    });

    testWidgets('«Cambia email» torna alla prima schermata, email compilata', (
      tester,
    ) async {
      await _monta(tester, api, tracker);
      await _alCodice(tester);
      await _tocca(tester, 'Cambia email');
      await tester.pump();
      expect(find.text('Iscriviti'), findsOneWidget);
      final email = tester.widget<TextField>(_campo('Email'));
      expect(email.controller!.text, 'chi@esempio.it');
      expect(api.richieste.length, 1, reason: 'nessun nuovo invio');
    });

    testWidgets('codice valido: token, poi la schermata della password', (
      tester,
    ) async {
      await _monta(tester, api, tracker);
      await _allaPassword(tester);
      expect(api.verifiche, [('chi@esempio.it', '123456')]);
      expect(api.token, ['token-123456']);
      expect(tracker.pendente, isTrue, reason: 'contenimento dichiarato');
    });
  });

  group('schermata Password', () {
    testWidgets('due campi, e i requisiti in elenco sotto il primo', (
      tester,
    ) async {
      await _monta(tester, api, tracker);
      await _allaPassword(tester);
      expect(_campo('Password'), findsOneWidget);
      expect(_campo('Conferma password'), findsOneWidget);
      expect(find.text('Salva la password'), findsOneWidget);
      // Ogni requisito ha la sua riga: la frase unica non compare piu' sotto
      // il campo, resta solo per tradurre il rifiuto del server.
      for (final requisito in kRequisitiPassword) {
        expect(
          find.text(requisito.etichetta),
          findsOneWidget,
          reason: requisito.etichetta,
        );
      }
      expect(find.text(kRequisitiPasswordTesto), findsNothing);
    });

    testWidgets('i requisiti si spuntano mentre si digita', (tester) async {
      await _monta(tester, api, tracker);
      await _allaPassword(tester);

      Iterable<Icon> spunte() =>
          tester.widgetList<Icon>(find.byIcon(Icons.check_circle)).cast<Icon>();

      expect(spunte(), isEmpty, reason: 'a campo vuoto non si spunta niente');

      await tester.enterText(_campo('Password'), 'segreta');
      await tester.pump();
      expect(
        spunte().length,
        0,
        reason: 'sette minuscole: nessun requisito soddisfatto',
      );

      await tester.enterText(_campo('Password'), 'Segreta1!');
      await tester.pump();
      expect(
        spunte().length,
        kRequisitiPassword.length,
        reason: 'lunghezza, maiuscola, numero e speciale: tutte',
      );
    });

    testWidgets('senza carattere speciale non parte nessuna chiamata', (
      tester,
    ) async {
      await _monta(tester, api, tracker);
      await _allaPassword(tester);
      await tester.enterText(_campo('Password'), 'Segreta1x');
      await tester.enterText(_campo('Conferma password'), 'Segreta1x');
      await _tocca(tester, 'Salva la password');
      await tester.pump();
      expect(find.text(kRequisitiPasswordTesto), findsOneWidget);
      expect(api.password, isEmpty, reason: 'il giro di rete si risparmia');
      expect(tracker.pendente, isTrue);
    });

    testWidgets('password diverse: nessuna chiamata', (tester) async {
      await _monta(tester, api, tracker);
      await _allaPassword(tester);
      await tester.enterText(_campo('Password'), 'Segreta1!');
      await tester.enterText(_campo('Conferma password'), 'Segreta2!');
      await _tocca(tester, 'Salva la password');
      await tester.pump();
      expect(find.text('Le password non coincidono.'), findsOneWidget);
      expect(api.password, isEmpty);
      expect(tracker.pendente, isTrue);
    });

    testWidgets('salvata: il contenimento finisce, si attende la guardia', (
      tester,
    ) async {
      await _monta(tester, api, tracker);
      await _allaPassword(tester);
      await tester.enterText(_campo('Password'), 'Segreta1!');
      await tester.enterText(_campo('Conferma password'), 'Segreta1!');
      await _tocca(tester, 'Salva la password');
      await _avanza(tester);

      expect(api.password, ['Segreta1!']);
      expect(tracker.pendente, isFalse);
      // Nessuna navigazione: la pagina resta in attesa della guardia.
      expect(find.text('Un istante'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('rifiuto della politica: si resta, con la regola vera', (
      tester,
    ) async {
      await _monta(tester, api, tracker);
      await _allaPassword(tester);
      api.errorePassword = SignupException(
        kRequisitiPasswordTesto,
        codice: SignupErrorCodes.passwordWeak,
      );
      // Rispetta i requisiti del client: serve per arrivare al server, che
      // qui la rifiuta lo stesso. E' il caso in cui la console fosse piu'
      // severa dell'elenco.
      await tester.enterText(_campo('Password'), 'Segreta1!');
      await tester.enterText(_campo('Conferma password'), 'Segreta1!');
      await _tocca(tester, 'Salva la password');
      await _avanza(tester);
      expect(find.text(kRequisitiPasswordTesto), findsOneWidget);
      expect(_campo('Password'), findsOneWidget);
    });

    testWidgets('accesso non recente: l\'unica uscita è un nuovo codice', (
      tester,
    ) async {
      await _monta(tester, api, tracker);
      await _allaPassword(tester);
      api.errorePassword = const SignupException(
        'Per scegliere la password serve un accesso recente.',
        codice: SignupErrorCodes.recentLoginRequired,
      );
      await tester.enterText(_campo('Password'), 'Segreta1!');
      await tester.enterText(_campo('Conferma password'), 'Segreta1!');
      await _tocca(tester, 'Salva la password');
      await _avanza(tester);

      expect(find.text('Richiedi un nuovo codice'), findsOneWidget);
      expect(_campo('Password'), findsNothing);

      await _tocca(tester, 'Richiedi un nuovo codice');
      await _avanza(tester);
      expect(api.uscite, 1);
      expect(tracker.pendente, isFalse);
      expect(find.text('Iscriviti'), findsOneWidget);
    });

    testWidgets('«Esci e ricomincia» chiude la sessione e torna all\'email', (
      tester,
    ) async {
      await _monta(tester, api, tracker);
      await _allaPassword(tester);
      await _tocca(tester, 'Esci e ricomincia dall\'email');
      await _avanza(tester);
      expect(api.uscite, 1);
      expect(tracker.pendente, isFalse);
      expect(find.text('Iscriviti'), findsOneWidget);
    });
  });

  group('ripresa al riavvio — token ottenuto, password mai scelta', () {
    testWidgets('si apre direttamente sulla password', (tester) async {
      await _monta(tester, api, tracker, riprendi: true);
      expect(find.text('Scegli la password'), findsOneWidget);
      expect(find.textContaining('Bentornato'), findsOneWidget);
      expect(_campo('Email'), findsNothing);
      expect(api.richieste, isEmpty);
      expect(api.verifiche, isEmpty);
    });

    testWidgets('la password si salva e il contenimento finisce', (
      tester,
    ) async {
      await _monta(tester, api, tracker, riprendi: true);
      await tester.enterText(_campo('Password'), 'Segreta1!');
      await tester.enterText(_campo('Conferma password'), 'Segreta1!');
      await _tocca(tester, 'Salva la password');
      await _avanza(tester);
      expect(api.password, ['Segreta1!']);
      expect(tracker.conclusioni, 1);
    });
  });

  group('lessico', () {
    testWidgets('nessuna schermata nomina pagamenti o acquisti', (
      tester,
    ) async {
      await _monta(tester, api, tracker);
      final tutti = <String>[..._testi(tester)];
      await _alCodice(tester);
      tutti.addAll(_testi(tester));
      await tester.enterText(_campo('Codice a 6 cifre'), '123456');
      await _tocca(tester, 'Verifica');
      await _avanza(tester);
      tutti.addAll(_testi(tester));

      final testo = tutti.join(' | ').toLowerCase();
      for (final vietato in [
        'acquist',
        'pagat',
        'pagament',
        'abbonament',
        'donazion',
        'registrati',
      ]) {
        expect(testo.contains(vietato), isFalse, reason: vietato);
      }
    });
  });
}

List<String> _testi(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
    .where((t) => t.isNotEmpty)
    .toList();

Completer<void> _cancello() => Completer<void>();
