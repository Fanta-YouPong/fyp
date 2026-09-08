// CONTRATTO D'ERRORE DELLA SCHEDA PRONOSTICI (fyp #58, TP-001).
//
// I codici sono lo specchio di `CODICE` in
// `gestfyp/functions/predictions_save.js`, che `savePronostici` rilancia come
// `HttpsError('failed-precondition', …, {codice})`. Nessuno deve cadere nel
// messaggio generico: se ci cade, chi legge riceve il testo scritto per un
// log invece di una frase che dice cosa fare.

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/account_status/account_status.dart';
import 'package:fyp/core/app_mode/app_mode_errors.dart';
import 'package:fyp/core/models/pronostici_errors.dart';

void main() {
  group('pronosticiErrorCode', () {
    test('legge `codice` e, come sinonimo, `reason`', () {
      expect(
        pronosticiErrorCode({'codice': 'deadlineSuperata'}),
        PronosticiErrorCodes.deadlineSuperata,
      );
      expect(
        pronosticiErrorCode({'reason': 'opzioneNonAmmessa'}),
        PronosticiErrorCodes.opzioneNonAmmessa,
      );
    });

    test('details assente o non-mappa ⇒ null', () {
      expect(pronosticiErrorCode(null), isNull);
      expect(pronosticiErrorCode('deadlineSuperata'), isNull);
      expect(pronosticiErrorCode({'codice': ''}), isNull);
    });
  });

  group('pronosticiErrorMessage', () {
    test('ogni codice noto ha un messaggio suo', () {
      final generico = pronosticiErrorMessage('failed-precondition', null);
      for (final codice in kPronosticiErrorCodesNoti) {
        final messaggio = pronosticiErrorMessage(
          'failed-precondition',
          'technical detail',
          {'codice': codice},
        );
        expect(messaggio, isNot(generico), reason: codice);
        expect(messaggio, isNot('technical detail'), reason: codice);
        expect(messaggio, isNotEmpty, reason: codice);
      }
    });

    test('la deadline dice che vale l\'ultima scheda salvata', () {
      final m = pronosticiErrorMessage('failed-precondition', null, {
        'codice': PronosticiErrorCodes.deadlineSuperata,
      });
      expect(m, contains('chiusi'));
      expect(m, contains('ultima scheda'));
    });

    test('blocco personale e modalità operativa hanno la precedenza', () {
      // Stessa scala di precedenze di `leagueErrorMessage`: un account
      // sospeso e un'app in manutenzione non sono «la deadline è passata».
      expect(
        pronosticiErrorMessage('permission-denied', null, {
          'codice': kUserBlockedCode,
        }),
        kUserBlockedMessage,
      );
      expect(
        pronosticiErrorMessage('failed-precondition', null, {
          'codice': kAppModeBlockCode,
        }),
        kAppModeBlockMessage,
      );
    });

    test('rete e sessione hanno il loro messaggio', () {
      expect(
        pronosticiErrorMessage('unavailable', null),
        contains('connessione'),
      );
      expect(
        pronosticiErrorMessage('deadline-exceeded', null),
        contains('connessione'),
      );
      expect(
        pronosticiErrorMessage('unauthenticated', null),
        contains('Sessione'),
      );
    });

    test('senza codice noto resta il messaggio del server, se leggibile', () {
      expect(
        pronosticiErrorMessage('internal', 'Qualcosa è andato storto.'),
        'Qualcosa è andato storto.',
      );
      expect(pronosticiErrorMessage('internal', null), isNotEmpty);
    });
  });

  group('PronosticiException', () {
    test('`bloccata` solo per la deadline superata', () {
      const scaduta = PronosticiException(
        'x',
        codice: PronosticiErrorCodes.deadlineSuperata,
      );
      const altra = PronosticiException(
        'x',
        codice: PronosticiErrorCodes.opzioneNonAmmessa,
      );
      expect(scaduta.bloccata, isTrue);
      expect(altra.bloccata, isFalse);
      expect(const PronosticiException('x').bloccata, isFalse);
    });

    test('toString è il messaggio per l\'utente', () {
      expect(const PronosticiException('Riprova.').toString(), 'Riprova.');
    });
  });
}
