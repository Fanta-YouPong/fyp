// LA PASSWORD DIMENTICATA, e la regola che la governa.
//
// Chi non ha mai avuto una password passa dall'ISCRIZIONE con il codice via
// email (`test/signup/`), non da qui: questa pagina serve a chi la password
// l'ha dimenticata, e il login non la propone più come porta d'ingresso.
//
// La regola che queste prove difendono: la schermata non deve MAI dire se un
// indirizzo esiste. Un esito che cambia a seconda dell'account trasforma
// questa pagina in un elenco interrogabile di chi è iscritto.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/services/auth_service.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/features/auth/forgot_password_page.dart';

String _sorgente(String path) => File(path).readAsStringSync();

/// Finto invio del link. Registra COSA è stato chiesto e, di proposito, non
/// distingue un indirizzo esistente da uno che non lo è: è il comportamento
/// che `AuthService` garantisce assorbendo `user-not-found`.
class _FakeReset implements PasswordResetSender {
  _FakeReset({this.errore, this.pending});

  final String? errore;
  final Future<void>? pending;
  final List<String> richieste = [];

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    richieste.add(email);
    await pending;
    if (errore != null) throw errore!;
  }
}

/// Tutti i testi visibili, in ordine: due schermate che devono essere
/// indistinguibili devono produrre la stessa lista.
List<String> _testiVisibili(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.data ?? '')
    .where((t) => t.isNotEmpty)
    .toList();

