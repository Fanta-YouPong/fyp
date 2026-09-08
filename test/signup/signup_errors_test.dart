// IL CONTRATTO D'ERRORE DELL'ISCRIZIONE, e la regola che lo governa: la
// richiesta del codice non deve mai dire se un'email è iscritta.

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/signup_errors.dart';

void main() {
  group('signupErrorCode', () {
    test('legge `codice` e il sinonimo `reason`', () {
      expect(signupErrorCode({'codice': 'CODE_INVALID'}), 'CODE_INVALID');
      expect(signupErrorCode({'reason': 'RATE_LIMITED'}), 'RATE_LIMITED');
    });

    test('null per details assenti, non-mappa o vuoti', () {
      expect(signupErrorCode(null), isNull);
      expect(signupErrorCode('CODE_INVALID'), isNull);
      expect(signupErrorCode({'codice': ''}), isNull);
    });
  });

  group('copertura dei codici', () {
    test('ogni codice del contratto ha un messaggio dedicato', () {
      const generico = 'Iscrizione non riuscita. Riprova.';
      for (final codice in kSignupErrorCodesNoti) {
        final messaggio = signupErrorMessage('internal', null, {
          'codice': codice,
        });
        expect(messaggio, isNot(generico), reason: codice);
        expect(messaggio, isNotEmpty);
      }
    });

    test('i codici combaciano con quelli del backend', () {
      expect(SignupErrorCodes.emailInvalid, 'EMAIL_INVALID');
      expect(SignupErrorCodes.rateLimited, 'RATE_LIMITED');
      expect(SignupErrorCodes.codeInvalid, 'CODE_INVALID');
      expect(SignupErrorCodes.tooManyAttempts, 'TOO_MANY_ATTEMPTS');
    });

    test('i codici gRPC da soli bastano quando details manca', () {
      // Le due forme che il contratto prevede senza `details.codice`.
      expect(
        signupErrorMessage('resource-exhausted', null, null),
        signupErrorMessage('x', null, {'codice': 'RATE_LIMITED'}),
      );
      expect(
        signupErrorMessage('invalid-argument', null, null),
        signupErrorMessage('x', null, {'codice': 'EMAIL_INVALID'}),
      );
    });

    test('rete assente e timeout invitano a controllare la connessione', () {
      for (final code in ['deadline-exceeded', 'unavailable']) {
        expect(
          signupErrorMessage(code, null, null).toLowerCase(),
          contains('connessione'),
        );
      }
    });
  });

  group('CODE_INVALID resta ambiguo', () {
    // Il server usa lo stesso codice per «sbagliato», «scaduto» e «mai
    // richiesto per questa email»: separarli direbbe a chi prova indirizzi
    // se quell'email ha ricevuto un codice.
    final messaggio = signupErrorMessage('failed-precondition', null, {
      'codice': SignupErrorCodes.codeInvalid,
    });

    test('non dice quale dei tre casi si è verificato', () {
      final testo = messaggio.toLowerCase();
      for (final vietato in [
        'mai richiesto',
        'non è iscritt',
        'non risulta',
        'nessun codice',
      ]) {
        expect(testo.contains(vietato), isFalse, reason: vietato);
      }
    });

    test('offre l\'uscita di un nuovo codice', () {
      expect(messaggio.toLowerCase(), contains('nuovo codice'));
      const e = SignupException('x', codice: SignupErrorCodes.codeInvalid);
      expect(e.serveNuovoCodice, isTrue);
      const t = SignupException('x', codice: SignupErrorCodes.tooManyAttempts);
      expect(t.serveNuovoCodice, isTrue);
      const r = SignupException('x', codice: SignupErrorCodes.rateLimited);
      expect(r.serveNuovoCodice, isFalse);
    });
  });

  group('l\'esito generico della richiesta', () {
    test('è condizionale e non conferma nessun invio', () {
      final testo = kEsitoCodiceGenerico.toLowerCase();
      expect(testo, contains('se l\'email è iscritta'));
      expect(testo, contains('6 cifre'));
      for (final vietato in [
        'ti abbiamo inviato',
        'codice inviato',
        'abbiamo mandato',
        'email inviata',
      ]) {
        expect(testo.contains(vietato), isFalse, reason: vietato);
      }
    });

    test('non nomina pagamenti, acquisti o abbonamenti', () {
      final tutti = [
        kEsitoCodiceGenerico,
        for (final codice in kSignupErrorCodesNoti)
          signupErrorMessage('internal', null, {'codice': codice}),
      ].join(' ').toLowerCase();
      for (final vietato in ['acquist', 'pagat', 'pagament', 'abbonament']) {
        expect(tutti.contains(vietato), isFalse, reason: vietato);
      }
    });
  });
}
