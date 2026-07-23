import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'auth_notifier.dart';
import 'scaffold_with_nav_bar.dart';

import '../app_mode/app_mode_notifier.dart';
import '../services/auth_service.dart';
import '../services/market_service.dart';
import '../widgets/dismiss_keyboard.dart';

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
import '../../features/top_players/top_players_page.dart';
import '../../features/calendar/calendar_page.dart';
import '../../features/notifications/notification_center_page.dart';
import '../../features/maintenance/maintenance_page.dart';

const _authRoutes = {'/login', '/register', '/forgot-password'};

String? teamGiornataFromUri(Uri uri) => uri.queryParameters['giornata'];

/// Logica di guardia pura (senza Firebase/BuildContext), isolata per essere
/// testabile in unità. Restituisce la location verso cui reindirizzare, oppure
/// `null` per restare sulla location corrente.
String? resolveRedirect({
  required bool initialized,
  required bool isLoggedIn,
  required bool needsOnboarding,
  required String appMode,
  required String location,
}) {
  // Finché non conosciamo lo stato di auth mostriamo lo splash: niente flash
  // di /login per chi è già autenticato all'avvio a freddo.
  if (!initialized) {
    return location == '/splash' ? null : '/splash';
  }

  // Manutenzione / emergency lock: l'app è chiusa ai giocatori. Blocca tutto
  // (anche login/onboarding) verso la schermata dedicata. L'enforcement reale
  // delle scritture resta comunque server-side.
  if (inManutenzione(appMode)) {
    return location == '/maintenance' ? null : '/maintenance';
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

  // Fuori manutenzione: se si era sulla schermata di manutenzione (o su auth/
  // onboarding/splash) si torna in home.
  if (onAuthRoute ||
      location == '/onboarding' ||
      location == '/splash' ||
      location == '/maintenance') {
    return '/home';
  }
  return null;
}

/// Costruisce il [GoRouter] dell'app a partire dall'[AuthNotifier].
///
/// Tutta la logica di guardia (login richiesto, onboarding) è centralizzata
/// nel `redirect`, che si ri-valuta automaticamente a ogni cambiamento di
/// [AuthNotifier] (login/logout o caricamento del flag onboarding).
GoRouter createRouter(AuthNotifier auth, AppModeNotifier appMode) {
  final rootNavigatorKey = GlobalKey<NavigatorState>();

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/splash',
    // Ri-valuta il redirect sia al cambio di auth sia al cambio di modalità
    // (manutenzione/emergenza) letta in tempo reale da config/appMode.
    refreshListenable: Listenable.merge([auth, appMode]),
    // Il focus appartiene all'app, non alla pagina: navigando via da una
    // schermata con un campo attivo la tastiera restava aperta sopra quella
    // nuova, che spesso non ha nemmeno campi.
    observers: [KeyboardDismissOnRouteChange()],
    redirect: (context, state) => resolveRedirect(
      initialized: auth.initialized,
      isLoggedIn: auth.isLoggedIn,
      needsOnboarding: auth.needsOnboarding,
      appMode: appMode.mode,
      location: state.matchedLocation,
    ),
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const Scaffold(
          body: Center(
            child: CircularProgressIndicator(color: Color(0xFF1D4ED8)),
          ),
        ),
      ),
      GoRoute(
        path: '/maintenance',
        builder: (context, state) => const MaintenancePage(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterPage(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordPage(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingPage(),
      ),

      // Migliori giocatori: schermo intero (root-level, fuori dalla shell),
      // raggiungibile da Home e Classifica.
      GoRoute(
        path: '/top-players',
        builder: (context, state) => const TopPlayersPage(),
      ),

      // Calendario completo: schermo intero, raggiungibile dalla card
      // "prossima giornata" in Home.
      GoRoute(
        path: '/calendar',
        builder: (context, state) => const CalendarPage(),
      ),

      // Centro notifiche: schermo intero, raggiungibile dalla campanella nelle
      // AppBar (Home, Classifica, Profilo).
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationCenterPage(),
      ),

      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            ScaffoldWithNavBar(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeDashboard(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/team',
                builder: (context, state) =>
                    TeamPage(initialGiornataId: teamGiornataFromUri(state.uri)),
              ),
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
              GoRoute(
                path: '/leaderboard',
                builder: (context, state) => const LeaderboardPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) => const ProfilePage(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
