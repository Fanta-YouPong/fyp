import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/account_status/account_status.dart';
import 'package:fyp/core/app_mode/app_mode_errors.dart';
import 'package:fyp/core/models/league_errors.dart';

void main() {
  group('estrazione del codice macchina', () {
    test('legge `codice`, la convenzione della repo', () {
      expect(
        leagueErrorCode({'codice': LeagueErrorCodes.leagueFull}),
        LeagueErrorCodes.leagueFull,
      );
    });

    test('accetta anche `reason` come sinonimo', () {
      // I due nomi convivono perché il contratto con gestfyp non deve
      // rompersi su un dettaglio di nomenclatura: i valori sono disgiunti,
      // quindi non c'è ambiguità.
      expect(
        leagueErrorCode({'reason': LeagueErrorCodes.inviteRevoked}),
        LeagueErrorCodes.inviteRevoked,
      );
    });

    test('null quando non c\'è niente di utile', () {
      expect(leagueErrorCode(null), isNull);
      expect(leagueErrorCode('stringa'), isNull);
      expect(leagueErrorCode(const {}), isNull);
      expect(leagueErrorCode(const {'codice': ''}), isNull);
      expect(leagueErrorCode(const {'codice': 42}), isNull);
    });
  });

  group('messaggi per l\'utente', () {
    test('il blocco dell\'account ha la precedenza su tutto', () {
      // Un utente sospeso deve leggere che è sospeso, non che la lega è
      // piena: il primo è il motivo vero, il secondo è un dettaglio che non
      // può risolvere.
      expect(
        leagueErrorMessage('failed-precondition', 'x', {
          'codice': kUserBlockedCode,
        }),
        kUserBlockedMessage,
      );
    });

    test('la modalità operativa viene prima del motivo di merito', () {
      expect(
        leagueErrorMessage('failed-precondition', 'x', {
          'codice': kAppModeBlockCode,
        }),
        kAppModeBlockMessage,
      );
    });

    test('limite personale: il testo è quello previsto dal prodotto', () {
      expect(
        leagueErrorMessage('failed-precondition', 'server text', {
          'codice': LeagueErrorCodes.leagueLimitReached,
        }),
        'Non puoi entrare in altre leghe.',
      );
    });

    test('già membro non suona come un guasto', () {
      expect(
        leagueErrorMessage('failed-precondition', null, {
          'codice': LeagueErrorCodes.alreadyMember,
        }),
        'Sei già in questa lega',
      );
    });

    test('ogni codice ha un messaggio dedicato, nessuno cade nel generico', () {
      const tutti = [
        LeagueErrorCodes.entitlementMissing,
        LeagueErrorCodes.leagueLimitReached,
        LeagueErrorCodes.leagueFull,
        LeagueErrorCodes.alreadyMember,
        LeagueErrorCodes.inviteInvalid,
        LeagueErrorCodes.inviteRevoked,
        LeagueErrorCodes.inviteExpired,
        LeagueErrorCodes.leagueUnavailable,
        LeagueErrorCodes.notAuthorized,
        LeagueErrorCodes.nameInvalid,
        LeagueErrorCodes.modeInvalid,
      ];
      for (final c in tutti) {
        final msg = leagueErrorMessage('failed-precondition', 'grezzo', {
          'codice': c,
        });
        expect(msg, isNot('grezzo'), reason: 'codice senza messaggio: $c');
        expect(msg, isNot('Operazione non riuscita. Riprova.'));
      }
    });

    test('rete irraggiungibile: si dice cosa fare', () {
      expect(leagueErrorMessage('unavailable', null), contains('connessione'));
      expect(
        leagueErrorMessage('deadline-exceeded', null),
        contains('connessione'),
      );
    });

    test('sessione scaduta manda a rifare l\'accesso', () {
      expect(leagueErrorMessage('unauthenticated', null), contains('Accedi'));
    });

    test('senza codice si usa il messaggio del server, poi un fallback', () {
      expect(
        leagueErrorMessage('internal', 'Dettaglio dal server'),
        'Dettaglio dal server',
      );
      expect(
        leagueErrorMessage('internal', null),
        'Operazione non riuscita. Riprova.',
      );
    });
  });

  group('eccezione di dominio', () {
    test('gli esiti con una via d\'uscita sono distinti dagli errori', () {
      // La pagina di conferma mostra un'AZIONE per questi, non un errore.
      for (final c in const [
        LeagueErrorCodes.alreadyMember,
        LeagueErrorCodes.leagueLimitReached,
        LeagueErrorCodes.leagueFull,
        LeagueErrorCodes.entitlementMissing,
      ]) {
        expect(LeagueException('x', codice: c).haUscita, isTrue, reason: c);
      }
      expect(
        const LeagueException(
          'x',
          codice: LeagueErrorCodes.nameInvalid,
        ).haUscita,
        isFalse,
      );
      expect(const LeagueException('x').haUscita, isFalse);
    });
  });
}
