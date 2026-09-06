import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/account_status/account_status.dart';
import 'package:fyp/core/app_mode/app_mode_errors.dart';
import 'package:fyp/core/models/activation_errors.dart';

void main() {
  group('activationErrorCode', () {
    test('legge `codice` e il sinonimo `reason`', () {
      expect(activationErrorCode({'codice': 'NO_PAID_CLAIM'}), 'NO_PAID_CLAIM');
      expect(activationErrorCode({'reason': 'NAME_INVALID'}), 'NAME_INVALID');
    });

    test('null per details assenti, non-mappa o vuoti', () {
      expect(activationErrorCode(null), isNull);
      expect(activationErrorCode('NO_PAID_CLAIM'), isNull);
      expect(activationErrorCode({'codice': ''}), isNull);
      expect(activationErrorCode({'altro': 'x'}), isNull);
    });
  });

  group('precedenze — blocco e modalità operativa vincono', () {
    test('USER_BLOCKED usa il messaggio condiviso del blocco', () {
      expect(
        activationErrorMessage('failed-precondition', 'testo del server', {
          'codice': kUserBlockedCode,
        }),
        kUserBlockedMessage,
      );
    });

    test('il messaggio di blocco NON dice che il pagamento è stato usato', () {
      // Il server, davanti a un account sospeso, esce SENZA consumare il
      // diritto: il pagamento resta riscuotibile. Un testo che suggerisse il
      // contrario spaventerebbe per un fatto che non è avvenuto.
      final testo = activationErrorMessage('failed-precondition', null, {
        'codice': kUserBlockedCode,
      }).toLowerCase();
      for (final parola in ['pagamento', 'acquisto', 'consumat', 'usato']) {
        expect(testo.contains(parola), isFalse, reason: 'contiene "$parola"');
      }
    });

    test('APP_MODE_BLOCK usa il messaggio della modalità operativa', () {
      expect(
        activationErrorMessage('failed-precondition', null, {
          'codice': kAppModeBlockCode,
        }),
        kAppModeBlockMessage,
      );
    });
  });

  group('copertura dei codici', () {
    test('ogni codice noto ha un messaggio dedicato, non quello generico', () {
      const generico = 'Attivazione non riuscita. Riprova.';
      for (final codice in kActivationErrorCodesNoti) {
        final messaggio = activationErrorMessage('internal', null, {
          'codice': codice,
        });
        expect(
          messaggio,
          isNot(generico),
          reason: '$codice cade nel messaggio generico',
        );
        expect(messaggio, isNotEmpty);
      }
    });

    test('i codici combaciano con quelli di paid_claim.js', () {
      expect(ActivationErrorCodes.noPaidClaim, 'NO_PAID_CLAIM');
      expect(ActivationErrorCodes.unsupportedSeason, 'UNSUPPORTED_SEASON');
      expect(ActivationErrorCodes.claimInvalid, 'CLAIM_INVALID');
      expect(
        ActivationErrorCodes.claimAlreadyRedeemed,
        'CLAIM_ALREADY_REDEEMED',
      );
      expect(ActivationErrorCodes.seasonNotConfigured, 'SEASON_NOT_CONFIGURED');
      expect(ActivationErrorCodes.nameInvalid, 'NAME_INVALID');
      expect(ActivationErrorCodes.userBlocked, 'USER_BLOCKED');
    });
  });

  group('NO_PAID_CLAIM resta ambiguo', () {
    // Il server usa lo stesso codice per «non hai mai pagato» e «quel diritto
    // è di un altro account». Il client non deve ricostruire la differenza,
    // né lasciarla intuire: sarebbe un oracolo su chi ha pagato.
    final messaggio = activationErrorMessage('not-found', null, {
      'codice': ActivationErrorCodes.noPaidClaim,
    });

    test('non nomina l\'email né suggerisce di provarne un\'altra', () {
      final testo = messaggio.toLowerCase();
      for (final parola in [
        'email',
        'indirizzo',
        'mail',
        'un altro account',
        'non esiste',
        'non risulta registrat',
      ]) {
        expect(
          testo.contains(parola),
          isFalse,
          reason: 'il messaggio contiene "$parola": è un indizio di troppo',
        );
      }
    });

    test('parla dell\'account con cui si è entrati, non dell\'indirizzo', () {
      expect(messaggio.toLowerCase(), contains('questo account'));
    });

    test('è indistinguibile dal caso "diritto di un altro uid"', () {
      // Il backend manda lo stesso codice per i due casi: il client, di
      // conseguenza, mostra necessariamente lo stesso testo. La prova esiste
      // perché qualcuno, un giorno, sarà tentato di separarli.
      final a = activationErrorMessage('not-found', 'mai pagato', {
        'codice': ActivationErrorCodes.noPaidClaim,
      });
      final b = activationErrorMessage('not-found', 'intestato ad altri', {
        'codice': ActivationErrorCodes.noPaidClaim,
      });
      expect(a, b);
    });
  });

  group('errori di trasporto', () {
    test('unauthenticated invita a rientrare', () {
      expect(
        activationErrorMessage('unauthenticated', null, null),
        contains('Accedi di nuovo'),
      );
    });

    test('rete non raggiungibile', () {
      for (final code in ['unavailable', 'deadline-exceeded']) {
        expect(
          activationErrorMessage(code, null, null),
          contains('connessione'),
          reason: code,
        );
      }
    });

    test(
      'senza codice noto si usa il messaggio del server, poi il generico',
      () {
        expect(
          activationErrorMessage('internal', 'guasto lato server', null),
          'guasto lato server',
        );
        expect(
          activationErrorMessage('internal', null, null),
          'Attivazione non riuscita. Riprova.',
        );
      },
    );
  });

  group('ActivationException — le uscite della UI', () {
    test('NAME_INVALID riapre il modulo', () {
      const e = ActivationException(
        'x',
        codice: ActivationErrorCodes.nameInvalid,
      );
      expect(e.nomiDaCorreggere, isTrue);
      expect(e.senzaRitentativo, isFalse);
    });

    test('i rifiuti definitivi non offrono "Riprova"', () {
      for (final codice in [
        ActivationErrorCodes.noPaidClaim,
        ActivationErrorCodes.claimAlreadyRedeemed,
        ActivationErrorCodes.claimInvalid,
        ActivationErrorCodes.unsupportedSeason,
      ]) {
        expect(
          ActivationException('x', codice: codice).senzaRitentativo,
          isTrue,
          reason: codice,
        );
      }
    });

    test('un guasto transitorio resta ritentabile', () {
      const e = ActivationException('rete assente');
      expect(e.senzaRitentativo, isFalse);
      expect(e.nomiDaCorreggere, isFalse);
      expect(e.toString(), 'rete assente');
    });

    test(
      'SEASON_NOT_CONFIGURED è ritentabile: è una condizione passeggera',
      () {
        const e = ActivationException(
          'x',
          codice: ActivationErrorCodes.seasonNotConfigured,
        );
        expect(e.senzaRitentativo, isFalse);
      },
    );
  });
}
