import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/router/app_router.dart';
import 'package:fyp/core/router/auth_notifier.dart';

/// Registra ogni stato osservabile dal redirect a ogni notifica: è così che si
/// riconosce una doppia navigazione, cioè due destinazioni diverse in sequenza.
class _RedirectRecorder {
  _RedirectRecorder(this.notifier) {
    notifier.addListener(_record);
  }

  final AuthNotifier notifier;
  final List<String?> destinations = [];

  void _record() {
    destinations.add(
      resolveRedirect(
        initialized: notifier.initialized,
        isLoggedIn: notifier.isLoggedIn,
        needsOnboarding: notifier.needsOnboarding,
        profileAbsent: notifier.profiloAssente,
        // Questi test riguardano SOLO la sequenza di avvio: modalita' normale
        // e account non bloccato, cosi' il redirect dipende dal solo stato
        // di autenticazione.
        profileCreationInProgress: false,
        accountBlocked: false,
        appMode: 'normal',
        location: '/splash',
      ),
    );
  }

  void dispose() => notifier.removeListener(_record);
}

void main() {
  group('avvio a freddo', () {
    test(
      'utente non autenticato: una sola notifica, destinazione /login',
      () async {
        final notifier = AuthNotifier(
          uidStream: Stream.value(null),
          readProfileState: (_) async => fail('non deve leggere il profilo'),
        );
        final recorder = _RedirectRecorder(notifier);

        await pumpEventQueue();

        expect(notifier.initialized, isTrue);
        expect(notifier.isLoggedIn, isFalse);
        expect(recorder.destinations, ['/login']);

        recorder.dispose();
        notifier.dispose();
      },
    );

    test(
      'utente autenticato con onboarding fatto: destinazione /home',
      () async {
        final notifier = AuthNotifier(
          uidStream: Stream.value('utente-1'),
          readProfileState: (_) async => StatoProfilo.pronto,
        );
        final recorder = _RedirectRecorder(notifier);

        await pumpEventQueue();

        expect(notifier.initialized, isTrue);
        expect(notifier.needsOnboarding, isFalse);
        expect(recorder.destinations, ['/home']);

        recorder.dispose();
        notifier.dispose();
      },
    );

    test('utente nuovo: va a /onboarding SENZA passare da /home', () async {
      // È la regressione che il vecchio AuthNotifier produceva: notificava
      // prima di conoscere il flag, il redirect mandava in /home e la lettura
      // successiva strappava l'utente verso /onboarding.
      final notifier = AuthNotifier(
        uidStream: Stream.value('utente-nuovo'),
        readProfileState: (_) async {
          await Future<void>.delayed(const Duration(milliseconds: 30));
          return StatoProfilo.daOnboarding;
        },
      );
      final recorder = _RedirectRecorder(notifier);

      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await pumpEventQueue();

      expect(recorder.destinations, ['/onboarding']);
      expect(
        recorder.destinations.contains('/home'),
        isFalse,
        reason: 'nessun passaggio intermedio dalla home',
      );

      recorder.dispose();
      notifier.dispose();
    });

    test(
      'lettura del profilo fallita: entra comunque, senza bloccare',
      () async {
        final notifier = AuthNotifier(
          uidStream: Stream.value('utente-1'),
          readProfileState: (_) async => throw StateError('rete assente'),
        );
        final recorder = _RedirectRecorder(notifier);

        await pumpEventQueue();

        expect(notifier.initialized, isTrue);
        expect(notifier.needsOnboarding, isFalse);
        expect(recorder.destinations, ['/home']);

        recorder.dispose();
        notifier.dispose();
      },
    );

    test('lettura del profilo troppo lenta: scatta il timeout', () async {
      final notifier = AuthNotifier(
        uidStream: Stream.value('utente-1'),
        readProfileState: (_) => Completer<StatoProfilo>().future,
        profileTimeout: const Duration(milliseconds: 40),
      );

      await pumpEventQueue();
      expect(notifier.initialized, isFalse, reason: 'attende entro il timeout');

      await Future<void>.delayed(const Duration(milliseconds: 80));
      await pumpEventQueue();

      expect(notifier.initialized, isTrue);
      expect(notifier.needsOnboarding, isFalse);

      notifier.dispose();
    });
  });

  group('login a app già avviata', () {
    test('non attende Firestore per lasciare le pagine di auth', () async {
      final uids = StreamController<String?>();
      final profileGate = Completer<StatoProfilo>();
      final notifier = AuthNotifier(
        uidStream: uids.stream,
        readProfileState: (_) => profileGate.future,
      );

      uids.add(null);
      await pumpEventQueue();
      expect(notifier.isLoggedIn, isFalse);

      // Il login arriva dopo: qui la reattività conta più della precisione.
      uids.add('utente-1');
      await pumpEventQueue();

      expect(
        notifier.isLoggedIn,
        isTrue,
        reason: 'deve notificare subito, senza attendere il profilo',
      );

      profileGate.complete(StatoProfilo.pronto);
      await pumpEventQueue();
      expect(notifier.needsOnboarding, isFalse);

      await uids.close();
      notifier.dispose();
    });

    test('il logout riporta a /login', () async {
      final uids = StreamController<String?>();
      final notifier = AuthNotifier(
        uidStream: uids.stream,
        readProfileState: (_) async => StatoProfilo.pronto,
      );

      uids.add('utente-1');
      await pumpEventQueue();
      expect(notifier.isLoggedIn, isTrue);

      uids.add(null);
      await pumpEventQueue();

      expect(notifier.isLoggedIn, isFalse);
      expect(
        resolveRedirect(
          initialized: notifier.initialized,
          isLoggedIn: notifier.isLoggedIn,
          needsOnboarding: notifier.needsOnboarding,
          profileAbsent: notifier.profiloAssente,
          profileCreationInProgress: false,
          accountBlocked: false,
          appMode: 'normal',
          location: '/home',
        ),
        '/login',
      );

      await uids.close();
      notifier.dispose();
    });
  });

  group('recupero', () {
    test('retryResolution rilegge il profilo e sblocca', () async {
      var attempts = 0;
      final notifier = AuthNotifier(
        uidStream: Stream.value('utente-1'),
        readProfileState: (_) async {
          attempts++;
          if (attempts == 1) throw StateError('rete assente');
          return StatoProfilo.daOnboarding;
        },
      );

      await pumpEventQueue();
      expect(notifier.needsOnboarding, isFalse);

      await notifier.retryResolution();

      expect(attempts, 2);
      expect(notifier.needsOnboarding, isTrue);
      expect(notifier.initialized, isTrue);

      notifier.dispose();
    });

    test('markOnboardingSeen sblocca subito la destinazione', () async {
      final notifier = AuthNotifier(
        uidStream: Stream.value('utente-nuovo'),
        readProfileState: (_) async => StatoProfilo.daOnboarding,
      );

      await pumpEventQueue();
      expect(notifier.needsOnboarding, isTrue);

      notifier.markOnboardingSeen();

      expect(notifier.needsOnboarding, isFalse);
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: true,
          needsOnboarding: notifier.needsOnboarding,
          profileAbsent: notifier.profiloAssente,
          profileCreationInProgress: false,
          accountBlocked: false,
          appMode: 'normal',
          location: '/onboarding',
        ),
        '/home',
      );

      notifier.dispose();
    });
  });
}
