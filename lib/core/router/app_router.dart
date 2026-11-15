import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'auth_notifier.dart';
import 'scaffold_with_nav_bar.dart';

import '../account_status/account_status_notifier.dart';
import '../app_mode/app_mode_notifier.dart';
import '../diagnostics/market_load_trace.dart';
import '../services/auth_service.dart';
import '../services/invite_link.dart';
import '../services/market_service.dart';
import '../services/pending_invite_coordinator.dart';
import '../theme/app_colors.dart';
import '../widgets/dismiss_keyboard.dart';

import '../../features/activation/activation_page.dart';
import '../../features/auth/login_page.dart';
import '../../features/auth/forgot_password_page.dart';
import '../../features/onboarding/onboarding_page.dart';
import '../../features/home/home_dashboard.dart';
import '../../features/team/team_page.dart';
import '../../features/leaderboard/leaderboard_page.dart';
import '../../features/cups/cup_page.dart';
import '../../features/cups/cup_index_page.dart';
import '../../features/cups/cup_result.dart';
import '../../features/profile/profile_page.dart';
import '../../features/market/market_page.dart';
import '../../features/market/bloc/market_bloc.dart';
import '../../features/market/bloc/market_event.dart';
import '../../features/top_players/top_players_page.dart';
import '../../features/calendar/calendar_page.dart';
import '../../features/pronostici/pronostici_page.dart';
import '../../features/notifications/notification_center_page.dart';
import '../../features/maintenance/maintenance_page.dart';
import '../../features/account_blocked/blocked_account_page.dart';
import '../../features/leagues/create_league_page.dart';
import '../../features/leagues/invite_confirmation_page.dart';
import '../../features/leagues/league_detail_page.dart';
import '../../features/leagues/my_leagues_page.dart';
import '../../features/signup/signup_page.dart';

/// Rotta dell'ISCRIZIONE con codice via email.
///
/// È l'unico ingresso per chi non ha ancora una password: email → codice a
/// sei cifre → sessione → password. È anche la destinazione di CONTENIMENTO
/// finché la password non c'è: la sessione aperta dal codice non ha ancora
/// una credenziale spendibile, e lasciare quel flusso a metà significherebbe
/// un account in cui non si può più rientrare se non dal ripristino password.
///
/// Non esiste più nessuna registrazione pubblica: `createUserWithEmailAndPassword`
/// non compare nel client, e un'identità la stabilisce solo il server
/// (`verifySignupCode`) per un'email che risulta iscritta sul sito.
const String kSignupPath = '/iscriviti';

const _authRoutes = {'/login', kSignupPath, '/forgot-password'};

/// Rotta dell'attivazione di chi si è iscritto sul sito.
///
/// Di PRIMO LIVELLO, fuori dalla shell a cinque rami: chi ci arriva non ha
/// ancora un profilo, quindi non ha né rosa né formazione né classifica da
/// navigare, e una barra di navigazione porterebbe solo verso schermate che
/// senza `users/{uid}` non hanno nulla da mostrare. Ci arriva anche chi il
/// profilo ce l'ha ma non ha l'iscrizione attiva (fyp#121): senza, il server
/// gli rifiuta ogni scrittura di gioco.
const String kActivationPath = '/attivazione';

/// Rotta della scheda dei 10 pronostici delle Fantagiornate Torneo (TP-001).
///
/// Di PRIMO LIVELLO come `/calendar`, non figlia di `/team`: nelle giornate a
/// pronostici la formazione non si gioca affatto, e appenderla al ramo della
/// squadra suggerirebbe che sia una sua variante invece del suo sostituto.
const String kPronosticiPath = '/pronostici';

MarketTraceState _marketTraceAppMode(String appMode) => switch (appMode) {
  'normal' => MarketTraceState.normal,
  'readOnly' => MarketTraceState.readOnly,
  'maintenance' => MarketTraceState.maintenance,
  'emergencyLock' => MarketTraceState.emergencyLock,
  _ => MarketTraceState.unknown,
};

String? teamGiornataFromUri(Uri uri) => uri.queryParameters['giornata'];

