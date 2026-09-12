// IL FLUSSO D'ISCRIZIONE, passo per passo, senza widget e senza Firebase.
//
// Le regole difese qui:
//   1. il doppio tocco produce UNA richiesta;
//   2. l'esito della richiesta del codice è SEMPRE lo stesso;
//   3. «inizia impostazione password» precede il token, e si ritira se il
//      token fallisce;
//   4. il reinvio aspetta il conto alla rovescia.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/signup_errors.dart';
import 'package:fyp/core/services/auth_service.dart';
import 'package:fyp/features/signup/signup_cubit.dart';
import 'package:fyp/features/signup/signup_state.dart';

import 'fake_signup_api.dart';

void main() {
  late FakeSignupApi api;
  late FakeTracker tracker;
  late SignupCubit cubit;

  setUp(() {
    api = FakeSignupApi();
    tracker = FakeTracker(api.diario);
    cubit = SignupCubit(api: api, tracker: tracker);
  });

  // `close()` una volta sola: un cubit chiuso dentro un `testWidgets` ha il
  // suo future nella zona a tempo finto del tester, e attenderlo di nuovo da
  // qui — fuori da quella zona — non tornerebbe mai.
  tearDown(() async {
    if (!cubit.isClosed) await cubit.close();
  });

  /// Porta il cubit al passo del codice con un'email valida.
  Future<void> alCodice() async {
    await cubit.richiediCodice('chi@esempio.it');
    expect(cubit.state.passo, PassoIscrizione.codice);
  }

  group('passo 1 — la richiesta del codice', () {
    test('email vuota o malformata: nessuna chiamata', () async {
      await cubit.richiediCodice('   ');
      expect(cubit.state.errore, 'Inserisci il tuo indirizzo email.');
      await cubit.richiediCodice('non-una-email');
      expect(cubit.state.errore, 'Inserisci un\'email valida.');
      expect(api.richieste, isEmpty);
      expect(cubit.state.passo, PassoIscrizione.email);
    });

    test(
      'email valida: chiamata con il trim, poi il passo del codice',
      () async {
        await cubit.richiediCodice('  chi@esempio.it ');
        expect(api.richieste, ['chi@esempio.it']);
        expect(cubit.state.email, 'chi@esempio.it');
        expect(cubit.state.passo, PassoIscrizione.codice);
        expect(cubit.state.avviso, kEsitoCodiceGenerico);
        expect(cubit.state.inCorso, isFalse);
      },
    );

    test('l\'esito è lo STESSO per due email diverse', () async {
      // Il server risponde `{ok:true}` a chiunque: il cubit non ha modo di
      // sapere se l'email è iscritta, e la prova fissa che non lo inventi.
      await cubit.richiediCodice('iscritta@esempio.it');
      final a = cubit.state.copyWith(email: '');
      await cubit.close();

      api = FakeSignupApi();
      cubit = SignupCubit(api: api, tracker: FakeTracker());
      await cubit.richiediCodice('sconosciuta@esempio.it');
      final b = cubit.state.copyWith(email: '');
      expect(b, a);
    });

    test('un doppio tocco produce UNA richiesta', () async {
      api.cancelloRichiesta = _cancello();
      final prima = cubit.richiediCodice('chi@esempio.it');
      final seconda = cubit.richiediCodice('chi@esempio.it');
      expect(cubit.state.inCorso, isTrue);
      api.cancelloRichiesta!.complete();
      await Future.wait([prima, seconda]);
      expect(api.richieste.length, 1);
    });

    test(
      'un errore del server resta sull\'email, con il suo messaggio',
      () async {
        api.erroreRichiesta = const SignupException(
          'Hai fatto troppe richieste.',
          codice: SignupErrorCodes.rateLimited,
        );
        await cubit.richiediCodice('chi@esempio.it');
        expect(cubit.state.passo, PassoIscrizione.email);
        expect(cubit.state.errore, 'Hai fatto troppe richieste.');
        expect(cubit.state.codiceErrore, SignupErrorCodes.rateLimited);
        expect(cubit.state.inCorso, isFalse);
      },
    );

    test('un\'eccezione non prevista non lascia il cubit in attesa', () async {
      api.erroreRichiesta = StateError('imprevisto');
      await cubit.richiediCodice('chi@esempio.it');
      expect(cubit.state.inCorso, isFalse);
      expect(cubit.state.errore, 'Iscrizione non riuscita. Riprova.');
    });
  });

  group('passo 2 — il codice', () {
    test('accetta SOLO sei cifre', () async {
      await alCodice();
      for (final brutto in ['', '12345', '1234567', '12345a', ' 12 34 ']) {
        await cubit.verificaCodice(brutto);
        expect(cubit.state.errore, 'Inserisci le 6 cifre del codice.');
      }
      expect(api.verifiche, isEmpty);
    });

    test(
      'codice valido: verifica → inizia → token, in QUEST\'ORDINE',
      () async {
        await alCodice();
        await cubit.verificaCodice(' 123456 ');
        expect(api.verifiche, [('chi@esempio.it', '123456')]);
        expect(api.token, ['token-123456']);
        expect(cubit.state.passo, PassoIscrizione.password);
        expect(cubit.state.reinvioFra, 0);
        // La dichiarazione al router precede l'apertura della sessione:
        // l'evento di autenticazione arriva subito dopo il token.
        expect(api.diario, ['richiedi', 'verifica', 'inizia', 'token']);
        expect(tracker.pendente, isTrue);
      },
    );

    test('codice rifiutato: nessun token, nessuna dichiarazione', () async {
      await alCodice();
      api.erroreVerifica = const SignupException(
        'Codice non valido o scaduto.',
        codice: SignupErrorCodes.codeInvalid,
      );
      await cubit.verificaCodice('000000');
      expect(api.token, isEmpty);
      expect(tracker.inizi, 0);
      expect(cubit.state.passo, PassoIscrizione.codice);
      expect(cubit.state.serveNuovoCodice, isTrue);
    });

    test('token fallito: la dichiarazione si RITIRA', () async {
      await alCodice();
      api.erroreToken = const SignupException('Iscrizione non riuscita.');
      await cubit.verificaCodice('123456');
      expect(tracker.inizi, 1);
      expect(tracker.conclusioni, 1);
      expect(tracker.pendente, isFalse);
      expect(cubit.state.passo, PassoIscrizione.codice);
      expect(cubit.state.errore, 'Iscrizione non riuscita.');
    });

    test('un doppio tocco su Verifica consuma UN tentativo', () async {
      await alCodice();
      api.cancelloVerifica = _cancello();
      final prima = cubit.verificaCodice('123456');
      final seconda = cubit.verificaCodice('123456');
      api.cancelloVerifica!.complete();
      await Future.wait([prima, seconda]);
      expect(api.verifiche.length, 1);
    });

    test('«Cambia email» torna indietro SENZA chiamare il server', () async {
      await alCodice();
      cubit.cambiaEmail();
      expect(cubit.state.passo, PassoIscrizione.email);
      expect(cubit.state.email, 'chi@esempio.it', reason: 'resta precompilata');
      expect(api.richieste.length, 1);
    });
  });

  group('il reinvio e il conto alla rovescia', () {
    // `testWidgets` e non `test`: i timer del cubit girano nel tempo FINTO
    // del tester, e `pump(Duration)` lo fa avanzare. Senza, la prova
    // aspetterebbe sessanta secondi veri.
    testWidgets('subito dopo la richiesta il reinvio NON è disponibile', (
      tester,
    ) async {
      await cubit.richiediCodice('chi@esempio.it');
      expect(cubit.state.reinvioFra, 60);
      expect(cubit.state.reinvioDisponibile, isFalse);

      await cubit.reinviaCodice();
      expect(api.richieste.length, 1, reason: 'nessun secondo invio');

      await tester.pump(const Duration(seconds: 30));
      expect(cubit.state.reinvioFra, 30);
      expect(cubit.state.reinvioDisponibile, isFalse);

      await tester.pump(const Duration(seconds: 30));
      expect(cubit.state.reinvioFra, 0);
      expect(cubit.state.reinvioDisponibile, isTrue);

      await cubit.reinviaCodice();
      expect(api.richieste, ['chi@esempio.it', 'chi@esempio.it']);
      expect(cubit.state.avviso, kEsitoCodiceGenerico);
      expect(cubit.state.reinvioFra, 60, reason: 'il conto riparte');
      // Il conto ripartito va fermato qui: il tester segnala i timer rimasti.
      await cubit.close();
    });

    testWidgets('l\'attesa è iniettabile e vale 60 secondi in produzione', (
      tester,
    ) async {
      expect(SignupCubit.kAttesaReinvio, const Duration(seconds: 60));
      final breve = SignupCubit(
        api: api,
        tracker: tracker,
        attesaReinvio: const Duration(seconds: 2),
      );
      await breve.richiediCodice('chi@esempio.it');
      expect(breve.state.reinvioFra, 2);
      await tester.pump(const Duration(seconds: 2));
      expect(breve.state.reinvioDisponibile, isTrue);
      await breve.close();
    });

    testWidgets('chiudere il cubit ferma il conto alla rovescia', (
      tester,
    ) async {
      await cubit.richiediCodice('chi@esempio.it');
      await cubit.close();
      // Un timer vivo emetterebbe su un cubit chiuso e farebbe fallire il
      // pump con un'eccezione; e il tester segnala i timer rimasti.
      await tester.pump(const Duration(seconds: 90));
    });

    testWidgets('«Cambia email» ferma il conto e lo azzera', (tester) async {
      await cubit.richiediCodice('chi@esempio.it');
      cubit.cambiaEmail();
      expect(cubit.state.reinvioFra, 0);
      await tester.pump(const Duration(seconds: 90));
    });
  });

  group('passo 3 — la password', () {
    Future<void> allaPassword() async {
      await alCodice();
      await cubit.verificaCodice('123456');
      expect(cubit.state.passo, PassoIscrizione.password);
    }

    test('vuota o non coincidente: nessuna chiamata', () async {
      await allaPassword();
      await cubit.impostaPassword('', '');
      expect(cubit.state.errore, 'Compila password e conferma.');
      await cubit.impostaPassword('Segreta1!', 'Segreta2!');
      expect(cubit.state.errore, 'Le password non coincidono.');
      expect(api.password, isEmpty);
      expect(tracker.pendente, isTrue, reason: 'il contenimento regge');
    });

    test('salvata: il contenimento finisce e il passo è concluso', () async {
      await allaPassword();
      await cubit.impostaPassword('Segreta1!', 'Segreta1!');
      expect(api.password, ['Segreta1!']);
      expect(tracker.pendente, isFalse);
      expect(cubit.state.passo, PassoIscrizione.conclusa);
      expect(api.diario.last, 'concludi');
      expect(
        api.diario.indexOf('password'),
        lessThan(api.diario.indexOf('concludi')),
        reason: 'si rilascia DOPO che la password esiste, mai prima',
      );
    });

    test('non conforme: il giro di rete non parte nemmeno', () async {
      // Il cancello sta PRIMA della rete: l'elenco spuntabile sotto il campo
      // mostra la stessa lista, quindi l'utente sa gia' cosa manca e un
      // rifiuto del server non aggiungerebbe niente.
      await allaPassword();
      await cubit.impostaPassword('corta', 'corta');
      expect(cubit.state.passo, PassoIscrizione.password);
      expect(cubit.state.errore, kRequisitiPasswordTesto);
      expect(api.password, isEmpty);
      expect(tracker.pendente, isTrue);
      expect(cubit.state.serveNuovoAccesso, isFalse);
    });

    test('manca solo il carattere speciale: stesso rifiuto', () async {
      await allaPassword();
      await cubit.impostaPassword('Segreta1x', 'Segreta1x');
      expect(cubit.state.errore, kRequisitiPasswordTesto);
      expect(api.password, isEmpty);
    });

    test(
      'rifiutata dalla politica del server: si resta, con la regola vera',
      () async {
        // Conforme per il client, rifiutata dal server: e' il caso in cui la
        // console fosse piu' severa dell'elenco.
        await allaPassword();
        api.errorePassword = SignupException(
          kRequisitiPasswordTesto,
          codice: SignupErrorCodes.passwordWeak,
        );
        await cubit.impostaPassword('Segreta1!', 'Segreta1!');
        expect(cubit.state.passo, PassoIscrizione.password);
        expect(cubit.state.errore, contains('Almeno 8 caratteri'));
        expect(tracker.pendente, isTrue);
        expect(cubit.state.serveNuovoAccesso, isFalse);
      },
    );

    test('accesso non recente: serve un nuovo codice', () async {
      await allaPassword();
      api.errorePassword = const SignupException(
        'Serve un accesso recente.',
        codice: SignupErrorCodes.recentLoginRequired,
      );
      await cubit.impostaPassword('Segreta1!', 'Segreta1!');
      expect(cubit.state.serveNuovoAccesso, isTrue);
      expect(tracker.pendente, isTrue, reason: 'la sessione c\'è ancora');
    });

    test('ricomincia: esce, POI rilascia, e torna all\'email', () async {
      await allaPassword();
      await cubit.ricomincia();
      expect(api.uscite, 1);
      expect(tracker.pendente, isFalse);
      expect(
        api.diario.indexOf('esci'),
        lessThan(api.diario.lastIndexOf('concludi')),
        reason: 'rilasciare prima dell\'uscita esporrebbe /attivazione',
      );
      expect(cubit.state.passo, PassoIscrizione.email);
      expect(cubit.state.email, 'chi@esempio.it');
    });
  });

  group('ripresa al riavvio', () {
    test('parte dalla password, senza email e senza conto alla rovescia', () {
      cubit.riprendiDallaPassword();
      expect(cubit.state.passo, PassoIscrizione.password);
      expect(cubit.state.ripresa, isTrue);
      expect(cubit.state.email, isEmpty);
      expect(cubit.state.reinvioFra, 0);
    });

    test('da lì la password si salva come nel flusso normale', () async {
      cubit.riprendiDallaPassword();
      await cubit.impostaPassword('Segreta1!', 'Segreta1!');
      expect(api.password, ['Segreta1!']);
      expect(tracker.conclusioni, 1);
      expect(cubit.state.passo, PassoIscrizione.conclusa);
    });
  });
}

Completer<void> _cancello() => Completer<void>();