void main() {
  group('accesso — due sole uscite: password dimenticata e iscrizione', () {
    test('il login non propone più il ripristino come ingresso', () {
      final login = _sorgente('lib/features/auth/login_page.dart');
      expect(
        login.contains('Hai acquistato sul sito'),
        isFalse,
        reason:
            'chi non ha una password passa dall\'iscrizione con il codice, '
            'che verifica il possesso della casella; il link no',
      );
      expect(
        RegExp(r"context\.push\('/forgot-password'\)").allMatches(login).length,
        1,
        reason: 'resta la sola «Password dimenticata?»',
      );
      expect(login.contains('kSignupPath'), isTrue);
    });
  });

  group('AuthService — il ripristino non rivela l\'esistenza dell\'account', () {
    final sorgente = _sorgente('lib/core/services/auth_service.dart');

    test('`user-not-found` viene assorbito e trattato come successo', () {
      expect(
        RegExp(
          r"if \(e\.code == 'user-not-found'\) return;",
        ).hasMatch(sorgente),
        isTrue,
        reason:
            'senza questa riga la pagina distingue un indirizzo registrato da '
            'uno che non lo è, ed è un oracolo su chi è iscritto',
      );
    });

    test('gli altri errori NON vengono assorbiti', () {
      // Formato non valido, rete assente, troppi tentativi: nessuno di essi
      // dice se un account esiste, e nasconderli lascerebbe la persona davanti
      // a una schermata che finge di aver funzionato.
      // `lastIndexOf`: la firma compare due volte — nell'interfaccia
      // `PasswordResetSender` e nell'implementazione. Serve la seconda.
      final blocco = sorgente.substring(
        sorgente.lastIndexOf('Future<void> sendPasswordResetEmail'),
      );
      final corpo = blocco.substring(0, blocco.indexOf('\n  }'));
      expect(corpo.contains('throw _handleAuthException(e);'), isTrue);
    });

    test('NON crea account e NON usa createUserWithEmailAndPassword qui', () {
      // `lastIndexOf`: la firma compare due volte — nell'interfaccia
      // `PasswordResetSender` e nell'implementazione. Serve la seconda.
      final blocco = sorgente.substring(
        sorgente.lastIndexOf('Future<void> sendPasswordResetEmail'),
      );
      final corpo = blocco.substring(0, blocco.indexOf('\n  }'));
      expect(corpo.contains('createUserWithEmailAndPassword'), isFalse);
      expect(corpo.contains('signInWith'), isFalse);
    });

    test('non usa fetchSignInMethodsForEmail da nessuna parte', () {
      // Sarebbe il modo più diretto di scoprire se un indirizzo è iscritto
      // e con quale metodo: un oracolo di enumerazione servito su richiesta.
      for (final file in [
        'lib/core/services/auth_service.dart',
        'lib/features/auth/login_page.dart',
        'lib/features/auth/forgot_password_page.dart',
        'lib/features/activation/activation_page.dart',
        'lib/features/activation/paid_activation_service.dart',
        'lib/features/signup/signup_service.dart',
        'lib/features/signup/signup_cubit.dart',
        'lib/features/signup/signup_page.dart',
      ]) {
        expect(
          _sorgente(file).contains('fetchSignInMethodsForEmail'),
          isFalse,
          reason: file,
        );
      }
    });

    test('non introduce custom token né link di accesso', () {
      // Il custom token esiste, ma in UN posto solo: `SignupService`, dove
      // lo consegna il server dopo aver verificato il codice. Qui no.
      for (final vietato in [
        'signInWithCustomToken',
        'createCustomToken',
        'signInWithEmailLink',
        'sendSignInLinkToEmail',
      ]) {
        expect(sorgente.contains(vietato), isFalse, reason: vietato);
      }
    });
  });

  group('la pagina — un solo esito, sempre lo stesso', () {
    Future<void> monta(WidgetTester tester, {_FakeReset? fake}) =>
        tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(),
            home: ForgotPasswordPage(service: fake ?? _FakeReset()),
          ),
        );

    testWidgets('si può chiedere assistenza senza una sessione', (
      tester,
    ) async {
      await monta(tester);
      await tester.ensureVisible(find.text('Assistenza'));
      await tester.tap(find.text('Assistenza'));
      await tester.pumpAndSettle();
      expect(find.text('support@fantayoupong.it'), findsOneWidget);
    });

    testWidgets('la risposta tardiva rispetta la chiusura della pagina', (
      tester,
    ) async {
      final pending = Completer<void>();
      await monta(tester, fake: _FakeReset(pending: pending.future));
      await tester.enterText(find.byType(TextField), 'chi@esempio.it');
      await tester.ensureVisible(find.text('Invia il link'));
      await tester.tap(find.text('Invia il link'));
      await tester.pump();
      await tester.pumpWidget(const SizedBox.shrink());
      pending.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('un indirizzo valido produce l\'esito generico', (
      tester,
    ) async {
      final fake = _FakeReset();
      await monta(tester, fake: fake);
      await tester.enterText(
        find.byType(TextField),
        'chi.l.ha.dimenticata@esempio.it',
      );
      await tester.ensureVisible(find.text('Invia il link'));
      await tester.tap(find.text('Invia il link'));
      await tester.pumpAndSettle();

      expect(fake.richieste, ['chi.l.ha.dimenticata@esempio.it']);
      expect(find.text('Controlla la posta'), findsOneWidget);
      expect(find.textContaining('Se esiste un account'), findsOneWidget);
    });

    testWidgets(
      'account inesistente: SCHERMATA IDENTICA a quella di uno esistente',
      (tester) async {
        // `AuthService` assorbe `user-not-found`, quindi la pagina vede un
        // successo in entrambi i casi. È qui che si verifica che il risultato
        // visibile non dipenda dall'esistenza dell'account.
        final esistente = _FakeReset();
        await monta(tester, fake: esistente);
        await tester.enterText(find.byType(TextField), 'esiste@esempio.it');
        await tester.ensureVisible(find.text('Invia il link'));
        await tester.tap(find.text('Invia il link'));
        await tester.pumpAndSettle();
        final testiEsistente = _testiVisibili(tester);

        // Albero smontato: il secondo montaggio deve partire pulito, non
        // riusare lo stato del primo.
        await tester.pumpWidget(const SizedBox.shrink());
        final inesistente = _FakeReset();
        await monta(tester, fake: inesistente);
        await tester.enterText(find.byType(TextField), 'mai.vista@esempio.it');
        await tester.ensureVisible(find.text('Invia il link'));
        await tester.tap(find.text('Invia il link'));
        await tester.pumpAndSettle();
        final testiInesistente = _testiVisibili(tester);

        expect(
          testiInesistente,
          equals(testiEsistente),
          reason:
              'due schermate diverse per due indirizzi diversi sono un modo '
              'per scoprire chi è iscritto',
        );
      },
    );

    testWidgets('un guasto vero viene mostrato, non nascosto', (tester) async {
      // Rete assente non dice se un account esista: nasconderlo lascerebbe la
      // persona davanti a una schermata che finge di aver funzionato.
      final fake = _FakeReset(errore: 'Assenza di connessione internet.');
      await monta(tester, fake: fake);
      await tester.enterText(find.byType(TextField), 'chi@esempio.it');
      await tester.ensureVisible(find.text('Invia il link'));
      await tester.tap(find.text('Invia il link'));
      await tester.pumpAndSettle();

      expect(find.text('Assenza di connessione internet.'), findsOneWidget);
      expect(find.textContaining('Se esiste un account'), findsNothing);
    });

    testWidgets(
      'il titolo parla solo a chi l\'ha dimenticata, con lessico neutro',
      (tester) async {
        await monta(tester);
        expect(find.text('Password dimenticata'), findsOneWidget);
        final testi = tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => (t.data ?? '').toLowerCase())
            .join(' | ');
        for (final vietato in ['acquist', 'pagat', 'abbonament', 'sito']) {
          expect(
            testi.contains(vietato),
            isFalse,
            reason:
                'contiene "$vietato": questa pagina non è più una porta '
                'd\'ingresso per chi non ha mai avuto una password',
          );
        }
      },
    );

    testWidgets('un\'email malformata è respinta prima della rete', (
      tester,
    ) async {
      await monta(tester);
      await tester.enterText(find.byType(TextField), 'non-una-email');
      await tester.ensureVisible(find.text('Invia il link'));
      await tester.tap(find.text('Invia il link'));
      await tester.pump();

      expect(find.text('Inserisci un\'email valida.'), findsOneWidget);
      // Il formato NON è un indizio sull'esistenza: dirlo è corretto.
      expect(find.textContaining('Se esiste un account'), findsNothing);
    });

    testWidgets('un campo vuoto chiede di compilarlo', (tester) async {
      await monta(tester);
      await tester.ensureVisible(find.text('Invia il link'));
      await tester.tap(find.text('Invia il link'));
      await tester.pump();
      expect(find.text('Inserisci il tuo indirizzo email.'), findsOneWidget);
    });

    test('l\'esito è condizionale e non conferma nessun invio', () {
      final testo = kEsitoLinkPasswordGenerico.toLowerCase();
      expect(testo, contains('se esiste un account'));
      // Nessuna affermazione che l'email sia partita: sarebbe, di per sé, la
      // risposta alla domanda «questo indirizzo è registrato?».
      for (final vietato in [
        'ti abbiamo inviato',
        'email inviata',
        'abbiamo mandato',
      ]) {
        expect(testo.contains(vietato), isFalse, reason: vietato);
      }
    });

    test('la pagina usa quella costante e non un testo scritto sul posto', () {
      final pagina = _sorgente('lib/features/auth/forgot_password_page.dart');
      expect(pagina.contains('kEsitoLinkPasswordGenerico'), isTrue);
      expect(
        pagina.contains("'Controlla la posta (e lo spam).'"),
        isFalse,
        reason:
            'il vecchio esito affermava un invito che non possiamo affermare',
      );
    });
  });

  group(
    'politica di password — il campo e l\'errore dicono la stessa cosa',
    () {
      test('il codice della politica di progetto è tradotto', () {
        final sorgente = _sorgente('lib/core/services/auth_service.dart');
        expect(
          sorgente.contains("case 'password-does-not-meet-requirements':"),
          isTrue,
          reason:
              'senza, chi sceglie una password debole vede «Errore Firebase '
              '(password-does-not-meet-requirements)» — cioè il ramo default',
        );
        expect(sorgente.contains("case 'weak-password':"), isTrue);
      });

      test('l\'iscrizione promette la regola vera, dalla stessa lista', () {
        final pagina = _sorgente('lib/features/signup/signup_page.dart');
        final servizio = _sorgente('lib/features/signup/signup_service.dart');
        // La pagina non ripete piu' la frase: mostra l'elenco spuntabile, che
        // legge `kRequisitiPassword` — la stessa lista da cui esce la frase.
        expect(pagina.contains('RequisitiPassword('), isTrue);
        expect(
          _sorgente(
            'lib/core/widgets/requisiti_password.dart',
          ).contains('kRequisitiPassword'),
          isTrue,
        );
        expect(
          servizio.contains('kRequisitiPasswordTesto'),
          isTrue,
          reason: 'il rifiuto del server si traduce con la stessa costante',
        );
        expect(
          pagina.contains("'Almeno 6 caratteri'"),
          isFalse,
          reason:
              'prometteva 6 caratteri mentre il progetto ne pretende 8 con una '
              'maiuscola e una cifra: il salvataggio falliva DOPO aver fatto '
              'compilare tutto il modulo',
        );
      });
    },
  );
}
