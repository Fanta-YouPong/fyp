// SOLO CHI HA COMPLETATO L'ISCRIZIONE ENTRA NELL'APP (fyp#121).
//
// Decisione del titolare del 24/09/2026. Il backend (gestfyp#275) applica la
// regola con un solo predicato, `entitlement.status == "active"`: rosa,
// formazione e pronostici rifiutano con ENTITLEMENT_MISSING. Prima di questa
// correzione la guardia guardava solo se `users/{uid}` esisteva, e chi aveva il
// profilo ma non l'iscrizione attiva entrava in /home per scoprire il blocco
// solo al primo salvataggio.
//
// Queste prove fissano:
//   1. la classificazione del documento: solo `status == "active"` gioca,
//      qualunque altra forma no, e gli admin (`role == 'admin'`) non vengono
//      deviati;
//   2. la guardia: profilo presente e iscrizione non attiva -> /attivazione,
//      con le precedenze che restano quelle di prima;
//   3. il percorso vero, dentro il router dell'app: /home -> /attivazione.

import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:fyp/core/account_status/account_status_notifier.dart';
import 'package:fyp/core/app_mode/app_mode_notifier.dart';
import 'package:fyp/core/diagnostics/market_load_trace.dart';
import 'package:fyp/core/router/app_router.dart';
import 'package:fyp/core/router/auth_notifier.dart';
import 'package:fyp/core/router/password_setup_store.dart';
import 'package:fyp/core/services/auth_service.dart';
import 'package:fyp/core/services/market_service.dart';

/// Documento `users/{uid}` di un giocatore, con l'entitlement indicato.
Map<String, dynamic> _utente({
  Object? entitlement,
  String role = 'user',
  bool hasSeenOnboarding = true,
}) => {
  'username': 'Gabriele',
  'teamName': 'Racchette',
  'role': role,
  'hasSeenOnboarding': hasSeenOnboarding,
  'entitlement': ?entitlement,
};

/// Un [AuthNotifier] autenticato il cui profilo e' [dati].
Future<AuthNotifier> _notifierCon(Map<String, dynamic>? dati) async {
  final n = AuthNotifier(
    uidStream: Stream.value('utente-1'),
    readProfileState: (_) async =>
        statoProfiloDaDocumento(esiste: dati != null, dati: dati),
    readAdminClaim: ({required forza}) async => false,
  );
  await pumpEventQueue();
  return n;
}

/// La guardia con lo stato del notifier, come la chiama il router.
String? _rotta(
  AuthNotifier n,
  String location, {
  String appMode = 'normal',
  bool accountBlocked = false,
}) => resolveRedirect(
  initialized: n.initialized,
  isLoggedIn: n.isLoggedIn,
  needsOnboarding: n.needsOnboarding,
  profileAbsent: n.profiloAssente,
  enrollmentInactive: n.iscrizioneNonAttiva,
  passwordSetupPending: n.passwordDaImpostare,
  accountBlocked: accountBlocked,
  appMode: appMode,
  location: location,
);

String? _redirect({
  bool needsOnboarding = false,
  bool profileAbsent = false,
  bool enrollmentInactive = false,
  bool passwordSetupPending = false,
  bool accountBlocked = false,
  String appMode = 'normal',
  required String location,
}) => resolveRedirect(
  initialized: true,
  isLoggedIn: true,
  needsOnboarding: needsOnboarding,
  profileAbsent: profileAbsent,
  enrollmentInactive: enrollmentInactive,
  passwordSetupPending: passwordSetupPending,
  accountBlocked: accountBlocked,
  appMode: appMode,
  location: location,
);

const _rotteDiGioco = [
  '/home',
  '/team',
  '/market',
  '/leaderboard',
  '/leghe',
  '/profile',
  '/calendar',
  '/splash',
  '/login',
];

