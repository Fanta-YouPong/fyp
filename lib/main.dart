import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show DeviceOrientation, SystemChrome;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:go_router/go_router.dart';
import 'firebase_options.dart';
import 'firebase_options_beta.dart' as beta;
import 'core/account_status/account_status_notifier.dart';
import 'core/app_check/app_check_config.dart';
import 'core/app_mode/app_mode_notifier.dart';
import 'core/constants/backend.dart';
import 'core/constants/environment.dart';
import 'core/router/auth_notifier.dart';
import 'core/router/app_router.dart';
import 'core/services/auth_service.dart';
import 'core/services/connectivity_notifier.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/connection_gate.dart';
import 'core/widgets/dismiss_keyboard.dart';
import 'features/notifications/services/notification_navigation_service.dart';
import 'features/notifications/services/notifications_coordinator.dart';
import 'features/notifications/services/push_background_handler.dart';

/// Con `--dart-define=USE_FIREBASE_EMULATORS=true` l'app punta agli emulatori
/// locali invece che alla produzione (gli emulatori si avviano dal repo
/// GestFYP, che possiede il backend). Host sovrascrivibile per i device
/// Android fisici/emulati: `--dart-define=FIREBASE_EMULATOR_HOST=10.0.2.2`.
const bool _useEmulators = bool.fromEnvironment('USE_FIREBASE_EMULATORS');
const String _emulatorHost = String.fromEnvironment(
  'FIREBASE_EMULATOR_HOST',
  defaultValue: 'localhost',
);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Solo verticale. Il blocco vero è nativo (android:screenOrientation e
  // UISupportedInterfaceOrientations), perché questo agisce solo dopo l'avvio
  // del motore Flutter e da solo lascerebbe ruotare splash e primo frame.
  // Sta PRIMA della guardia d'ambiente e di Firebase: anche la schermata di
  // errore di una build incoerente deve restare in verticale.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  // BLK-02: il flavor Gradle e FYP_ENV erano indipendenti, quindi
  // `--flavor beta` senza define inizializzava PRODUZIONE da un'app marchiata
  // "FYP Beta". La verifica usa il packageName reale del binario (che deriva
  // da applicationIdSuffix, quindi non è falsificabile dal comando di build) e
  // gira PRIMA di Firebase.initializeApp: una combinazione incoerente muore
  // qui, senza aver aperto alcuna connessione.
  final packageInfo = await PackageInfo.fromPlatform();
  final env = resolveFypEnvironment(
    packageName: packageInfo.packageName,
    declaredEnv: kFypEnv,
    isAndroid: !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
    useEmulators: _useEmulators,
  );

  await Firebase.initializeApp(
    options: env == kEnvBeta
        ? beta.DefaultFirebaseOptions.currentPlatform
        : DefaultFirebaseOptions.currentPlatform,
  );

  // Difesa in profondità: se le FirebaseOptions venissero mai riconfigurate
  // (FlutterFire CLI rigenera questi file) l'app deve accorgersene invece di
  // parlare col progetto sbagliato in silenzio.
  final activeProjectId = Firebase.app().options.projectId;
  if (activeProjectId != expectedProjectId(env)) {
    throw EnvironmentMismatchError(
      'Firebase inizializzato su "$activeProjectId" ma l\'ambiente "$env" '
      'ammette solo "${expectedProjectId(env)}".',
    );
  }
  debugPrint('FYP: ambiente=$env projectId=$activeProjectId');

  if (_useEmulators) {
    // Host visibile nel log: su device fisico DEVE essere 0.0.0.0 (via
    // adb reverse), non "localhost" che i plugin rimappano in 10.0.2.2.
    debugPrint('FYP: emulatori Firebase attivi, host=$_emulatorHost');
    await FirebaseAuth.instance.useAuthEmulator(_emulatorHost, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(_emulatorHost, 8080);
    FirebaseFunctions.instanceFor(
      region: kFunctionsRegion,
    ).useFunctionsEmulator(_emulatorHost, 5001);
    await FirebaseStorage.instance.useStorageEmulator(_emulatorHost, 9199);
  }

  // App Check: livello AGGIUNTIVO (non sostituisce auth/rules/functions), solo
  // monitoring in questa fase; enforcement rinviato e coordinato col backend
  // condiviso. NON sotto emulatori (là non ha senso e ostacolerebbe le call).
  if (!_useEmulators) {
    await activateAppCheck();
  }

  // Crashlytics (audit A1/D1): raccolta spenta nel manifest; si attiva SOLO
  // nel flavor beta e mai su web (plugin non supportato). In prod resta
  // tutto spento: nessun dato inviato.
  if (!kIsWeb && env == kEnvBeta) {
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(true);
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
  }

  // FCM: il background handler va registrato PRIMA di runApp e deve essere una
  // funzione top-level (gira in un isolate separato). Non richiede permessi:
  // quelli si chiedono solo quando l'utente attiva il toggle. Solo su mobile.
  if (!kIsWeb) {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  }

  runApp(const FantaYouPongApp());
}

class FantaYouPongApp extends StatefulWidget {
  const FantaYouPongApp({super.key});

  @override
  State<FantaYouPongApp> createState() => _FantaYouPongAppState();
}

class _FantaYouPongAppState extends State<FantaYouPongApp>
    with WidgetsBindingObserver {
  late final AuthNotifier _authNotifier;
  late final AppModeNotifier _appMode;
  late final AccountStatusNotifier _accountStatus;
  late final AuthService _authService;
  late final GoRouter _router;
  late final ConnectivityNotifier _connectivity;
  late final NotificationsCoordinator _notifications;
  late final NotificationNavigationService _notificationNavigation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _authNotifier = AuthNotifier();
    _appMode = AppModeNotifier();
    _accountStatus = AccountStatusNotifier();
    _authService = AuthService();
    _router = createRouter(_authNotifier, _appMode, _accountStatus);
    _connectivity = ConnectivityNotifier()..avvia();
    _notifications = NotificationsCoordinator();
    // La navigazione al tap passa dal router: il servizio tipizzato conserva la
    // destinazione se l'utente non è ancora autenticato e la apre dopo il login.
    _notificationNavigation = NotificationNavigationService(
      router: _router,
      auth: _authNotifier,
    );
    _notifications.onTapMessage = _notificationNavigation.handleTapData;
    // Al logout: disattiva il device (mentre ancora autenticati, best-effort) e
    // scarta la destinazione pendente. Non blocca il logout se fallisce.
    _authService.onBeforeSignOut = (uid) async {
      await _notifications.disattivaDeviceAlLogout(uid);
      _notificationNavigation.cancellaPending();
    };
    // Non blocca l'avvio: la ricezione si attiva in background.
    _notifications.init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notificationNavigation.dispose();
    _notifications.dispose();
    _connectivity.dispose();
    _router.dispose();
    _authNotifier.dispose();
    _appMode.dispose();
    _accountStatus.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Al ritorno da background i listener Firestore (appMode/account) si
    // riconnettono da soli; qui rinfreschiamo la claim admin (bypass
    // manutenzione), l'unica cosa letta una tantum dal token.
    if (state == AppLifecycleState.resumed) {
      _authNotifier.refreshClaimAdmin();
    }
  }

  @override
  Widget build(BuildContext context) {
    // AuthServiceScope espone l'unica istanza condivisa di AuthService; AuthScope
    // rende l'AuthNotifier raggiungibile dalle pagine (es. onboarding). Entrambi
    // stanno sopra MaterialApp.router, senza singleton globali mutabili.
    return AuthServiceScope(
      service: _authService,
      child: NotificationsScope(
        coordinator: _notifications,
        child: NotificationNavigationScope(
          service: _notificationNavigation,
          child: AuthScope(
            notifier: _authNotifier,
            // AppModeScope sopra il router: la schermata di manutenzione (e ogni
            // futura UI reattiva alla modalità) legge lo stato globale da qui.
            child: AppModeScope(
              notifier: _appMode,
              // AccountStatusScope sopra il router: la schermata di blocco
              // legge lo stato di moderazione dell'utente da qui.
              child: AccountStatusScope(
                notifier: _accountStatus,
                child: MaterialApp.router(
                  title: 'FantaYouPong',
                  debugShowCheckedModeBanner: false,
                  // Tema centralizzato: unica fonte di verità per colori, tipografia
                  // e stile dei componenti (lib/core/theme/app_theme.dart).
                  theme: buildAppTheme(),
                  // Tap fuori da un campo ⇒ tastiera chiusa, ovunque. Montato qui
                  // sopra ogni rotta invece che schermata per schermata: la regola
                  // vale sempre, e ripeterla a mano è il modo in cui una schermata
                  // nuova se ne dimentica.
                  // Il gate offline sta SOPRA il router e sotto di sé non tocca
                  // nulla: rotta corrente, stato dei bloc e sessione restano dove
                  // sono, e al ritorno della linea l'utente si ritrova dov'era.
                  builder: (context, child) => DismissKeyboard(
                    child: ConnectionGate(
                      notifier: _connectivity,
                      child: child ?? const SizedBox.shrink(),
                    ),
                  ),
                  routerConfig: _router,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
