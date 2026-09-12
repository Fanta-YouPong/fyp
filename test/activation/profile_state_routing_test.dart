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

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/router/app_router.dart';
import 'package:fyp/core/router/auth_notifier.dart';
import 'package:fyp/core/router/password_setup_store.dart';
import 'package:fyp/core/services/invite_link.dart';

/// Il marcatore durevole, in memoria: le prove non hanno
/// `shared_preferences`, e quello che conta qui e' la POLITICA.
class _StoreFinto implements PasswordSetupStore {
  _StoreFinto({this.inSospeso = false, this.leggi});

  bool inSospeso;
  Future<bool> Function(String uid)? leggi;
  final List<String> segnati = <String>[];
  bool pulito = false;

  @override
  Future<void> segna(String uid) async => segnati.add(uid);

  @override
  Future<bool> inSospesoPer(String uid) =>
      leggi?.call(uid) ?? Future<bool>.value(inSospeso);

  @override
  Future<void> pulisci() async => pulito = true;
}

String? _redirect({
  bool initialized = true,
  bool isLoggedIn = true,
  bool needsOnboarding = false,
  bool profileAbsent = false,
  bool passwordSetupPending = false,
  bool accountBlocked = false,
  String appMode = 'normal',
  required String location,
}) => resolveRedirect(
  initialized: initialized,
  isLoggedIn: isLoggedIn,
  needsOnboarding: needsOnboarding,
  profileAbsent: profileAbsent,
  passwordSetupPending: passwordSetupPending,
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

  group('CONTENIMENTO finche\u2019 la password non c\u2019e\u2019', () {
    // L'iscrizione apre la sessione con un custom token PRIMA che esista una
    // password. Finche' non c'e', nessuna schermata che presuppone il profilo
    // deve essere raggiungibile, e nemmeno l'attivazione: chi chiude l'app
    // li' resterebbe con un account in cui non puo' rientrare.
    //
    // La destinazione di contenimento e' l'iscrizione, perche' possiede
    // l'operazione e ripropone la scelta della password al riavvio.

    String? durante(String location, {String? invito}) => resolveRedirect(
      initialized: true,
      isLoggedIn: true,
      needsOnboarding: false,
      profileAbsent: true,
      passwordSetupPending: true,
      accountBlocked: false,
      appMode: 'normal',
      location: location,
      pendingInviteId: invito,
    );

    test('sull\'iscrizione si resta', () {
      expect(durante(kSignupPath), isNull);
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
          kSignupPath,
          reason: '$loc legge users/{uid}, che in questa finestra non esiste',
        );
      }
    });

    test('/onboarding non e\u2019 raggiungibile', () {
      expect(durante('/onboarding'), kSignupPath);
    });

    test('/attivazione non e\u2019 raggiungibile: PRIMA la password', () {
      // L'attivazione chiederebbe i nomi di gioco a chi non ha ancora una
      // credenziale per rientrare.
      expect(durante(kActivationPath), kSignupPath);
    });

    test('un invito in sospeso non fa evadere dal contenimento', () {
      const token = 'abcdefghijklmnopqrstuvwxyz012345';
      for (final loc in ['/home', '/splash', kSignupPath]) {
        final esito = durante(loc, invito: token);
        expect(
          esito,
          isNot(startsWith(kInvitePathPrefix)),
          reason:
              '$loc con invito non deve raggiungere la pagina d\u2019invito',
        );
      }
      expect(durante('/home', invito: token), kSignupPath);
      expect(durante(kSignupPath, invito: token), isNull);
    });

    test('le precedenze piu\u2019 alte restano davanti al contenimento', () {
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
        passwordSetupPending: true,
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
        reason:
            'senza sessione non c\u2019e\u2019 nessuna password da contenere',
      );
      expect(
        conStato(accountBlocked: true, location: '/home'),
        '/blocked',
        reason: 'una sospensione vale anche a meta\u2019 di un\u2019iscrizione',
      );
    });

    test(
      'il flusso vero: dichiarato PRIMA del token, rilasciato DOPO la password',
      () async {
        final uids = StreamController<String?>();
        final n = AuthNotifier(
          uidStream: uids.stream,
          readProfileState: (_) async => StatoProfilo.assente,
          readAdminClaim: ({required forza}) async => false,
          passwordSetupStore: _StoreFinto(inSospeso: true),
        );

        String? rottaOra(String location) => resolveRedirect(
          initialized: n.initialized,
          isLoggedIn: n.isLoggedIn,
          needsOnboarding: n.needsOnboarding,
          profileAbsent: n.profiloAssente,
          passwordSetupPending: n.passwordDaImpostare,
          accountBlocked: false,
          appMode: 'normal',
          location: location,
        );

        // 0. non autenticato, sull'iscrizione: si resta.
        uids.add(null);
        await pumpEventQueue();
        expect(rottaOra(kSignupPath), isNull);

        // 1. il cubit dichiara, POI apre la sessione con il token.
        n.iniziaImpostazionePassword();
        uids.add('appena-iscritto');
        await pumpEventQueue();

        expect(n.isLoggedIn, isTrue);
        expect(n.statoProfilo, StatoProfilo.assente);
        expect(n.passwordDaImpostare, isTrue);
        expect(rottaOra(kSignupPath), isNull);
        expect(
          rottaOra(kSignupPath),
          isNot(kActivationPath),
          reason: 'MAI l\u2019attivazione prima della password',
        );
        expect(rottaOra('/home'), kSignupPath);

        // 2. la password esiste: il contenimento finisce, e con il profilo
        //    assente la guardia porta all'attivazione.
        n.concludiImpostazionePassword();
        expect(n.passwordDaImpostare, isFalse);
        expect(rottaOra(kSignupPath), kActivationPath);
        expect(rottaOra('/home'), kActivationPath);

        await uids.close();
        n.dispose();
      },
    );

    test(
      'token fallito: la dichiarazione ritirata non lascia tracce',
      () async {
        final n = AuthNotifier(
          uidStream: Stream.value(null),
          readProfileState: (_) async => StatoProfilo.pronto,
          readAdminClaim: ({required forza}) async => false,
        );
        await pumpEventQueue();
        n.iniziaImpostazionePassword();
        n.concludiImpostazionePassword();
        expect(n.passwordDaImpostare, isFalse);
        n.dispose();
      },
    );

    test(
      'dopo un\u2019uscita a meta\u2019 e un nuovo accesso il contenimento NON sopravvive',
      () async {
        // Se il logout non chiudesse il contenimento, il flag resterebbe
        // alzato e la sessione SUCCESSIVA — un utente sano, con password e
        // profilo — verrebbe contenuta sull'iscrizione per sempre.
        final uids = StreamController<String?>();
        final n = AuthNotifier(
          uidStream: uids.stream,
          readProfileState: (_) async => StatoProfilo.pronto,
          readAdminClaim: ({required forza}) async => false,
          passwordSetupStore: _StoreFinto(),
        );

        n.iniziaImpostazionePassword();
        uids.add('mezzo-iscritto');
        await pumpEventQueue();
        expect(n.passwordDaImpostare, isTrue);

        // «Esci e ricomincia»: la fine della sessione chiude il contenimento.
        uids.add(null);
        await pumpEventQueue();
        expect(n.passwordDaImpostare, isFalse);

        uids.add('utente-sano');
        await pumpEventQueue();
        expect(n.passwordDaImpostare, isFalse);
        for (final loc in ['/home', '/market', '/team']) {
          expect(
            resolveRedirect(
              initialized: n.initialized,
              isLoggedIn: n.isLoggedIn,
              needsOnboarding: n.needsOnboarding,
              profileAbsent: n.profiloAssente,
              passwordSetupPending: n.passwordDaImpostare,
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
            passwordSetupPending: false,
            accountBlocked: false,
            appMode: 'normal',
            location: location,
          );

      expect(dopo(kSignupPath), '/onboarding');
      expect(dopo('/home'), '/onboarding');
      expect(
        dopo(kSignupPath, needsOnboarding: false),
        '/home',
        reason: 'con onboarding gia\u2019 visto si converge in home',
      );
    });
  });

  group('RIPRESA al riavvio — token ottenuto, password mai scelta', () {
    // Chi chiude l'app fra il codice e la password riapre autenticato e senza
    // una credenziale con cui rientrare. Nessuno lo dichiara: lo si LEGGE dai
    // metodi di accesso, e la guardia riporta all'iscrizione.

    test(
      'senza il provider password si riparte dall\u2019iscrizione',
      () async {
        final n = AuthNotifier(
          uidStream: Stream.value('riaperto'),
          readProfileState: (_) async => StatoProfilo.assente,
          readAdminClaim: ({required forza}) async => false,
          passwordSetupStore: _StoreFinto(inSospeso: true),
        );
        await pumpEventQueue();

        expect(n.initialized, isTrue);
        expect(n.passwordDaImpostare, isTrue);
        expect(
          _redirect(
            profileAbsent: n.profiloAssente,
            passwordSetupPending: n.passwordDaImpostare,
            location: '/splash',
          ),
          kSignupPath,
          reason: 'non /attivazione: prima la password',
        );
        n.dispose();
      },
    );

    test('la lettura si attende PRIMA della prima notifica', () async {
      // Senza, la prima rotta partirebbe verso /attivazione e verrebbe
      // strappata all'iscrizione un istante dopo.
      final notifiche = <bool>[];
      final n = AuthNotifier(
        uidStream: Stream.value('riaperto'),
        readProfileState: (_) async => StatoProfilo.assente,
        readAdminClaim: ({required forza}) async => false,
        passwordSetupStore: _StoreFinto(
          leggi: (_) async {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            return true;
          },
        ),
      );
      n.addListener(() => notifiche.add(n.passwordDaImpostare));
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 40));
      await pumpEventQueue();

      expect(notifiche, isNotEmpty);
      expect(
        notifiche.first,
        isTrue,
        reason: 'la prima notifica sa gia\u2019 che manca la password',
      );
      n.dispose();
    });

    test('senza marcatore non si contiene nessuno', () async {
      final n = AuthNotifier(
        uidStream: Stream.value('utente-1'),
        readProfileState: (_) async => StatoProfilo.assente,
        readAdminClaim: ({required forza}) async => false,
        passwordSetupStore: _StoreFinto(),
      );
      await pumpEventQueue();
      expect(n.passwordDaImpostare, isFalse);
      expect(
        _redirect(
          profileAbsent: n.profiloAssente,
          passwordSetupPending: n.passwordDaImpostare,
          location: '/splash',
        ),
        kActivationPath,
        reason: 'ha una password: manca solo il profilo',
      );
      n.dispose();
    });

    test(
      'una lettura fallita e\u2019 fail-open: nessun contenimento',
      () async {
        final n = AuthNotifier(
          uidStream: Stream.value('utente-1'),
          readProfileState: (_) async => StatoProfilo.pronto,
          readAdminClaim: ({required forza}) async => false,
          passwordSetupStore: _StoreFinto(
            leggi: (_) async => throw StateError('plugin assente'),
          ),
        );
        await pumpEventQueue();
        expect(n.passwordDaImpostare, isFalse);
        expect(n.needsOnboarding, isFalse);
        n.dispose();
      },
    );

    test('la lettura non contraddice una dichiarazione del flusso', () async {
      // La lettura puo' precedere il token e dire «ha la password» di un
      // utente che non c'e' ancora: una dichiarazione vince sempre.
      final n = AuthNotifier(
        uidStream: Stream.value('appena-iscritto'),
        readProfileState: (_) async => StatoProfilo.assente,
        readAdminClaim: ({required forza}) async => false,
        passwordSetupStore: _StoreFinto(),
      );
      n.iniziaImpostazionePassword();
      await pumpEventQueue();
      expect(n.passwordDaImpostare, isTrue);
      n.dispose();
    });

    test(
      'dati stale: un cambio utente durante la lettura viene ignorato',
      () async {
        final uids = StreamController<String?>();
        final cancello = Completer<bool>();
        var letture = 0;
        final n = AuthNotifier(
          uidStream: uids.stream,
          readProfileState: (_) async => StatoProfilo.pronto,
          readAdminClaim: ({required forza}) async => false,
          passwordSetupStore: _StoreFinto(
            leggi: (_) async {
              letture++;
              return letture == 1 ? cancello.future : false;
            },
          ),
        );
        uids.add('primo');
        await pumpEventQueue();
        uids.add('secondo');
        await pumpEventQueue();
        // La lettura del PRIMO utente torna adesso e dice «niente password».
        cancello.complete(true);
        await pumpEventQueue();
        expect(
          n.passwordDaImpostare,
          isFalse,
          reason: 'riguardava un altro utente',
        );
        await uids.close();
        n.dispose();
      },
    );

    // ── LA REGRESSIONE ──────────────────────────────────────────────────────
    //
    // L'indietro sulla schermata dell'iscrizione chiude l'activity: al rientro
    // Android riavvia l'app da `main()`, e il contenimento dichiarato — che
    // era un campo in memoria — riparte da `false`. La seconda sorgente
    // leggeva `providerData` e rispondeva sempre «la password c'e'», perche'
    // Firebase elenca il provider anche per un account creato dall'Admin SDK
    // senza password. Morte entrambe, si finiva dentro l'app con un account
    // senza credenziali.

    test('il contenimento sopravvive alla morte del processo', () async {
      // Il processo precedente ha lasciato il marcatore; questo notifier e'
      // nuovo di zecca, come dopo un riavvio dell'app.
      final store = _StoreFinto(inSospeso: true);
      final n = AuthNotifier(
        uidStream: Stream.value('mezzo-iscritto'),
        readProfileState: (_) async => StatoProfilo.assente,
        readAdminClaim: ({required forza}) async => false,
        passwordSetupStore: store,
      );
      await pumpEventQueue();

      expect(n.passwordDaImpostare, isTrue);
      expect(
        _redirect(
          profileAbsent: n.profiloAssente,
          passwordSetupPending: n.passwordDaImpostare,
          location: '/home',
        ),
        kSignupPath,
        reason: 'da /home si torna all’iscrizione, non ci si resta',
      );
      n.dispose();
    });

    test('il marcatore si scrive quando la sessione ha un uid', () async {
      final store = _StoreFinto();
      final uids = StreamController<String?>();
      final n = AuthNotifier(
        uidStream: uids.stream,
        readProfileState: (_) async => StatoProfilo.assente,
        readAdminClaim: ({required forza}) async => false,
        passwordSetupStore: store,
      );

      n.iniziaImpostazionePassword();
      expect(
        store.segnati,
        isEmpty,
        reason: 'prima del token non c’e’ un uid da registrare',
      );

      uids.add('appena-iscritto');
      await pumpEventQueue();
      expect(store.segnati, ['appena-iscritto']);

      n.concludiImpostazionePassword();
      await pumpEventQueue();
      expect(store.pulito, isTrue, reason: 'la password c’e’: marcatore via');

      await uids.close();
      n.dispose();
    });

    test('il marcatore di un ALTRO utente non contiene nessuno', () async {
      // Un'iscrizione interrotta non deve trattenere la persona diversa che
      // si autentica dopo sullo stesso dispositivo: per questo il marcatore
      // porta l'uid e non un booleano.
      final store = _StoreFinto(leggi: (uid) async => uid == 'chi-si-iscrisse');
      final n = AuthNotifier(
        uidStream: Stream.value('qualcun-altro'),
        readProfileState: (_) async => StatoProfilo.pronto,
        readAdminClaim: ({required forza}) async => false,
        passwordSetupStore: store,
      );
      await pumpEventQueue();

      expect(n.passwordDaImpostare, isFalse);
      n.dispose();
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

  group('nessuna regressione sugli utenti con profilo', () {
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