class _FakeUser implements User {
  @override
  String get uid => 'utente-1';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuthService implements AuthService {
  @override
  User? get currentUser => _FakeUser();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _IdleFirebaseAuth implements FirebaseAuth {
  @override
  Stream<User?> authStateChanges() => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Il marcatore della password, in memoria: nel widget test non c'è
/// `shared_preferences`, e senza la prima risoluzione non finirebbe mai.
class _StoreVuoto implements PasswordSetupStore {
  @override
  Future<void> segna(String uid) async {}

  @override
  Future<bool> inSospesoPer(String uid) async => false;

  @override
  Future<void> pulisci() async {}
}

class _MarketServiceInutile implements MarketService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('classificazione del documento — un solo predicato', () {
    test('status "active": gioca, e l\'onboarding resta quello di prima', () {
      expect(
        statoProfiloDaDocumento(
          esiste: true,
          dati: _utente(entitlement: {'status': 'active'}),
        ),
        StatoProfilo.pronto,
      );
      expect(
        statoProfiloDaDocumento(
          esiste: true,
          dati: _utente(
            entitlement: {'status': 'active'},
            hasSeenOnboarding: false,
          ),
        ),
        StatoProfilo.daOnboarding,
      );
    });

    test('documento assente: resta «profilo assente»', () {
      expect(
        statoProfiloDaDocumento(esiste: false, dati: null),
        StatoProfilo.assente,
      );
    });

    test('qualunque altra forma NON gioca (fail-closed come il server)', () {
      final casi = <String, Object?>{
        'assente': null,
        'revoked': {'status': 'revoked'},
        'refunded': {'status': 'refunded'},
        'expired': {'status': 'expired'},
        'maiuscolo': {'status': 'ACTIVE'},
        'senza status': {'season': '2026-27'},
        'non una mappa': 'active',
        'status non stringa': {'status': true},
      };
      for (final caso in casi.entries) {
        expect(
          statoProfiloDaDocumento(
            esiste: true,
            dati: _utente(entitlement: caso.value),
          ),
          StatoProfilo.nonIscritto,
          reason: caso.key,
        );
      }
    });

    test('admin (`role == \'admin\'`) senza iscrizione: non deviato', () {
      expect(
        statoProfiloDaDocumento(esiste: true, dati: _utente(role: 'admin')),
        StatoProfilo.pronto,
      );
    });
  });

  group('lettura reale del profilo da Firestore', () {
    // La funzione che il notifier usa in produzione, contro un Firestore
    // finto: prova che esistenza, ruolo, iscrizione e onboarding vengono
    // letti dal documento vero e non solo dalla classificazione pura.
    Future<StatoProfilo> leggi(Map<String, dynamic>? documento) async {
      final db = FakeFirebaseFirestore();
      if (documento != null) {
        await db.collection('users').doc('utente-1').set(documento);
      }
      return firestoreProfileState('utente-1', firestore: db);
    }

    test('documento assente: assente', () async {
      expect(await leggi(null), StatoProfilo.assente);
    });

    test('nessun entitlement: nonIscritto', () async {
      expect(await leggi(_utente()), StatoProfilo.nonIscritto);
    });

    test('entitlement revoked: nonIscritto', () async {
      expect(
        await leggi(_utente(entitlement: {'status': 'revoked'})),
        StatoProfilo.nonIscritto,
      );
    });

    test('iscrizione attiva: pronto o daOnboarding', () async {
      expect(
        await leggi(_utente(entitlement: {'status': 'active'})),
        StatoProfilo.pronto,
      );
      expect(
        await leggi(
          _utente(entitlement: {'status': 'active'}, hasSeenOnboarding: false),
        ),
        StatoProfilo.daOnboarding,
      );
    });

    test('role "admin" senza iscrizione: non deviato', () async {
      expect(await leggi(_utente(role: 'admin')), StatoProfilo.pronto);
    });
  });

  group('resolveRedirect — profilo presente, iscrizione non attiva', () {
    test('iscrizione attiva: nessuna deviazione', () async {
      final n = await _notifierCon(_utente(entitlement: {'status': 'active'}));
      expect(n.iscrizioneNonAttiva, isFalse);
      for (final loc in ['/home', '/team', '/market', '/leaderboard']) {
        expect(_rotta(n, loc), isNull, reason: loc);
      }
      expect(_rotta(n, kActivationPath), '/home');
      n.dispose();
    });

    test('entitlement assente: /attivazione', () async {
      final n = await _notifierCon(_utente());
      expect(n.iscrizioneNonAttiva, isTrue);
      expect(n.profiloAssente, isFalse);
      for (final loc in _rotteDiGioco) {
        expect(_rotta(n, loc), kActivationPath, reason: loc);
      }
      n.dispose();
    });

    test('entitlement revoked: /attivazione', () async {
      final n = await _notifierCon(_utente(entitlement: {'status': 'revoked'}));
      for (final loc in _rotteDiGioco) {
        expect(_rotta(n, loc), kActivationPath, reason: loc);
      }
      n.dispose();
    });

    test('admin senza iscrizione: entra come prima', () async {
      final n = await _notifierCon(_utente(role: 'admin'));
      expect(n.iscrizioneNonAttiva, isFalse);
      for (final loc in ['/home', '/team', '/market', '/leaderboard']) {
        expect(_rotta(n, loc), isNull, reason: loc);
      }
      n.dispose();
    });

    test('su /attivazione si resta', () {
      expect(
        _redirect(enrollmentInactive: true, location: kActivationPath),
        isNull,
      );
    });

    test('a iscrizione riparata si esce da /attivazione', () {
      expect(_redirect(location: kActivationPath), '/home');
      expect(
        _redirect(needsOnboarding: true, location: kActivationPath),
        '/onboarding',
      );
    });

    test('viene PRIMA dell\'onboarding', () {
      expect(
        _redirect(
          enrollmentInactive: true,
          needsOnboarding: true,
          location: '/onboarding',
        ),
        kActivationPath,
      );
    });

    test('manutenzione, blocco e password da scegliere restano prima', () {
      expect(
        _redirect(
          enrollmentInactive: true,
          appMode: 'maintenance',
          location: '/home',
        ),
        '/maintenance',
      );
      expect(
        _redirect(
          enrollmentInactive: true,
          accountBlocked: true,
          location: '/home',
        ),
        '/blocked',
      );
      expect(
        _redirect(
          enrollmentInactive: true,
          passwordSetupPending: true,
          location: '/home',
        ),
        kSignupPath,
      );
    });

    test('stato del profilo IGNOTO: nessuna deviazione (fail-open)', () async {
      final n = AuthNotifier(
        uidStream: Stream.value('utente-1'),
        readProfileState: (_) async => throw StateError('rete assente'),
        readAdminClaim: ({required forza}) async => false,
        atteseRitentativoProfilo: const [],
      );
      await pumpEventQueue();
      expect(n.statoProfilo, isNull);
      expect(n.iscrizioneNonAttiva, isFalse);
      expect(_rotta(n, '/home'), isNull);
      n.dispose();
    });
  });

  group('attendiProfiloPresente — dopo la riparazione dell\'iscrizione', () {
    test(
      'non si considera arrivato finché l\'iscrizione non è attiva',
      () async {
        var letture = 0;
        final n = AuthNotifier(
          uidStream: Stream.value('utente-1'),
          readProfileState: (_) async {
            letture++;
            return letture < 3 ? StatoProfilo.nonIscritto : StatoProfilo.pronto;
          },
          readAdminClaim: ({required forza}) async => false,
        );
        await pumpEventQueue();
        expect(n.iscrizioneNonAttiva, isTrue);

        final arrivato = await n.attendiProfiloPresente(
          intervallo: const Duration(milliseconds: 1),
        );

        expect(arrivato, isTrue);
        expect(
          letture,
          3,
          reason: 'rilegge finché l\'iscrizione risulta attiva',
        );
        expect(_rotta(n, kActivationPath), '/home');
        n.dispose();
      },
    );

    test('iscrizione mai riparata: si arrende, niente ciclo', () async {
      final n = AuthNotifier(
        uidStream: Stream.value('utente-1'),
        readProfileState: (_) async => StatoProfilo.nonIscritto,
        readAdminClaim: ({required forza}) async => false,
      );
      await pumpEventQueue();
      final arrivato = await n.attendiProfiloPresente(
        tentativi: 2,
        intervallo: const Duration(milliseconds: 1),
      );
      expect(arrivato, isFalse);
      n.dispose();
    });
  });

  /// Il router VERO dell'app, con un utente autenticato che ha il profilo
  /// `role: "user"` e nessun entitlement. [admin] e' la claim del token.
  Future<(GoRouter, AuthNotifier)> montaRouter(
    WidgetTester tester, {
    required bool admin,
  }) async {
    final auth = AuthNotifier(
      uidStream: Stream.value('utente-1'),
      readProfileState: (_) async =>
          statoProfiloDaDocumento(esiste: true, dati: _utente()),
      readAdminClaim: ({required forza}) async => admin,
      passwordSetupStore: _StoreVuoto(),
    );
    final appMode = AppModeNotifier(
      autenticato: const Stream.empty(),
      sorgenteConfig: () => const Stream.empty(),
    );
    final accountStatus = AccountStatusNotifier(
      auth: _IdleFirebaseAuth(),
      firestore: FakeFirebaseFirestore(),
    );
    final router = createRouterForTest(
      auth,
      appMode,
      accountStatus,
      marketTraceFactory: () => MarketLoadTrace.disabled,
      marketServiceFactory: (_) => _MarketServiceInutile(),
      marketInfoStream: const Stream.empty(),
    );
    addTearDown(() {
      router.dispose();
      accountStatus.dispose();
      appMode.dispose();
      auth.dispose();
    });

    await tester.pumpWidget(
      AuthServiceScope(
        service: _FakeAuthService(),
        child: AppModeScope(
          notifier: appMode,
          child: MaterialApp.router(routerConfig: router),
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(auth.initialized, isTrue);
    expect(auth.iscrizioneNonAttiva, isTrue);
    expect(auth.isAdmin, admin);
    return (router, auth);
  }

  testWidgets('router dell\'app: /home porta a /attivazione', (tester) async {
    final (router, _) = await montaRouter(tester, admin: false);

    router.go('/home');
    await tester.pump();

    expect(
      router.routerDelegate.currentConfiguration.uri.path,
      kActivationPath,
    );
    // La pagina di attivazione vera costruisce il suo servizio su Firebase,
    // che in questa prova non è inizializzato: qui conta la DESTINAZIONE
    // scelta dal router, non il contenuto della pagina (provato a parte in
    // activation_page_test.dart).
    tester.takeException();
  });

  testWidgets(
    'router dell\'app: admin per claim con `role: "user"` resta in /home',
    (tester) async {
      // `applyRoleChange` (gestfyp) nomina gli admin cambiando la claim e
      // NON tocca `users/{uid}.role`: il documento dice ancora "user".
      final (router, _) = await montaRouter(tester, admin: true);

      router.go('/home');
      await tester.pump();

      expect(router.routerDelegate.currentConfiguration.uri.path, '/home');
      // Idem: la home vera legge Firebase, che qui non c'è.
      tester.takeException();
    },
  );
}
