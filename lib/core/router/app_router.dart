import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'auth_notifier.dart';
import 'scaffold_with_nav_bar.dart';

import '../services/auth_service.dart';
import '../services/market_service.dart';
import '../theme/app_colors.dart';

import '../../features/auth/login_page.dart';
import '../../features/auth/register_page.dart';
import '../../features/auth/forgot_password_page.dart';
import '../../features/onboarding/onboarding_page.dart';
import '../../features/home/home_dashboard.dart';
import '../../features/team/team_page.dart';
import '../../features/leaderboard/leaderboard_page.dart';
import '../../features/profile/profile_page.dart';
import '../../features/market/market_page.dart';
import '../../features/market/bloc/market_bloc.dart';
import '../../features/market/bloc/market_event.dart';

const _authRoutes = {'/login', '/register', '/forgot-password'};

/// Logica di guardia pura (senza Firebase/BuildContext), isolata per essere
/// testabile in unità. Restituisce la location verso cui reindirizzare, oppure
/// `null` per restare sulla location corrente.
String? resolveRedirect({
  required bool initialized,
  required bool isLoggedIn,
  required bool needsOnboarding,
  required String location,
}) {
  // Finché non conosciamo lo stato di auth mostriamo lo splash: niente flash
  // di /login per chi è già autenticato all'avvio a freddo.
  if (!initialized) {
    return location == '/splash' ? null : '/splash';
  }

  final onAuthRoute = _authRoutes.contains(location);

  // Non autenticato: solo le pagine di auth sono raggiungibili.
  if (!isLoggedIn) {
    return onAuthRoute ? null : '/login';
  }

  // Autenticato ma onboarding non ancora visto: forziamo /onboarding.
  if (needsOnboarding) {
    return location == '/onboarding' ? null : '/onboarding';
  }

  // Autenticato e onboarding ok: fuori da auth/onboarding/splash si va in home.
  if (onAuthRoute || location == '/onboarding' || location == '/splash') {
    return '/home';
  }
  return null;
}

/// Costruisce il [GoRouter] dell'app a partire dall'[AuthNotifier].
///
/// Tutta la logica di guardia (login richiesto, onboarding) è centralizzata
/// nel `redirect`, che si ri-valuta automaticamente a ogni cambiamento di
/// [AuthNotifier] (login/logout o caricamento del flag onboarding).
GoRouter createRouter(AuthNotifier auth) {
  final rootNavigatorKey = GlobalKey<NavigatorState>();

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: auth,
    redirect: (context, state) => resolveRedirect(
      initialized: auth.initialized,
      isLoggedIn: auth.isLoggedIn,
      needsOnboarding: auth.needsOnboarding,
      location: state.matchedLocation,
    ),
    routes: [
      // Rotta di sosta mentre lo stato di auth non è noto. Sopra di essa il
      // FypBootstrapGate disegna il loader, quindi questa schermata non è di
      // fatto mai visibile: resta nel colore del loader perché, se mai
      // affiorasse, non produca un lampo chiaro.
      GoRoute(
        path: '/splash',
        builder: (context, state) => const ColoredBox(
          color: AppColors.loaderBgEdge,
          child: SizedBox.expand(),
        ),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
      GoRoute(path: '/register', builder: (context, state) => const RegisterPage()),
      GoRoute(path: '/forgot-password', builder: (context, state) => const ForgotPasswordPage()),
      GoRoute(path: '/onboarding', builder: (context, state) => const OnboardingPage()),

      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            ScaffoldWithNavBar(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/home', builder: (context, state) => const HomeDashboard()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/team', builder: (context, state) => const TeamPage()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/market',
                builder: (context, state) => BlocProvider<MarketBloc>(
                  create: (_) => MarketBloc(
                    marketService: MarketService(),
                    authService: AuthServiceScope.of(context),
                  )..add(LoadMarketDraft()),
                  child: const MarketPage(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/leaderboard', builder: (context, state) => const LeaderboardPage()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/profile', builder: (context, state) => const ProfilePage()),
            ],
          ),
        ],
      ),
    ],
  );
}
