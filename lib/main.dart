import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:go_router/go_router.dart';
import 'firebase_options.dart';
import 'firebase_options_beta.dart' as beta;
import 'core/constants/backend.dart';
import 'core/router/auth_notifier.dart';
import 'core/router/app_router.dart';
import 'core/services/auth_service.dart';

/// Con `--dart-define=USE_FIREBASE_EMULATORS=true` l'app punta agli emulatori
/// locali invece che alla produzione (gli emulatori si avviano dal repo
/// GestFYP, che possiede il backend). Host sovrascrivibile per i device
/// Android fisici/emulati: `--dart-define=FIREBASE_EMULATOR_HOST=10.0.2.2`.
const bool _useEmulators = bool.fromEnvironment('USE_FIREBASE_EMULATORS');
const String _emulatorHost =
    String.fromEnvironment('FIREBASE_EMULATOR_HOST', defaultValue: 'localhost');

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: kFypEnv == 'beta'
        ? beta.DefaultFirebaseOptions.currentPlatform
        : DefaultFirebaseOptions.currentPlatform,
  );
  if (_useEmulators) {
    // Host visibile nel log: su device fisico DEVE essere 0.0.0.0 (via
    // adb reverse), non "localhost" che i plugin rimappano in 10.0.2.2.
    debugPrint('FYP: emulatori Firebase attivi, host=$_emulatorHost');
    await FirebaseAuth.instance.useAuthEmulator(_emulatorHost, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(_emulatorHost, 8080);
    FirebaseFunctions.instanceFor(region: kFunctionsRegion)
        .useFunctionsEmulator(_emulatorHost, 5001);
    await FirebaseStorage.instance.useStorageEmulator(_emulatorHost, 9199);
  }
  // Crashlytics (audit A1/D1): raccolta spenta nel manifest; si attiva SOLO
  // nel flavor beta e mai su web (plugin non supportato). In prod resta
  // tutto spento: nessun dato inviato.
  if (!kIsWeb && kFypEnv == 'beta') {
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(true);
    FlutterError.onError =
        FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
  }
  runApp(const FantaYouPongApp());
}

class FantaYouPongApp extends StatefulWidget {
  const FantaYouPongApp({super.key});

  static const Color lightBg = Color(0xFFF8FAFC);
  static const Color electricBlue = Color(0xFF1D4ED8);

  @override
  State<FantaYouPongApp> createState() => _FantaYouPongAppState();
}

class _FantaYouPongAppState extends State<FantaYouPongApp> {
  late final AuthNotifier _authNotifier;
  late final AuthService _authService;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _authNotifier = AuthNotifier();
    _authService = AuthService();
    _router = createRouter(_authNotifier);
  }

  @override
  void dispose() {
    _router.dispose();
    _authNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // AuthServiceScope espone l'unica istanza condivisa di AuthService; AuthScope
    // rende l'AuthNotifier raggiungibile dalle pagine (es. onboarding). Entrambi
    // stanno sopra MaterialApp.router, senza singleton globali mutabili.
    return AuthServiceScope(
      service: _authService,
      child: AuthScope(
        notifier: _authNotifier,
        child: MaterialApp.router(
          title: 'FantaYouPong',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            scaffoldBackgroundColor: FantaYouPongApp.lightBg,
            colorScheme: ColorScheme.fromSeed(
              seedColor: FantaYouPongApp.electricBlue,
              brightness: Brightness.light,
            ),
            appBarTheme: const AppBarTheme(
              backgroundColor: Colors.white,
              elevation: 0,
              iconTheme: IconThemeData(color: Colors.black87),
            ),
            useMaterial3: true,
          ),
          routerConfig: _router,
        ),
      ),
    );
  }
}
