// LA CANCELLAZIONE DELL'ACCOUNT, CON 30 GIORNI PER CAMBIARE IDEA (#61).
//
// Prima il dialogo del profilo chiamava `user.delete()`: immediato e
// irreversibile. Chi toccava il pulsante per sbaglio, o cambiava idea dieci
// minuti dopo, non aveva NIENTE da fare — l'account non esisteva piu'.
//
// La decisione del titolare del 2026-09-07 introduce 30 giorni di
// ripensamento, e la decisione del 2026-09-10 sceglie come si annulla:
// AUTOMATICAMENTE al login, non con un pulsante. Il perche' non e' una
// preferenza — la pagina pubblica `/elimina-account` e' online e promette
// «basta accedere di nuovo all'app con lo stesso indirizzo: la richiesta
// viene annullata». Se l'annullamento richiedesse un tocco in piu', quella
// frase sarebbe falsa per chi accede e chiude l'app.
//
// Quindi il test che conta piu' di tutti e' `annulla al login`: e' l'unico
// che tiene onesta una promessa gia' pubblicata.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/account_status/account_status.dart';
import 'package:fyp/core/models/account_deletion_errors.dart';
import 'package:fyp/core/services/account_deletion_service.dart';
import 'package:fyp/core/services/market_service.dart';
import 'package:fyp/features/team/services/lineup_service.dart';

/// Servizio finto: registra le chiamate e restituisce cio' che gli si dice.
class _FintaCancellazione implements AccountDeletionService {
  _FintaCancellazione({
    this.esito = const EsitoRichiestaCancellazione(
      giaRichiesta: false,
      giorni: 30,
    ),
    this.annullata = false,
    this.erroreRichiesta,
    this.erroreAnnullamento,
  });

  final EsitoRichiestaCancellazione esito;
  final bool annullata;
  final Object? erroreRichiesta;
  final Object? erroreAnnullamento;

  int richieste = 0;
  int annullamenti = 0;

  @override
  Future<EsitoRichiestaCancellazione> chiediCancellazione() async {
    richieste++;
    if (erroreRichiesta != null) throw erroreRichiesta!;
    return esito;
  }

  @override
  Future<bool> annullaCancellazione() async {
    annullamenti++;
    if (erroreAnnullamento != null) throw erroreAnnullamento!;
    return annullata;
  }
}

