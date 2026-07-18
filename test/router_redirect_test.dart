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
          location: '/home',
        ),
        '/splash',
      );
      expect(
        resolveRedirect(
          initialized: false,
          isLoggedIn: true,
          needsOnboarding: false,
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
          location: '/splash',
        ),
        isNull,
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
          location: '/home',
        ),
        '/onboarding',
      );
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: true,
          needsOnboarding: true,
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
          location: '/onboarding',
        ),
        '/home',
      );
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: true,
          needsOnboarding: false,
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
            location: loc,
          ),
          isNull,
          reason: '$loc dovrebbe essere consentita',
        );
      }
    });
  });
}
