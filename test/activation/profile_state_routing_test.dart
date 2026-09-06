// LO STATO «AUTENTICATO SENZA PROFILO», e le tre cose che non deve diventare.
//
// Prima di questo lavoro «documento assente» e «flag di onboarding non visto»
// erano lo stesso `false`, e la guardia mandava entrambi su /onboarding. Per
// il secondo è giusto; per il primo era un vicolo cieco: `markOnboardingSeen`
// fa un `set(merge: true)` che su un documento inesistente è una CREATE, e le
// rules la rifiutano perché manca `role == 'user'` e il profilo valido.
//
// Queste prove fissano i tre fatti che tengono in piedi la correzione:
//   1. profilo assente  -> /attivazione, non /onboarding;
//   2. profilo IGNOTO   -> non è profilo assente, e non porta da nessuna parte;
//   3. le precedenze (manutenzione, login, blocco) non cambiano.

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/router/app_router.dart';
import 'package:fyp/core/router/auth_notifier.dart';
import 'package:fyp/core/services/invite_link.dart';

String? _redirect({
  bool initialized = true,
  bool isLoggedIn = true,
  bool needsOnboarding = false,
  bool profileAbsent = false,
  bool profileCreationInProgress = false,
  bool accountBlocked = false,
  String appMode = 'normal',
  required String location,
}) => resolveRedirect(
  initialized: initialized,
  isLoggedIn: isLoggedIn,
  needsOnboarding: needsOnboarding,
  profileAbsent: profileAbsent,
  profileCreationInProgress: profileCreationInProgress,
  accountBlocked: accountBlocked,
  appMode: appMode,
  location: location,
);

