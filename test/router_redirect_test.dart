import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/router/app_router.dart';

void main() {
  group('resolveRedirect — stato di auth non ancora noto', () {
    test('qualsiasi rotta porta allo splash', () {
      expect(
        resolveRedirect(
          initialized: false,
          isLoggedIn: false,
          needsOnboarding: false,
          profileAbsent: false,
          profileCreationInProgress: false,
          accountBlocked: false,
          appMode: 'normal',
          location: '/home',
        ),
        '/splash',
      );
      expect(
        resolveRedirect(
          initialized: false,
          isLoggedIn: true,
          needsOnboarding: false,
          profileAbsent: false,
          profileCreationInProgress: false,
          accountBlocked: false,
          appMode: 'normal',
          location: '/login',
        ),
        '/splash',
      );
    });

    test('sullo splash resta', () {
      expect(
        resolveRedirect(
          initialized: false,
          isLoggedIn: false,
          needsOnboarding: false,
          profileAbsent: false,
          profileCreationInProgress: false,
          accountBlocked: false,
          appMode: 'normal',
          location: '/splash',
        ),
        isNull,
      );
    });

    test('lo splash vince sulla manutenzione finché lo stato non è noto', () {
      // La precedenza è: prima sappiamo chi è l'utente (splash), poi valutiamo
      // la manutenzione. Un flash di /maintenance all'avvio a freddo sarebbe
      // sbagliato tanto quanto un flash di /login.
      expect(
        resolveRedirect(
          initialized: false,
          isLoggedIn: false,
          needsOnboarding: false,
          profileAbsent: false,
          profileCreationInProgress: false,
          accountBlocked: false,
          appMode: 'maintenance',
          location: '/home',
        ),
        '/splash',
      );
    });
  });

  group('resolveRedirect — manutenzione / emergency lock', () {
    test('in manutenzione qualsiasi rotta porta a /maintenance', () {
      for (final loc in ['/home', '/market', '/login', '/onboarding']) {
        expect(
          resolveRedirect(
            initialized: true,
            isLoggedIn: true,
            needsOnboarding: false,
            profileAbsent: false,
            profileCreationInProgress: false,
            accountBlocked: false,
            appMode: 'maintenance',
            location: loc,
          ),
          '/maintenance',
          reason: '$loc in manutenzione dovrebbe portare a /maintenance',
        );
      }
    });

    test('su /maintenance resta', () {
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: true,
          needsOnboarding: false,
          profileAbsent: false,
          profileCreationInProgress: false,
          accountBlocked: false,
          appMode: 'maintenance',
          location: '/maintenance',
        ),
        isNull,
      );
    });

    test('emergencyLock si comporta come la manutenzione', () {
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: false,
          needsOnboarding: false,
          profileAbsent: false,
          profileCreationInProgress: false,
          accountBlocked: false,
          appMode: 'emergencyLock',
          location: '/login',
        ),
        '/maintenance',
      );
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: true,
          needsOnboarding: false,
          profileAbsent: false,
          profileCreationInProgress: false,
          accountBlocked: false,
          appMode: 'emergencyLock',
          location: '/maintenance',
        ),
        isNull,
      );
    });

    test('la manutenzione vince anche sul gate di auth', () {
      // Utente non autenticato su una pagina di auth: senza manutenzione
      // resterebbe, ma la manutenzione chiude tutto.
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: false,
          needsOnboarding: false,
          profileAbsent: false,
          profileCreationInProgress: false,
          accountBlocked: false,
          appMode: 'maintenance',
          location: '/register',
        ),
        '/maintenance',
      );
    });

    test('fuori manutenzione si torna in home da /maintenance', () {
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: true,
          needsOnboarding: false,
          profileAbsent: false,
          profileCreationInProgress: false,
          accountBlocked: false,
          appMode: 'normal',
          location: '/maintenance',
        ),
        '/home',
      );
    });

    test('readOnly NON è manutenzione: il router non blocca', () {
      // readOnly si applica lato server + banner UI, non chiude l'app: chi è
      // in home ci resta.
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: true,
          needsOnboarding: false,
          profileAbsent: false,
          profileCreationInProgress: false,
          accountBlocked: false,
          appMode: 'readOnly',
          location: '/home',
        ),
        isNull,
      );
    });
  });

  group('resolveRedirect — account sospeso/bannato', () {
    test('un account bloccato porta a /blocked (dopo il login)', () {
      for (final loc in ['/home', '/market', '/onboarding', '/profile']) {
        expect(
          resolveRedirect(
            initialized: true,
            isLoggedIn: true,
            needsOnboarding: false,
            profileAbsent: false,
            profileCreationInProgress: false,
            accountBlocked: true,
            appMode: 'normal',
            location: loc,
          ),
          '/blocked',
          reason: '$loc con account bloccato dovrebbe portare a /blocked',
        );
      }
    });

    test('su /blocked resta', () {
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: true,
          needsOnboarding: false,
          profileAbsent: false,
          profileCreationInProgress: false,
          accountBlocked: true,
          appMode: 'normal',
          location: '/blocked',
        ),
        isNull,
      );
    });

    test('il blocco personale vince anche sull\'onboarding', () {
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: true,
          needsOnboarding: true,
          profileAbsent: false,
          profileCreationInProgress: false,
          accountBlocked: true,
          appMode: 'normal',
          location: '/onboarding',
        ),
        '/blocked',
      );
    });

    test('la manutenzione (globale) vince sul blocco personale', () {
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: true,
          needsOnboarding: false,
          profileAbsent: false,
          profileCreationInProgress: false,
          accountBlocked: true,
          appMode: 'maintenance',
          location: '/home',
        ),
        '/maintenance',
      );
    });

    test('senza login prevale il gate di login, non /blocked', () {
      // accountBlocked non può essere vero senza login, ma se lo fosse per un
      // transitorio il gate di login (che viene prima) ha la precedenza.
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: false,
          needsOnboarding: false,
          profileAbsent: false,
          profileCreationInProgress: false,
          accountBlocked: true,
          appMode: 'normal',
          location: '/home',
        ),
        '/login',
      );
    });

    test('fuori dal blocco si torna in home da /blocked', () {
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: true,
          needsOnboarding: false,
          profileAbsent: false,
          profileCreationInProgress: false,
          accountBlocked: false,
          appMode: 'normal',
          location: '/blocked',
        ),
        '/home',
      );
    });
  });

  group('resolveRedirect — utente non autenticato', () {
    test('una rotta protetta porta al login', () {
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: false,
          needsOnboarding: false,
          profileAbsent: false,
          profileCreationInProgress: false,
          accountBlocked: false,
          appMode: 'normal',
          location: '/home',
        ),
        '/login',
      );
    });

    test('le pagine di auth restano accessibili', () {
      for (final loc in ['/login', '/register', '/forgot-password']) {
        expect(
          resolveRedirect(
            initialized: true,
            isLoggedIn: false,
            needsOnboarding: false,
            profileAbsent: false,
            profileCreationInProgress: false,
            accountBlocked: false,
            appMode: 'normal',
            location: loc,
          ),
          isNull,
          reason: '$loc dovrebbe essere consentita',
        );
      }
    });

    test('/onboarding senza login porta al login', () {
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: false,
          needsOnboarding: true,
          profileAbsent: false,
          profileCreationInProgress: false,
          accountBlocked: false,
          appMode: 'normal',
          location: '/onboarding',
        ),
        '/login',
      );
    });

    test('lo splash a stato noto e non loggato porta al login', () {
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: false,
          needsOnboarding: false,
          profileAbsent: false,
          profileCreationInProgress: false,
          accountBlocked: false,
          appMode: 'normal',
          location: '/splash',
        ),
        '/login',
      );
    });
  });

  group('resolveRedirect — autenticato, onboarding da fare', () {
    test('qualsiasi rotta viene reindirizzata a /onboarding', () {
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: true,
          needsOnboarding: true,
          profileAbsent: false,
          profileCreationInProgress: false,
          accountBlocked: false,
          appMode: 'normal',
          location: '/home',
        ),
        '/onboarding',
      );
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: true,
          needsOnboarding: true,
          profileAbsent: false,
          profileCreationInProgress: false,
          accountBlocked: false,
          appMode: 'normal',
          location: '/market',
        ),
        '/onboarding',
      );
    });

    test('su /onboarding resta', () {
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: true,
          needsOnboarding: true,
          profileAbsent: false,
          profileCreationInProgress: false,
          accountBlocked: false,
          appMode: 'normal',
          location: '/onboarding',
        ),
        isNull,
      );
    });
  });

  group('resolveRedirect — autenticato, onboarding fatto', () {
    test('le pagine di auth rimandano alla home', () {
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: true,
          needsOnboarding: false,
          profileAbsent: false,
          profileCreationInProgress: false,
          accountBlocked: false,
          appMode: 'normal',
          location: '/login',
        ),
        '/home',
      );
    });

    test('/onboarding già visto e /splash rimandano alla home', () {
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: true,
          needsOnboarding: false,
          profileAbsent: false,
          profileCreationInProgress: false,
          accountBlocked: false,
          appMode: 'normal',
          location: '/onboarding',
        ),
        '/home',
      );
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: true,
          needsOnboarding: false,
          profileAbsent: false,
          profileCreationInProgress: false,
          accountBlocked: false,
          appMode: 'normal',
          location: '/splash',
        ),
        '/home',
      );
    });

    test('le rotte dell\'app sono consentite', () {
      for (final loc in [
        '/home',
        '/team',
        '/market',
        '/leaderboard',
        '/profile',
      ]) {
        expect(
          resolveRedirect(
            initialized: true,
            isLoggedIn: true,
            needsOnboarding: false,
            profileAbsent: false,
            profileCreationInProgress: false,
            accountBlocked: false,
            appMode: 'normal',
            location: loc,
          ),
          isNull,
          reason: '$loc dovrebbe essere consentita',
        );
      }
    });
  });
}