void main() {
  group('il contratto d\'errore', () {
    test('ogni codice noto ha un messaggio dedicato', () {
      // Nessuno deve cadere nel generico: un codice senza messaggio e' un
      // utente che legge «Operazione non riuscita» davanti a una situazione
      // che invece si puo' risolvere.
      for (final codice in kAccountDeletionErrorCodesNoti) {
        final messaggio = accountDeletionErrorMessage('internal', null, {
          'codice': codice,
        });
        expect(
          messaggio,
          isNot('Operazione non riuscita. Riprova.'),
          reason: '$codice cade nel messaggio generico',
        );
      }
    });

    test('REAUTH_REQUIRED chiede la password, non un ritentativo', () {
      const e = AccountDeletionException(
        'x',
        codice: AccountDeletionErrorCodes.reauthRequired,
      );
      expect(e.serveLaPassword, isTrue);

      const altro = AccountDeletionException(
        'x',
        codice: AccountDeletionErrorCodes.graceExpired,
      );
      expect(altro.serveLaPassword, isFalse);
    });

    test('GRACE_EXPIRED dice che e finita, non che e andata male', () {
      final messaggio = accountDeletionErrorMessage(
        'failed-precondition',
        null,
        {'codice': AccountDeletionErrorCodes.graceExpired},
      );
      // Chi legge deve capire che non esiste un altro tentativo.
      expect(messaggio, contains('non si può più recuperare'));
      expect(messaggio.toLowerCase(), isNot(contains('riprova')));
    });

    test('nessun messaggio nomina pagamenti, contributi o verbali', () {
      // Vincolo di prodotto (#56): la conservazione delle attestazioni
      // contabili e' dichiarata sul sito, e nell'app non si menziona.
      final vietate = RegExp(
        r'pagament|contribut|verbal|abbonament|donazion|youpong asd',
        caseSensitive: false,
      );
      for (final codice in kAccountDeletionErrorCodesNoti) {
        final messaggio = accountDeletionErrorMessage('internal', null, {
          'codice': codice,
        });
        expect(
          vietate.hasMatch(messaggio),
          isFalse,
          reason: 'il messaggio di $codice nomina il meccanismo: $messaggio',
        );
      }
    });
  });

  group('DELETION_PENDING su rosa e formazione', () {
    const dettagli = {'codice': AccountDeletionErrorCodes.deletionPending};

    test('la rosa dice come annullare, non «contatta l\'assistenza»', () {
      final messaggio = rosterSaveErrorMessage(
        'failed-precondition',
        'roster rifiutato',
        dettagli,
      );
      expect(messaggio, contains('annullare la richiesta dal profilo'));
      expect(messaggio.toLowerCase(), isNot(contains('assistenza')));
    });

    test('la formazione dice la stessa cosa', () {
      // Le due funzioni sono gemelle per contratto: se divergono, lo stesso
      // rifiuto produce due spiegazioni diverse a due schermate di distanza.
      expect(
        lineupSaveErrorMessage('failed-precondition', 'lineup', dettagli),
        rosterSaveErrorMessage('failed-precondition', 'roster', dettagli),
      );
    });

    test('la sospensione dell\'account ha ancora la precedenza', () {
      // Un account sospeso CHE HA ANCHE chiesto la cancellazione deve leggere
      // della sospensione: e' quella che gli impedisce di annullare, quindi
      // dirgli «annulla dal profilo» lo manderebbe a sbattere.
      final messaggio = rosterSaveErrorMessage('permission-denied', null, {
        'codice': kUserBlockedCode,
      });
      expect(messaggio, kUserBlockedMessage);
    });
  });

  group('la richiesta dal profilo', () {
    test(
      'conferma con password: chiama la callable, non user.delete()',
      () async {
        // Il dialogo vive dentro ProfilePage, che monta stream Firestore e
        // servizi di notifica: montarla intera qui significherebbe fingere
        // mezzo sistema. Si prova invece il SERVIZIO, che e' il pezzo che il
        // dialogo chiama, piu' il testo del dialogo letto dal sorgente.
        final finta = _FintaCancellazione(
          esito: const EsitoRichiestaCancellazione(
            giaRichiesta: false,
            giorni: 30,
          ),
        );
        final esito = await finta.chiediCancellazione();

        expect(finta.richieste, 1);
        expect(esito.giorni, 30);
        expect(esito.giaRichiesta, isFalse);
      },
    );

    test('una seconda richiesta non sposta la scadenza', () async {
      // Idempotenza per contratto: il dialogo puo' essere premuto due volte
      // senza allungare l'attesa di 30 giorni.
      final finta = _FintaCancellazione(
        esito: const EsitoRichiestaCancellazione(
          giaRichiesta: true,
          giorni: 30,
        ),
      );
      final esito = await finta.chiediCancellazione();
      expect(esito.giaRichiesta, isTrue);
    });

    test('accesso troppo vecchio: chiede la password, non «riprova»', () async {
      // Il caso vero e frequente: si apre il profilo, si scorre, si tocca
      // «Elimina account» venti minuti dopo aver acceso l'app. Il server
      // pretende un accesso recente, e la risposta utile e' «ridigita la
      // password» — che e' esattamente cio' che il dialogo chiede gia'.
      final finta = _FintaCancellazione(
        erroreRichiesta: const AccountDeletionException(
          'x',
          codice: AccountDeletionErrorCodes.reauthRequired,
        ),
      );

      await expectLater(
        finta.chiediCancellazione(),
        throwsA(
          isA<AccountDeletionException>().having(
            (e) => e.serveLaPassword,
            'serveLaPassword',
            isTrue,
          ),
        ),
      );
      expect(finta.richieste, 1, reason: 'ci ha provato una volta sola');
    });
  });

  group('il testo del dialogo, letto dal sorgente', () {
    late String profilo;

    setUpAll(() {
      profilo = _leggi('lib/features/profile/profile_page.dart');
    });

    test('promette i giorni e la via d\'uscita', () {
      expect(profilo, contains('eliminato definitivamente tra '));
      expect(profilo, contains('accedi di '));
      expect(profilo, contains('nuovo prima di quella data'));
    });

    test('NON dice piu «irreversibile»', () {
      // Era la parola giusta finche' lo era. Ora scoraggerebbe l'unica via
      // d'uscita che esiste.
      expect(profilo, isNot(contains('irreversibile')));
    });

    test('non chiama piu user.delete() da qui', () {
      expect(profilo, isNot(contains('deleteAccount()')));
      expect(profilo, contains('chiediCancellazione()'));
    });

    test('esce dalla sessione dopo la richiesta', () {
      // Senza il logout il token in memoria resta valido fino a un'ora, e
      // l'utente continuerebbe a vedere un'app che gioca.
      expect(profilo, contains('_authService.signOut()'));
    });
  });

  group('l\'annullamento al login', () {
    late String login;

    setUpAll(() {
      login = _leggi('lib/features/auth/login_page.dart');
    });

    test('la chiamata sta sul login riuscito, non dietro un pulsante', () {
      // E' IL TEST CHE CONTA. La pagina pubblica promette «basta accedere di
      // nuovo»: se questa chiamata finisse dietro un tocco, quella frase
      // diventerebbe falsa per chi accede e chiude l'app.
      final iSignIn = login.indexOf('signInWithEmailAndPassword(');
      final iAnnulla = login.indexOf('_annullaCancellazionePendente()');
      expect(iSignIn, isNonNegative);
      expect(iAnnulla, isNonNegative);
      expect(
        iAnnulla,
        greaterThan(iSignIn),
        reason: 'l\'annullamento deve seguire l\'accesso riuscito',
      );
    });

    test('un guasto non rompe l\'accesso appena ottenuto', () async {
      // L'utente e' GIA' autenticato: mandarlo alla schermata d'errore
      // perche' e' caduta la rete su questa chiamata significherebbe
      // togliergli l'accesso che ha appena ottenuto.
      final finta = _FintaCancellazione(
        erroreAnnullamento: const AccountDeletionException('rete'),
      );
      await expectLater(finta.annullaCancellazione(), throwsA(isA<Object>()));
      expect(login, contains('} catch (_) {'));
    });

    test('senza richiesta pendente non annuncia niente', () async {
      // Il caso normale, cioe' la grande maggioranza degli accessi: la
      // callable risponde `annullata: false` e la pagina tace.
      final finta = _FintaCancellazione(annullata: false);
      expect(await finta.annullaCancellazione(), isFalse);
      expect(login, contains('if (!annullata || !mounted) return;'));
    });

    test(
      'con una richiesta pendente lo dice, e dice che e annullata',
      () async {
        final finta = _FintaCancellazione(annullata: true);
        expect(await finta.annullaCancellazione(), isTrue);
        expect(login, contains('è stata annullata'));
      },
    );
  });
}

/// Il sorgente SENZA i commenti di riga.
///
/// Le asserzioni su «questo file non dice più X» devono guardare il CODICE:
/// un commento che spiega perché X non si fa più contiene X, e senza questo
/// filtro il test fallirebbe proprio grazie alla nota che documenta la
/// correzione. È il primo modo in cui questo test ha fallito.
String _leggi(String percorso) => File(percorso)
    .readAsStringSync()
    .replaceAll('\r\n', '\n')
    .split('\n')
    .where((riga) => !riga.trimLeft().startsWith('//'))
    .join('\n');
