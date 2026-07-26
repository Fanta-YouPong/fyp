import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'core/router/app_router.dart';
import 'core/router/auth_notifier.dart';
import 'core/services/auth_service.dart';
import 'features/bootstrap/app_prefetch.dart';
import 'features/bootstrap/bootstrap_gate.dart';
import 'features/bootstrap/combined_readiness.dart';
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
  late final AppPrefetch _prefetch;
  late final CombinedReadiness _readiness;
  late final AuthService _authService;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    // Autenticazione e precaricamento si iscrivono entrambi allo stream degli
    // uid: partono insieme, quindi il costo in tempo è il maggiore dei due e
    // non la somma.
    _authNotifier = AuthNotifier();
    _prefetch = AppPrefetch()..addListener(_onPrefetchChanged);
    _readiness = CombinedReadiness([_authNotifier, _prefetch]);
    _authService = AuthService();
    _router = createRouter(_authNotifier);
  }

  void _onPrefetchChanged() {
    // I dati precaricati arrivano alle pagine via PrefetchScope, che è un
    // InheritedWidget: serve un rebuild perché lo vedano.
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _router.dispose();
    _readiness.dispose();
    _prefetch.removeListener(_onPrefetchChanged);
    _prefetch.dispose();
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
        child: PrefetchScope(
          data: _prefetch.data,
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
            // redirect raggiunge la destinazione definitiva e il prefetch
            // riempie i dati, così alla fine della dissolvenza l'app è già
            // sulla rotta giusta e con le schermate popolate.
            builder: (context, child) => FypBootstrapGate(
              readiness: _readiness,
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }
}
