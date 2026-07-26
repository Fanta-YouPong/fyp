import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'core/router/app_router.dart';
import 'core/router/auth_notifier.dart';
import 'core/services/auth_service.dart';
import 'features/bootstrap/bootstrap_gate.dart';
import 'features/bootstrap/startup.dart';
import 'features/bootstrap/startup_error_app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await startApp();
}

/// Sequenza di avvio, isolata da `main` perché la schermata d'errore possa
/// rilanciarla senza riavviare il processo.
Future<void> startApp() async {
  try {
    await initializeFirebase();
  } catch (error) {
    logBootstrap('Inizializzazione Firebase fallita', error);
    runApp(
      FypStartupErrorApp(
        failure: classifyStartupError(error),
        onRetry: startApp,
      ),
    );
    return;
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
          // Il loader vive SOPRA il router: mentre copre lo schermo il
          // redirect raggiunge la destinazione definitiva, così alla fine
          // della dissolvenza l'app è già sulla rotta giusta.
          builder: (context, child) => FypBootstrapGate(
            readiness: _authNotifier,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}