void main() {
  group('guardia — autenticato senza profilo', () {
    test('da qualsiasi rotta si va a /attivazione', () {
      for (final loc in [
        '/home',
        '/market',
        '/team',
        '/leaderboard',
        '/leghe',
        '/profile',
        '/onboarding',
        '/splash',
        '/login',
      ]) {
        expect(
          _redirect(profileAbsent: true, location: loc),
          kActivationPath,
          reason: '$loc senza profilo dovrebbe portare a $kActivationPath',
        );
      }
    });

    test('su /attivazione resta', () {
      expect(_redirect(profileAbsent: true, location: kActivationPath), isNull);
    });

    test(
      'NON finisce su /onboarding: è il vicolo cieco che si sta chiudendo',
      () {
        // `needsOnboarding` è false quando il profilo è assente (sono due stati
        // distinti dello stesso enum), ma anche se arrivassero insieme per un
        // transitorio, l'attivazione deve vincere: /onboarding senza documento
        // su cui scrivere il flag è una CREATE che le rules rifiutano.
        expect(
          _redirect(
            profileAbsent: true,
            needsOnboarding: true,
            location: '/home',
          ),
          kActivationPath,
        );
      },
    );

    test('appena il profilo compare si esce da /attivazione', () {
      expect(
        _redirect(profileAbsent: false, location: kActivationPath),
        '/home',
      );
      expect(
        _redirect(
          profileAbsent: false,
          needsOnboarding: true,
          location: kActivationPath,
        ),
        '/onboarding',
      );
    });
  });

  group('guardia — le precedenze non cambiano', () {
    test('lo splash viene prima: stato di auth ancora ignoto', () {
      expect(
        _redirect(initialized: false, profileAbsent: true, location: '/home'),
        '/splash',
      );
    });

    test('la manutenzione vince sull\'attivazione', () {
      expect(
        _redirect(
          profileAbsent: true,
          appMode: 'maintenance',
          location: '/home',
        ),
        '/maintenance',
      );
    });

    test('senza login si va al login, non all\'attivazione', () {
      expect(
        _redirect(isLoggedIn: false, profileAbsent: true, location: '/home'),
        '/login',
      );
    });

    test('il blocco dell\'account vince sull\'attivazione', () {
      // Una sospensione non si scavalca pagando. Il server è d'accordo:
      // USER_BLOCKED non consuma il diritto, che resta riscuotibile dopo.
      expect(
        _redirect(profileAbsent: true, accountBlocked: true, location: '/home'),
        '/blocked',
      );
      expect(
        _redirect(
          profileAbsent: true,
          accountBlocked: true,
          location: kActivationPath,
        ),
        '/blocked',
      );
    });

    test('l\'onboarding resta intatto per chi HA un profilo', () {
      expect(
        _redirect(needsOnboarding: true, location: '/home'),
        '/onboarding',
      );
      expect(_redirect(needsOnboarding: true, location: '/onboarding'), isNull);
    });
  });

  group('CONTENIMENTO durante la creazione del profilo', () {
    // Finche’ `users/{uid}` non esiste, nessuna schermata che lo presuppone
    // deve essere raggiungibile. Restare “dove si e’” non basta: /home,
    // /market, /team, /leghe e il profilo leggono tutti quel documento.
    //
    // La destinazione di contenimento e’ la registrazione, perche’ possiede
    // l’operazione, mostra gia’ il caricamento ed e’ dove comparira’ l’errore.

    String? durante(String location, {String? invito}) => resolveRedirect(
      initialized: true,
      isLoggedIn: true,
      needsOnboarding: false,
      profileAbsent: false,
      profileCreationInProgress: true,
      accountBlocked: false,
      appMode: 'normal',
      location: location,
      pendingInviteId: invito,
    );

    test('sulla registrazione si resta', () {
      expect(durante(kRegistrationPath), isNull);
    });

    test('le rotte che presuppongono il profilo NON sono raggiungibili', () {
      for (final loc in [
        '/home',
        '/market',
        '/team',
        '/leaderboard',
        '/leghe',
        '/profile',
        '/top-players',
        '/calendar',
        '/notifications',
      ]) {
        expect(
          durante(loc),
          kRegistrationPath,
          reason: '$loc legge users/{uid}, che in questa finestra non esiste',
        );
      }
    });

    test('/onboarding non e’ raggiungibile', () {
      // Il suo unico pulsante farebbe un `set(merge: true)` su un documento
      // inesistente: una CREATE che le rules rifiutano.
      expect(durante('/onboarding'), kRegistrationPath);
    });

    test('/attivazione non e’ raggiungibile', () {
      // Proporrebbe di riscattare un acquisto a chi si sta registrando.
      expect(durante(kActivationPath), kRegistrationPath);
    });

    test('un invito in sospeso non fa evadere dal contenimento', () {
      // L’invito vince su /home, ma solo alla CONVERGENZA — e il contenimento
      // e’ prima. Un token d’invito non e’ un permesso di entrare senza
      // profilo: lo risolve comunque il server, dopo.
      const token = 'abcdefghijklmnopqrstuvwxyz012345';
      for (final loc in ['/home', '/splash', kRegistrationPath]) {
        final esito = durante(loc, invito: token);
        expect(
          esito,
          isNot(startsWith(kInvitePathPrefix)),
          reason: '$loc con invito non deve raggiungere la pagina d’invito',
        );
      }
      expect(durante('/home', invito: token), kRegistrationPath);
      expect(durante(kRegistrationPath, invito: token), isNull);
    });

    test('le precedenze piu’ alte restano davanti al contenimento', () {
      String? conStato({
        bool initialized = true,
        bool isLoggedIn = true,
        bool accountBlocked = false,
        String appMode = 'normal',
        required String location,
      }) => resolveRedirect(
        initialized: initialized,
        isLoggedIn: isLoggedIn,
        needsOnboarding: false,
        profileAbsent: false,
        profileCreationInProgress: true,
        accountBlocked: accountBlocked,
        appMode: appMode,
        location: location,
      );

      expect(
        conStato(initialized: false, location: '/home'),
        '/splash',
        reason: 'stato di auth ancora ignoto',
      );
      expect(
        conStato(appMode: 'maintenance', location: '/home'),
        '/maintenance',
      );
      expect(
        conStato(isLoggedIn: false, location: '/home'),
        '/login',
        reason: 'senza sessione non c’e’ nessuna creazione da contenere',
      );
      expect(
        conStato(accountBlocked: true, location: '/home'),
        '/blocked',
        reason: 'una sospensione vale anche a meta’ di una registrazione',
      );
    });

    test(
      'percorso di fallimento: nessun lampo di /attivazione ne’ di rotte con profilo',
      () async {
        // La sequenza reale del fallimento: AuthService esce da Firebase Auth,
        // poi la pagina chiama `annullaCreazioneProfilo`. Si guardano TUTTI e
        // tre gli istanti, perche’ e’ fra l’uno e l’altro che un lampo
        // potrebbe comparire.
        final uids = StreamController<String?>();
        final n = AuthNotifier(
          uidStream: uids.stream,
          readProfileState: (_) async => StatoProfilo.assente,
          readAdminClaim: ({required forza}) async => false,
        );
        uids.add('appena-creato');
        n.iniziaCreazioneProfilo();
        await pumpEventQueue();

        String? rottaOra(String location) => resolveRedirect(
          initialized: n.initialized,
          isLoggedIn: n.isLoggedIn,
          needsOnboarding: n.needsOnboarding,
          profileAbsent: n.profiloAssente,
          profileCreationInProgress: n.creazioneProfiloInCorso,
          accountBlocked: false,
          appMode: 'normal',
          location: location,
        );

        // 1. durante: contenimento.
        expect(rottaOra(kRegistrationPath), isNull);
        expect(rottaOra('/home'), kRegistrationPath);

        // 2. il fallimento arriva: la pagina annulla PRIMA che l’evento di
        //    logout raggiunga il notifier. E’ la finestra piu’ pericolosa.
        n.annullaCreazioneProfilo();
        expect(
          rottaOra(kRegistrationPath),
          isNull,
          reason: 'si resta sulla registrazione, dove compare l’errore',
        );
        expect(
          rottaOra(kRegistrationPath),
          isNot(kActivationPath),
          reason: 'MAI l’attivazione: non ha comprato niente',
        );
        expect(
          rottaOra('/home'),
          kRegistrationPath,
          reason:
              'il contenimento REGGE finche’ il logout non arriva: rilasciarlo '
              'qui esporrebbe /home, che legge users/{uid}',
        );
        expect(
          n.statoProfilo,
          isNull,
          reason: 'lo stato letto durante il tentativo fallito e’ azzerato',
        );

        // 3. il logout raggiunge il notifier.
        uids.add(null);
        await pumpEventQueue();
        expect(n.isLoggedIn, isFalse);
        expect(
          rottaOra(kRegistrationPath),
          isNull,
          reason: '/register e’ una rotta di auth: ci si resta',
        );
        expect(rottaOra('/home'), '/login');

        await uids.close();
        n.dispose();
      },
    );

    test(
      'dopo un fallimento e un nuovo accesso il contenimento NON sopravvive',
      () async {
        // Se il logout non chiudesse il contenimento, il flag resterebbe alzato
        // e la sessione SUCCESSIVA — un utente sano, con profilo e rosa —
        // verrebbe contenuta sulla registrazione per sempre.
        final uids = StreamController<String?>();
        final n = AuthNotifier(
          uidStream: uids.stream,
          readProfileState: (_) async => StatoProfilo.pronto,
          readAdminClaim: ({required forza}) async => false,
        );

        // Registrazione fallita a meta’.
        uids.add('mezzo-registrato');
        n.iniziaCreazioneProfilo();
        await pumpEventQueue();
        n.annullaCreazioneProfilo();
        expect(n.creazioneProfiloInCorso, isTrue);

        // Il logout di ripiego arriva: il contenimento si chiude QUI.
        uids.add(null);
        await pumpEventQueue();
        expect(
          n.creazioneProfiloInCorso,
          isFalse,
          reason: 'la fine della sessione chiude il contenimento',
        );

        // Nuovo accesso, utente sano con profilo completo.
        uids.add('utente-sano');
        await pumpEventQueue();

        expect(n.creazioneProfiloInCorso, isFalse);
        for (final loc in ['/home', '/market', '/team']) {
          expect(
            resolveRedirect(
              initialized: n.initialized,
              isLoggedIn: n.isLoggedIn,
              needsOnboarding: n.needsOnboarding,
              profileAbsent: n.profiloAssente,
              profileCreationInProgress: n.creazioneProfiloInCorso,
              accountBlocked: false,
              appMode: 'normal',
              location: loc,
            ),
            isNull,
            reason: '$loc deve restare raggiungibile: nessun contenimento',
          );
        }

        await uids.close();
        n.dispose();
      },
    );

    test('finito il contenimento riprende la convergenza normale', () {
      String? dopo(String location, {bool needsOnboarding = true}) =>
          resolveRedirect(
            initialized: true,
            isLoggedIn: true,
            needsOnboarding: needsOnboarding,
            profileAbsent: false,
            profileCreationInProgress: false,
            accountBlocked: false,
            appMode: 'normal',
            location: location,
          );

      expect(dopo(kRegistrationPath), '/onboarding');
      expect(dopo('/home'), '/onboarding');
      expect(
        dopo(kRegistrationPath, needsOnboarding: false),
        '/home',
        reason: 'con onboarding gia’ visto si converge in home',
      );
    });
  });

  group('StatoProfilo — assente, da onboarding, pronto, ignoto', () {
    Future<AuthNotifier> notifier(ProfileStateReader reader) async {
      final n = AuthNotifier(
        uidStream: Stream.value('utente-1'),
        readProfileState: reader,
        readAdminClaim: ({required forza}) async => false,
      );
      await pumpEventQueue();
      return n;
    }

    test(
      'documento assente: profiloAssente true, needsOnboarding false',
      () async {
        final n = await notifier((_) async => StatoProfilo.assente);
        expect(n.profiloAssente, isTrue);
        expect(n.needsOnboarding, isFalse);
        expect(n.statoProfilo, StatoProfilo.assente);
        n.dispose();
      },
    );

    test(
      'documento presente senza flag: needsOnboarding, NON assente',
      () async {
        final n = await notifier((_) async => StatoProfilo.daOnboarding);
        expect(n.needsOnboarding, isTrue);
        expect(n.profiloAssente, isFalse);
        n.dispose();
      },
    );

    test('profilo pronto: nessuno dei due', () async {
      final n = await notifier((_) async => StatoProfilo.pronto);
      expect(n.needsOnboarding, isFalse);
      expect(n.profiloAssente, isFalse);
      n.dispose();
    });
  });

  group('IGNOTO non è ASSENTE — la regola che protegge gli utenti sani', () {
    test('errore di rete: nessuna destinazione forzata', () async {
      final n = AuthNotifier(
        uidStream: Stream.value('utente-con-profilo'),
        readProfileState: (_) async => throw StateError('rete assente'),
        readAdminClaim: ({required forza}) async => false,
      );
      await pumpEventQueue();

      expect(n.statoProfilo, isNull, reason: 'stato ignoto');
      expect(
        n.profiloAssente,
        isFalse,
        reason: 'un guasto di rete non è la prova che il profilo non esista',
      );
      expect(n.needsOnboarding, isFalse);
      expect(
        _redirect(
          profileAbsent: n.profiloAssente,
          needsOnboarding: n.needsOnboarding,
          location: '/home',
        ),
        isNull,
        reason: 'chi era in home ci resta',
      );
      n.dispose();
    });

    test('timeout di Firestore: NON porta a /attivazione', () async {
      final n = AuthNotifier(
        uidStream: Stream.value('utente-con-profilo'),
        readProfileState: (_) => Completer<StatoProfilo>().future,
        readAdminClaim: ({required forza}) async => false,
        profileTimeout: const Duration(milliseconds: 30),
      );
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 70));
      await pumpEventQueue();

      expect(n.initialized, isTrue, reason: 'il gate si sblocca comunque');
      expect(n.profiloAssente, isFalse);
      expect(
        _redirect(profileAbsent: n.profiloAssente, location: '/team'),
        isNull,
      );
      n.dispose();
    });

    test('lettura lenta ma riuscita: prima ignoto, poi assente', () async {
      final n = AuthNotifier(
        uidStream: Stream.value('utente-1'),
        readProfileState: (_) async {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return StatoProfilo.assente;
        },
        readAdminClaim: ({required forza}) async => false,
      );
      // Durante l'attesa non si deve concludere niente.
      expect(n.profiloAssente, isFalse);

      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await pumpEventQueue();

      expect(n.profiloAssente, isTrue);
      n.dispose();
    });
  });

  group('attendiProfiloPresente — la rilettura dopo l\'attivazione', () {
    test('rilegge finché il profilo compare, poi si ferma', () async {
      var letture = 0;
      final n = AuthNotifier(
        uidStream: Stream.value('utente-1'),
        readProfileState: (_) async {
          letture++;
          // Le prime due letture non vedono ancora la scrittura del server.
          return letture < 3 ? StatoProfilo.assente : StatoProfilo.daOnboarding;
        },
        readAdminClaim: ({required forza}) async => false,
      );
      await pumpEventQueue();
      expect(n.profiloAssente, isTrue);

      final presente = await n.attendiProfiloPresente(
        intervallo: const Duration(milliseconds: 1),
      );

      expect(presente, isTrue);
      expect(n.profiloAssente, isFalse);
      expect(n.needsOnboarding, isTrue);
      expect(letture, 3, reason: 'si ferma appena il profilo c\'è');
      n.dispose();
    });

    test(
      'si arrende dopo i tentativi previsti invece di girare a vuoto',
      () async {
        var letture = 0;
        final n = AuthNotifier(
          uidStream: Stream.value('utente-1'),
          readProfileState: (_) async {
            letture++;
            return StatoProfilo.assente;
          },
          readAdminClaim: ({required forza}) async => false,
        );
        await pumpEventQueue();
        letture = 0;

        final presente = await n.attendiProfiloPresente(
          tentativi: 3,
          intervallo: const Duration(milliseconds: 1),
        );

        expect(presente, isFalse);
        expect(letture, 3, reason: 'limitato: nessun ciclo infinito');
        n.dispose();
      },
    );

    test('dopo la rilettura la guardia porta fuori da /attivazione', () async {
      final n = AuthNotifier(
        uidStream: Stream.value('utente-1'),
        readProfileState: (_) async => StatoProfilo.daOnboarding,
        readAdminClaim: ({required forza}) async => false,
      );
      await pumpEventQueue();
      await n.attendiProfiloPresente(
        intervallo: const Duration(milliseconds: 1),
      );

      expect(
        _redirect(
          profileAbsent: n.profiloAssente,
          needsOnboarding: n.needsOnboarding,
          location: kActivationPath,
        ),
        '/onboarding',
      );
      n.dispose();
    });
  });

  group('nessuna regressione sulla registrazione normale', () {
    test(
      'chi si registra non passa MAI da /attivazione: il profilo esiste già',
      () async {
        // `registerWithEmailAndPassword` crea `users/{uid}` PRIMA che
        // authStateChanges porti l'uid alla guardia — ma anche se la prima
        // lettura arrivasse un istante troppo presto, il caso da non produrre
        // è che l'utente veda l'attivazione. Si simula proprio quella corsa:
        // prima lettura ancora senza documento, poi il documento c'è.
        var letture = 0;
        final n = AuthNotifier(
          uidStream: Stream.value('appena-registrato'),
          readProfileState: (_) async {
            letture++;
            return letture == 1
                ? StatoProfilo.assente
                : StatoProfilo.daOnboarding;
          },
          readAdminClaim: ({required forza}) async => false,
        );
        await pumpEventQueue();

        // Se la corsa si verifica, l'utente vedrebbe /attivazione: è lo stato
        // che `attendiProfiloPresente` ripara alla prima rilettura utile.
        expect(n.profiloAssente, isTrue, reason: 'la corsa è riprodotta');

        await n.attendiProfiloPresente(
          intervallo: const Duration(milliseconds: 1),
        );

        expect(n.profiloAssente, isFalse);
        expect(
          _redirect(
            profileAbsent: n.profiloAssente,
            needsOnboarding: n.needsOnboarding,
            location: kActivationPath,
          ),
          '/onboarding',
          reason: 'la registrazione normale finisce nell\'onboarding',
        );
        n.dispose();
      },
    );

    test('LA CORSA VERA: account creato, foto in caricamento, users/{uid} non '
        'ancora scritto — ne /attivazione NE /onboarding', () async {
      // `registerWithEmailAndPassword` crea l'account, POI carica la foto
      // (tetto: 30 secondi), POI scrive `users/{uid}`. Fra il primo e il
      // terzo passo l'utente e' autenticato e il profilo non esiste.
      //
      // Le destinazioni sbagliate sono DUE, e la seconda e' quella che il
      // primo tentativo di correzione aveva mancato:
      //
      //   /attivazione  proporrebbe di riscattare un acquisto mai fatto;
      //   /onboarding   offrirebbe un pulsante che chiama
      //                 `markOnboardingSeen()`, cioe' un `set(merge: true)`
      //                 su un documento inesistente: una CREATE che le
      //                 rules rifiutano con `permission-denied`.
      //
      // La risposta giusta e' restare dove si e': la schermata di
      // registrazione, con il suo indicatore di caricamento.
      var documentoScritto = false;
      final n = AuthNotifier(
        uidStream: Stream.value('appena-registrato'),
        readProfileState: (_) async =>
            documentoScritto ? StatoProfilo.daOnboarding : StatoProfilo.assente,
        readAdminClaim: ({required forza}) async => false,
      );

      n.iniziaCreazioneProfilo();
      await pumpEventQueue();

      // Il documento non c'e' ancora, e il notifier lo dice onestamente:
      // lo stato del profilo resta "assente", la creazione e' un fatto A
      // PARTE. Nessuno dei due viene falsificato per far tornare la rotta.
      expect(n.statoProfilo, StatoProfilo.assente);
      expect(n.creazioneProfiloInCorso, isTrue);

      final durante = _redirect(
        profileAbsent: n.profiloAssente,
        needsOnboarding: n.needsOnboarding,
        profileCreationInProgress: n.creazioneProfiloInCorso,
        location: '/register',
      );
      expect(
        durante,
        isNot(kActivationPath),
        reason: "MAI l'attivazione: si sta registrando, non riscattando",
      );
      expect(
        durante,
        isNot('/onboarding'),
        reason:
            "MAI l'onboarding: il suo pulsante scriverebbe su un documento "
            "che non esiste ancora, e le rules lo rifiutano",
      );
      expect(durante, isNull, reason: 'si resta nel flusso di registrazione');

      // CONTENIMENTO: sulla registrazione si resta, da ogni altra parte ci si
      // torna. Restare "dove si e'" non basta: /home, /market, /team e il
      // profilo leggono tutti `users/{uid}`, che in questa finestra non c'e'.
      for (final loc in [
        '/home',
        '/market',
        '/team',
        '/leaderboard',
        '/leghe',
        '/profile',
        '/splash',
        '/login',
      ]) {
        expect(
          _redirect(
            profileAbsent: n.profiloAssente,
            needsOnboarding: n.needsOnboarding,
            profileCreationInProgress: true,
            location: loc,
          ),
          kRegistrationPath,
          reason: '$loc non deve restare raggiungibile senza profilo',
        );
      }

      // Il caricamento finisce e il documento viene scritto.
      documentoScritto = true;
      await n.concludiCreazioneProfilo();

      expect(n.creazioneProfiloInCorso, isFalse);
      expect(n.profiloAssente, isFalse);
      expect(n.needsOnboarding, isTrue);
      expect(
        _redirect(
          profileAbsent: n.profiloAssente,
          needsOnboarding: n.needsOnboarding,
          profileCreationInProgress: n.creazioneProfiloInCorso,
          location: '/register',
        ),
        '/onboarding',
        reason: "ORA l'onboarding e corretto: il documento esiste",
      );
      n.dispose();
    });

    test(
      "l'onboarding non puo' battere sul tempo la creazione del profilo",
      () async {
        // Il punto 9 della consegna: il pulsante dell’onboarding non deve
        // poter essere premuto prima che `users/{uid}` esista. Non serve
        // difendersi dentro la pagina — basta che la pagina non sia
        // RAGGIUNGIBILE finche’ la creazione e’ in corso.
        var documentoScritto = false;
        final n = AuthNotifier(
          uidStream: Stream.value('appena-registrato'),
          readProfileState: (_) async => documentoScritto
              ? StatoProfilo.daOnboarding
              : StatoProfilo.assente,
          readAdminClaim: ({required forza}) async => false,
        );
        n.iniziaCreazioneProfilo();
        await pumpEventQueue();

        // Tentativo esplicito di atterrare sull’onboarding mentre il profilo
        // si sta creando: la guardia non ce lo lascia arrivare.
        expect(
          _redirect(
            profileAbsent: n.profiloAssente,
            needsOnboarding: n.needsOnboarding,
            profileCreationInProgress: n.creazioneProfiloInCorso,
            location: '/onboarding',
          ),
          kRegistrationPath,
          reason:
              "non entra nell'onboarding: viene riportato alla registrazione, "
              "che possiede l'operazione e ne mostra il caricamento",
        );
        expect(
          n.needsOnboarding,
          isFalse,
          reason:
              "finche il documento non esiste, \"serve l'onboarding\" e falso: "
              "e cio che impedisce alla rotta di diventare raggiungibile",
        );

        documentoScritto = true;
        await n.concludiCreazioneProfilo();
        expect(n.needsOnboarding, isTrue);
        n.dispose();
      },
    );

    test(
      "scrittura confermata ma rilettura indietro: NON si finisce in /attivazione",
      () async {
        // `concludiCreazioneProfilo` viene chiamato solo DOPO che la scrittura
        // e’ stata confermata: il client e’ chi ha scritto. Se la rilettura
        // non vede ancora il documento, e’ la lettura a essere indietro — e
        // lasciar vincere quell’assente manderebbe su /attivazione chi si e’
        // appena registrato.
        final n = AuthNotifier(
          uidStream: Stream.value('appena-registrato'),
          readProfileState: (_) async => StatoProfilo.assente,
          readAdminClaim: ({required forza}) async => false,
        );
        n.iniziaCreazioneProfilo();
        await pumpEventQueue();

        await n.concludiCreazioneProfilo();

        expect(n.profiloAssente, isFalse);
        expect(n.needsOnboarding, isTrue);
        expect(
          _redirect(
            profileAbsent: n.profiloAssente,
            needsOnboarding: n.needsOnboarding,
            profileCreationInProgress: n.creazioneProfiloInCorso,
            location: '/register',
          ),
          '/onboarding',
        );
        n.dispose();
      },
    );

    test("registrazione fallita dopo la creazione dell'account: nessun falso "
        "stato di attivazione a pagamento", () async {
      // Punto 10 della consegna. Se il caricamento della foto o la scrittura
      // di `users/{uid}` falliscono, resta un utente autenticato senza
      // profilo: per la guardia, esattamente lo stato di chi ha pagato sul
      // sito. Senza questa uscita si vedrebbe proporre l’attivazione di un
      // acquisto mai fatto.
      //
      // Due difese, e servono entrambe:
      //   AuthService  esce da Firebase Auth (rollback della sessione, non
      //                dell’account);
      //   qui          lo stato del profilo torna SCONOSCIUTO, così un
      //                "assente" stantio non produce un lampo di
      //                /attivazione prima che il logout raggiunga la guardia.
      final n = AuthNotifier(
        uidStream: Stream.value('utente-1'),
        readProfileState: (_) async => StatoProfilo.assente,
        readAdminClaim: ({required forza}) async => false,
      );
      n.iniziaCreazioneProfilo();
      await pumpEventQueue();
      expect(n.statoProfilo, StatoProfilo.assente);

      n.annullaCreazioneProfilo();

      expect(
        n.creazioneProfiloInCorso,
        isTrue,
        reason:
            'la sessione e’ ancora aperta: il contenimento lo toglie il '
            'logout di ripiego di AuthService, non questa chiamata',
      );
      expect(
        n.statoProfilo,
        isNull,
        reason: 'lo stato letto durante un tentativo fallito non vale piu’',
      );
      expect(
        n.profiloAssente,
        isFalse,
        reason: 'sconosciuto, non assente: nessuna conclusione affrettata',
      );
      expect(
        _redirect(
          profileAbsent: n.profiloAssente,
          needsOnboarding: n.needsOnboarding,
          profileCreationInProgress: n.creazioneProfiloInCorso,
          location: '/register',
        ),
        isNot(kActivationPath),
        reason:
            "chi ha appena fallito la registrazione non deve sentirsi "
            "proporre il riscatto di un acquisto",
      );
      n.dispose();
    });

    test(
      "AuthService annulla la sessione se la registrazione fallisce a meta’",
      () {
        // La meta’ della difesa che vive nel servizio: senza il signOut, la
        // guardia troverebbe un utente autenticato e senza profilo al
        // PROSSIMO avvio, non solo in questa sessione.
        final sorgente = File(
          'lib/core/services/auth_service.dart',
        ).readAsStringSync();
        final inizio = sorgente.indexOf(
          'Future<UserCredential> registerWithEmailAndPassword',
        );
        final corpo = sorgente.substring(
          inizio,
          sorgente.indexOf('Future<UserCredential> signInWithEmailAndPassword'),
        );
        expect(
          corpo.contains('if (userCredential != null)'),
          isTrue,
          reason: 'si esce SOLO se e’ stata questa chiamata a creare l’account',
        );
        expect(corpo.contains('await _auth.signOut();'), isTrue);
        expect(
          corpo.contains('await user.delete()'),
          isFalse,
          reason:
              "l’account NON si cancella: sarebbe un’operazione a se’, e "
              "fallirebbe proprio quando la rete non va",
        );
      },
    );

    test(
      'utente legacy con profilo completo non vede l\'attivazione',
      () async {
        final n = AuthNotifier(
          uidStream: Stream.value('utente-storico'),
          readProfileState: (_) async => StatoProfilo.pronto,
          readAdminClaim: ({required forza}) async => false,
        );
        await pumpEventQueue();

        expect(n.profiloAssente, isFalse);
        for (final loc in ['/home', '/team', '/market', '/leaderboard']) {
          expect(
            _redirect(profileAbsent: n.profiloAssente, location: loc),
            isNull,
            reason: loc,
          );
        }
        n.dispose();
      },
    );
  });
}