/// Logica di guardia pura (senza Firebase/BuildContext), isolata per essere
/// testabile in unità. Restituisce la location verso cui reindirizzare, oppure
/// `null` per restare sulla location corrente.
///
/// [pendingInviteId] è il token d'invito che l'utente ha aperto prima di poter
/// usarlo (non autenticato, onboarding non finito, ritorno dal sito). Quando
/// c'è, prende il posto di `/home` come destinazione di rientro: senza,
/// iscriversi per accettare un invito finirebbe in home, con l'invito perso e
/// nessun modo di ritrovarlo. Non concede nulla — porta solo alla pagina che
/// chiederà al server se quell'invito vale ancora.
///
/// [profileAbsent] è `true` SOLO quando si sa con certezza che `users/{uid}`
/// non esiste (vedi `StatoProfilo` in [AuthNotifier]). Uno stato di profilo
/// ancora ignoto — lettura non tornata, timeout, rete assente — vale `false`:
/// è la stessa degradazione gradevole di [needsOnboarding], e qui pesa di più,
/// perché trattare "non lo so" come "non c'è" strapperebbe verso
/// `/attivazione` un utente con profilo, rosa e formazione.
///
/// [passwordSetupPending] è lo stato dell'iscrizione che ha già aperto la
/// sessione (custom token da `verifySignupCode`) e non ha ancora una password.
/// Non è "profilo assente" e non è "serve l'onboarding": è un terzo stato,
/// ortogonale al profilo, e la guardia lo tratta come CONTENIMENTO —
/// sull'iscrizione si resta, da ogni altra rotta ci si torna, perché senza
/// password quell'account non ha una credenziale con cui rientrare.
///
/// [enrollmentInactive] è `true` SOLO quando si sa con certezza che
/// `users/{uid}` esiste ma `entitlement.status` non è `active` (fyp#121). Gli
/// admin non lo sono mai (vedi `statoProfiloDaDocumento`). Fail-open come
/// [profileAbsent].
String? resolveRedirect({
  required bool initialized,
  required bool isLoggedIn,
  required bool needsOnboarding,
  required bool profileAbsent,
  bool enrollmentInactive = false,
  required bool passwordSetupPending,
  required bool accountBlocked,
  required String appMode,
  required String location,
  String? pendingInviteId,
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

  // Account sospeso/bannato: schermata dedicata. Dopo il login (serve l'uid) e
  // prima dell'onboarding/app. L'enforcement reale delle scritture resta
  // comunque server-side.
  if (accountBlocked) {
    return location == '/blocked' ? null : '/blocked';
  }

  // L'iscrizione ha aperto la sessione ma la password non c'e' ancora:
  // CONTENIMENTO sull'iscrizione.
  //
  // Sta prima sia dell'attivazione sia dell'onboarding, perche' in questa
  // finestra entrambe sarebbero sbagliate:
  //
  //   /attivazione   chiederebbe i nomi di gioco a chi non ha ancora una
  //                  credenziale per rientrare — e chi chiude l'app li' resta
  //                  con un account raggiungibile solo dal ripristino
  //                  password;
  //   /onboarding    presuppone un profilo, che qui di sicuro non c'e'.
  //
  // ── PERCHE' NON BASTA «RESTA DOVE SEI» ────────────────────────────────────
  //
  // Perche' «dove sei» non e' sempre un posto sicuro. Finche' `users/{uid}`
  // non esiste, /home, /market, /team, /leghe e il profilo leggono tutti quel
  // documento e non hanno niente da mostrare: un `null` restituito da qui li
  // lascerebbe raggiungibili solo perche' l'iscrizione e' in corso.
  //
  // Quindi: sull'iscrizione si resta, da ogni altra parte ci si torna. E' la
  // schermata che possiede l'operazione e che, al riavvio, ripropone la
  // scelta della password a chi ha chiuso l'app fra il codice e la password.
  //
  // Manutenzione, gate di login e blocco restano PRIMA: sono decisioni che
  // valgono anche a meta' di un'iscrizione.
  if (passwordSetupPending) {
    return location == kSignupPath ? null : kSignupPath;
  }

  // Autenticato SENZA profilo di gioco: attivazione.
  //
  // Sta PRIMA dell'onboarding e DOPO il blocco, e l'ordine è tutto:
  //
  //   dopo il blocco   una sospensione non si scavalca con l'attivazione. Il
  //                    server è d'accordo: `claimPaidActivation` rifiuta con
  //                    USER_BLOCKED e NON consuma il diritto, così
  //                    l'iscrizione resta attivabile a sospensione finita;
  //   prima            `/onboarding` presuppone un profilo su cui scrivere il
  //   dell'onboarding  flag. Senza documento quel `set` è una CREATE che le
  //                    rules rifiutano, e l'utente resta incastrato lì senza
  //                    via d'uscita. È il vicolo cieco che questa riga chiude.
  if (profileAbsent) {
    return location == kActivationPath ? null : kActivationPath;
  }

  // Autenticato CON profilo ma senza iscrizione attiva: attivazione (fyp#121).
  //
  // Decisione del titolare del 24/09/2026: solo chi ha completato
  // l'iscrizione entra nell'app. Stesso posto e stesse ragioni del profilo
  // assente: dopo manutenzione, blocco e password da scegliere, prima
  // dell'onboarding. Da /attivazione `claimPaidActivation` ripara
  // l'iscrizione a chi ne ha diritto, oppure si esce.
  if (enrollmentInactive) {
    return location == kActivationPath ? null : kActivationPath;
  }

  // Autenticato, profilo presente, onboarding non ancora visto.
  if (needsOnboarding) {
    return location == '/onboarding' ? null : '/onboarding';
  }

  // Fuori dagli stati speciali: se si era su una schermata di blocco/
  // manutenzione (o su auth/onboarding/attivazione/splash) si torna in home.
  if (onAuthRoute ||
      location == '/onboarding' ||
      location == kActivationPath ||
      location == '/splash' ||
      location == '/maintenance' ||
      location == '/blocked') {
    // Un invito in sospeso vince su /home: è il motivo per cui l'utente ha
    // aperto l'app. Vale solo qui, cioè all'uscita da uno stato speciale: a
    // navigazione libera nessuno viene strappato dalla pagina che sta usando.
    if (pendingInviteId != null && inviteIdBenFormato(pendingInviteId)) {
      return leagueInviteLocation(pendingInviteId);
    }
    return '/home';
  }
  return null;
}

/// Costruisce il [GoRouter] dell'app a partire dall'[AuthNotifier].
///
/// Tutta la logica di guardia (login richiesto, onboarding) è centralizzata
/// nel `redirect`, che si ri-valuta automaticamente a ogni cambiamento di
/// [AuthNotifier] (login/logout o caricamento del flag onboarding).
GoRouter createRouter(
  AuthNotifier auth,
  AppModeNotifier appMode,
  AccountStatusNotifier accountStatus, {
  PendingInviteCoordinator? inviti,
}) => _createRouter(auth, appMode, accountStatus, inviti: inviti);

@visibleForTesting
GoRouter createRouterForTest(
  AuthNotifier auth,
  AppModeNotifier appMode,
  AccountStatusNotifier accountStatus, {
  required MarketLoadTrace Function() marketTraceFactory,
  required MarketService Function(MarketLoadTrace trace) marketServiceFactory,
  required Stream<MarketInfo> marketInfoStream,
  PendingInviteCoordinator? inviti,
}) => _createRouter(
  auth,
  appMode,
  accountStatus,
  marketRouteTestDependencies: _MarketRouteTestDependencies(
    traceFactory: marketTraceFactory,
    serviceFactory: marketServiceFactory,
    marketInfoStream: marketInfoStream,
  ),
  inviti: inviti,
);

GoRouter _createRouter(
  AuthNotifier auth,
  AppModeNotifier appMode,
  AccountStatusNotifier accountStatus, {
  _MarketRouteTestDependencies? marketRouteTestDependencies,
  PendingInviteCoordinator? inviti,
}) {
  final rootNavigatorKey = GlobalKey<NavigatorState>();
  final invitiPendenti = inviti ?? PendingInviteCoordinator();

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/splash',
    // Ri-valuta il redirect al cambio di auth, di modalità app (manutenzione/
    // emergenza) e di stato dell'account (sospensione/ban), tutti in tempo
    // reale.
    refreshListenable: Listenable.merge([auth, appMode, accountStatus]),
    // Il focus appartiene all'app, non alla pagina: navigando via da una
    // schermata con un campo attivo la tastiera restava aperta sopra quella
    // nuova, che spesso non ha nemmeno campi.
    observers: [KeyboardDismissOnRouteChange()],
    redirect: (context, state) {
      // Unico punto impuro della guardia, e sta qui di proposito: la rotta
      // d'invito viene osservata PRIMA che il redirect la cancelli. Da fuori
      // (deep link, ritorno dal sito) l'utente arriva quasi sempre in uno
      // stato che lo manda altrove, e senza questa cattura il token sarebbe
      // già perso quando torna in condizione di usarlo.
      invitiPendenti.osservaRotta(state.uri);
      final destinazione = resolveRedirect(
        initialized: auth.initialized,
        isLoggedIn: auth.isLoggedIn,
        needsOnboarding: auth.needsOnboarding,
        profileAbsent: auth.profiloAssente,
        // Gli admin nominati dalla console (`applyRoleChange`) cambiano solo
        // la claim: `users/{uid}.role` resta "user". La claim vale quanto il
        // campo del documento, e nessuno dei due viene deviato.
        enrollmentInactive: auth.iscrizioneNonAttiva && !auth.isAdmin,
        passwordSetupPending: auth.passwordDaImpostare,
        accountBlocked: accountStatus.bloccato,
        // Un admin con bypass abilitato "vede" normal anche in manutenzione, così
        // può usare l'app per collaudarla. La sicurezza resta server-side.
        appMode: modoConBypassAdmin(
          appMode.mode,
          adminBypass: appMode.adminBypass,
          isAdmin: auth.isAdmin,
        ),
        location: state.matchedLocation,
        pendingInviteId: invitiPendenti.pendente,
      );
      // Il rientro sull'invito è avvenuto: l'intento si esaurisce qui,
      // altrimenti ogni successiva uscita da splash/login riporterebbe
      // l'utente sulla stessa pagina. Il token resta comunque su disco: il
      // giro dal sito per l'iscrizione non è ancora finito.
      if (destinazione != null &&
          destinazione.startsWith('$kInvitePathPrefix/')) {
        invitiPendenti.redirectEseguito();
      }
      return destinazione;
    },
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
      GoRoute(
        path: '/maintenance',
        builder: (context, state) => const MaintenancePage(),
      ),
      GoRoute(
        path: '/blocked',
        builder: (context, state) => const BlockedAccountPage(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
      GoRoute(
        path: kSignupPath,
        builder: (context, state) => const SignupPage(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordPage(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingPage(),
      ),

      // Attivazione di chi si è iscritto sul sito: schermo intero, FUORI
      // dalla shell. Non è linkabile da nessuna parte e non deve esserlo: ci
      // si arriva solo dalla guardia, quando il profilo risulta assente o
      // l'iscrizione non risulta attiva.
      GoRoute(
        path: kActivationPath,
        builder: (context, state) => const ActivationPage(),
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

      // Scheda dei 10 pronostici delle Fantagiornate Torneo (TP-001).
      // Schermo intero FUORI dalla shell, come il calendario: ci si arriva
      // dalla Home quando la giornata bersaglio e' di tipo `torneo`, e in
      // quelle giornate prende il posto della formazione.
      GoRoute(
        path: kPronosticiPath,
        builder: (context, state) => const PronosticiPage(),
      ),

      // Centro notifiche: schermo intero, raggiungibile dalla campanella nelle
      // AppBar (Home, Classifica, Profilo).
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationCenterPage(),
      ),

      // Profilo: schermo intero FUORI dalla shell.
      //
      // Stava nella barra in fondo e ha ceduto il posto alle Leghe private.
      // Il criterio è la frequenza d'uso, non l'importanza: una barra di
      // navigazione porta i posti in cui si torna ogni giorno, e il Profilo è
      // impostazioni, documenti e dati anagrafici — roba che si apre quando
      // serve. Le Leghe sono l'opposto: un posto dove si torna a vedere come
      // va, e prima erano sepolte a due tocchi dentro il Profilo stesso.
      //
      // Non è diventato irraggiungibile: l'avatar in testata lo apre da OGNI
      // schermata principale (ProfileAvatarButton), cioè da cinque punti
      // invece che da uno. Va aperto con `push`: con `go` la shell si smonta.
      GoRoute(
        path: '/profile',
        builder: (context, state) => const ProfilePage(),
      ),

      // Conferma invito. Rotta di primo livello e non figlia di /leghe: ci si
      // arriva da FUORI (link condiviso, ritorno dal sito) e chi la apre
      // spesso non è ancora membro di niente.
      GoRoute(
        path: '$kInvitePathPrefix/:inviteId',
        builder: (context, state) => InviteConfirmationPage(
          inviteId: state.pathParameters['inviteId']!,
          coordinator: invitiPendenti,
        ),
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
                builder: (context, state) => _MarketRouteLifecycle(
                  authService: AuthServiceScope.of(context),
                  authenticated: auth.isLoggedIn,
                  appMode: appMode.mode,
                  testDependencies: marketRouteTestDependencies,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/leaderboard',
                builder: (context, state) => const LeaderboardPage(),
                routes: [
                  GoRoute(
                    path: 'coppe',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => const CupIndexPage(),
                  ),
                  GoRoute(
                    path: 'coppe/:cupId',
                    parentNavigatorKey: rootNavigatorKey,
                    redirect: (context, state) =>
                        cupDefinitions.containsKey(
                          state.pathParameters['cupId'],
                        )
                        ? null
                        : '/leaderboard',
                    builder: (context, state) =>
                        CupPage(id: state.pathParameters['cupId']!),
                  ),
                ],
              ),
            ],
          ),
          // Quinto ramo: LE LEGHE PRIVATE, al posto del Profilo.
          //
          // Le sotto-pagine restano FIGLIE del ramo, non rotte di primo
          // livello: così creare una lega e aprirne il dettaglio non fanno
          // sparire la barra, e tornando alla scheda si ritrova dove si era.
          // Fuori dalla shell si perderebbe lo stato del ramo a ogni giro.
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/leghe',
                builder: (context, state) => const MyLeaguesPage(),
                routes: [
                  GoRoute(
                    path: 'nuova',
                    builder: (context, state) => const CreateLeaguePage(),
                  ),
                  GoRoute(
                    path: ':leagueId',
                    builder: (context, state) => LeagueDetailPage(
                      leagueId: state.pathParameters['leagueId']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

class _MarketRouteLifecycle extends StatefulWidget {
  const _MarketRouteLifecycle({
    required this.authService,
    required this.authenticated,
    required this.appMode,
    required this.testDependencies,
  });

  final AuthService authService;
  final bool authenticated;
  final String appMode;
  final _MarketRouteTestDependencies? testDependencies;

  @override
  State<_MarketRouteLifecycle> createState() => _MarketRouteLifecycleState();
}

class _MarketRouteLifecycleState extends State<_MarketRouteLifecycle> {
  late final MarketLoadTrace _trace;
  late final MarketService _marketService;
  late final MarketBloc _bloc;

  @override
  void initState() {
    super.initState();
    final testDependencies = widget.testDependencies;
    if (testDependencies == null) {
      _trace = MarketLoadTrace.fromEnvironment();
      _marketService = MarketService(trace: _trace);
    } else {
      _trace = testDependencies.traceFactory();
      _marketService = testDependencies.serviceFactory(_trace);
    }
    _trace.snapshot(MarketTracePhase.rendering, MarketTraceOperation.route);
    _trace.snapshot(
      MarketTracePhase.auth,
      MarketTraceOperation.session,
      state: widget.authenticated
          ? MarketTraceState.authenticated
          : MarketTraceState.notAuthenticated,
    );
    _trace.snapshot(
      MarketTracePhase.entitlement,
      MarketTraceOperation.gate,
      state: MarketTraceState.notPresentInPath,
    );
    _trace.snapshot(
      MarketTracePhase.entitlement,
      MarketTraceOperation.appMode,
      state: _marketTraceAppMode(widget.appMode),
    );
    _bloc = MarketBloc(
      marketService: _marketService,
      authService: widget.authService,
      trace: _trace,
    );
    _trace.snapshot(
      MarketTracePhase.bloc,
      MarketTraceOperation.loadMarketDraft,
    );
    _bloc.add(LoadMarketDraft());
  }

  @override
  void dispose() {
    unawaited(_bloc.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<MarketBloc>.value(
      value: _bloc,
      child: MarketPage(
        trace: _trace,
        marketInfoStream: widget.testDependencies?.marketInfoStream,
      ),
    );
  }
}

class _MarketRouteTestDependencies {
  const _MarketRouteTestDependencies({
    required this.traceFactory,
    required this.serviceFactory,
    required this.marketInfoStream,
  });

  final MarketLoadTrace Function() traceFactory;
  final MarketService Function(MarketLoadTrace trace) serviceFactory;
  final Stream<MarketInfo> marketInfoStream;
}
