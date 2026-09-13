import 'dart:async' show unawaited;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:go_router/go_router.dart';

import 'core/account_status/account_status_notifier.dart';
import 'core/app_mode/app_mode_notifier.dart';
import 'core/app_mode/update_gate_notifier.dart';
import 'core/diagnostics/crash_reporting.dart';
import 'core/moderation/blocked_users_store.dart';
import 'core/router/app_router.dart';
import 'core/router/auth_notifier.dart';
import 'core/services/auth_service.dart';
import 'core/services/connectivity_notifier.dart';
import 'core/services/pending_invite_coordinator.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/connection_gate.dart';
import 'core/widgets/dismiss_keyboard.dart';
import 'features/bootstrap/app_prefetch.dart';
import 'features/bootstrap/bootstrap_gate.dart';
import 'features/bootstrap/combined_readiness.dart';
import 'features/bootstrap/startup.dart';
import 'features/bootstrap/startup_error_app.dart';
import 'features/notifications/services/notification_navigation_service.dart';
import 'features/notifications/services/notifications_coordinator.dart';
import 'features/notifications/services/push_background_handler.dart';
import 'features/update/update_gate.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await startApp();
}

/// Sequenza di avvio, isolata da `main` perché la schermata d'errore possa
/// rilanciarla senza riavviare il processo.
///
/// La guardia d'ambiente (BLK-02), la scelta fra opzioni beta e produzione e
/// gli emulatori stanno dentro `initializeFirebase`: qui restano solo le
/// attivazioni che dipendono dall'ambiente RISOLTO.
Future<void> startApp() async {
  final String env;
  try {
    env = await initializeFirebase();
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

  // Crashlytics in beta E in produzione (decisione del 2026-09-07, #49): le
  // regole — e perche' debug e web restano fuori — stanno accanto al codice
  // che le applica.
  await configuraCrashReporting(env: env);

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
  late final UpdateGateNotifier _aggiornamento;
  late final AccountStatusNotifier _accountStatus;
  late final AppPrefetch _prefetch;
  late final CombinedReadiness _readiness;
  late final AuthService _authService;
  late final GoRouter _router;
  late final ConnectivityNotifier _connectivity;
  late final NotificationsCoordinator _notifications;
  late final NotificationNavigationService _notificationNavigation;
  late final PendingInviteCoordinator _invitiPendenti;
  late final BlockedUsersStore _utentiBloccati;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Il contesto d'invito si ripristina PRIMA di tutto: chi torna dal sito
    // dopo il pagamento riapre l'app in un processo nuovo, e il token deve
    // essere già in memoria quando la guardia del router valuta la prima
    // rotta. Non blocca l'avvio — la lettura da disco arriva entro i primi
    // frame, e finché non arriva l'app si comporta come sempre.
    _invitiPendenti = PendingInviteCoordinator();
    // Autenticazione e precaricamento si iscrivono entrambi allo stream degli
    // uid: partono insieme, quindi il costo in tempo è il maggiore dei due e
    // non la somma.
    _authNotifier = AuthNotifier();
    _prefetch = AppPrefetch()..addListener(_onPrefetchChanged);
    _appMode = AppModeNotifier();
    // Versione minima: legge il pacchetto installato e la copia su disco
    // dell'ultimo requisito noto. Entrambe letture LOCALI, quindi entrano
    // nell'attesa d'avvio senza allungarla — girano in parallelo alle altre —
    // e in cambio il muro dell'aggiornamento è già deciso quando la schermata
    // d'avvio si toglie, invece di comparire sopra una Home già visibile.
    _aggiornamento = UpdateGateNotifier(appMode: _appMode);
    unawaited(_aggiornamento.avvia());
    // Cosa DEVE trattenere la schermata d'avvio, e cosa no.
    //
    // Trattengono: l'autenticazione, perché senza sapere chi sei la prima
    // rotta sarebbe sbagliata e si vedrebbe /login lampeggiare; e il requisito
    // di versione, perché sono due letture LOCALI e senza di esse il muro
    // dell'aggiornamento comparirebbe sopra una Home già scoperta.
    //
    // NON trattiene il precaricamento. È un'ottimizzazione — profilo, rosa,
    // calendario, formazione — e sono dati DELLE SCHERMATE, non dell'avvio:
    // dentro l'attesa significava che su rete lenta l'app restava coperta fino
    // al suo budget di 1,5 s per riempire una Home che ora sa mostrarsi da
    // sola. Continua a girare e continua a servire: quando vince la corsa le
    // schermate nascono popolate, quando la perde nasce lo scheletro — che è
    // esattamente il suo mestiere.
    _readiness = CombinedReadiness([_authNotifier, _aggiornamento]);
    _accountStatus = AccountStatusNotifier();
    _authService = AuthService();
    _router = createRouter(
      _authNotifier,
      _appMode,
      _accountStatus,
      inviti: _invitiPendenti,
    );
    // Il contesto d'invito sopravvive alla chiusura dell'app: chi torna dal
    // sito dopo il pagamento riparte da un processo nuovo. La lettura da disco
    // è asincrona, quindi al suo arrivo si chiede al router di rivalutare la
    // rotta — senza, il token arriverebbe un istante dopo la decisione e
    // l'utente resterebbe in home con l'invito ignorato.
    _invitiPendenti.ripristina().then((_) {
      if (mounted && _invitiPendenti.pendente != null) _router.refresh();
    });
    // Elenco locale degli utenti bloccati. La lettura da disco e'
    // asincrona e non blocca l'avvio: finche' non arriva, l'elenco e' vuoto e
    // si mostra tutto — il comportamento giusto mentre non si sa ancora, e
    // l'unico che non nasconde qualcuno per sbaglio.
    _utentiBloccati = BlockedUsersStore()..carica();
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

  void _onPrefetchChanged() {
    // I dati precaricati arrivano alle pagine via PrefetchScope, che è un
    // InheritedWidget: serve un rebuild perché lo vedano.
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notificationNavigation.dispose();
    _notifications.dispose();
    _connectivity.dispose();
    _router.dispose();
    _readiness.dispose();
    _prefetch.removeListener(_onPrefetchChanged);
    _prefetch.dispose();
    _authNotifier.dispose();
    _aggiornamento.dispose();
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
    return BlockedUsersScope(
      store: _utentiBloccati,
      child: AuthServiceScope(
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
                  // I dati precaricati durante il loader: le schermate li leggono
                  // da qui per nascere popolate invece di ripartire da uno spinner.
                  child: PrefetchScope(
                    data: _prefetch.data,
                    child: MaterialApp.router(
                      title: 'FantaYouPong',
                      debugShowCheckedModeBanner: false,
                      // Tema centralizzato: unica fonte di verità per colori, tipografia
                      // e stile dei componenti (lib/core/theme/app_theme.dart).
                      theme: buildAppTheme(),
                      // ── LINGUA (#55) ─────────────────────────────────────
                      //
                      // Senza queste tre righe i widget di SISTEMA restano in
                      // inglese: il date picker, il tooltip «Back» della
                      // freccia indietro, le etichette semantiche che lo
                      // screen reader legge, i dialoghi Material. Tutte le
                      // stringhe scritte da noi sono in italiano, quindi il
                      // risultato non era «un'app in inglese»: era un'app in
                      // italiano che a tratti parla inglese, che e' peggio —
                      // e per chi usa TalkBack o VoiceOver e' il momento in
                      // cui l'interfaccia diventa incomprensibile.
                      //
                      // `locale` FISSO e non ereditato dal dispositivo: l'app
                      // esiste in una lingua sola e i suoi testi sono
                      // costanti nel codice, non tradotti. Lasciare che il
                      // dispositivo scelga avrebbe prodotto la stessa
                      // incoerenza al contrario — bottoni di sistema in
                      // spagnolo sopra testi italiani.
                      locale: const Locale('it'),
                      supportedLocales: const [Locale('it')],
                      localizationsDelegates: const [
                        GlobalMaterialLocalizations.delegate,
                        GlobalWidgetsLocalizations.delegate,
                        GlobalCupertinoLocalizations.delegate,
                      ],
                      // Tap fuori da un campo ⇒ tastiera chiusa, ovunque. Montato qui
                      // sopra ogni rotta invece che schermata per schermata: la regola
                      // vale sempre, e ripeterla a mano è il modo in cui una schermata
                      // nuova se ne dimentica.
                      // Il gate offline sta SOPRA il router e sotto di sé non tocca
                      // nulla: rotta corrente, stato dei bloc e sessione restano dove
                      // sono, e al ritorno della linea l'utente si ritrova dov'era.
                      //
                      // Il loader sta sopra a TUTTO: mentre copre lo schermo il
                      // redirect raggiunge la destinazione definitiva e il prefetch
                      // riempie i dati, così alla fine della dissolvenza l'app è già
                      // sulla rotta giusta e con le schermate popolate. Sopra anche
                      // al gate offline, altrimenti in avvio senza rete si vedrebbe
                      // il banner di disconnessione al posto del loader.
                      // Il muro dell'aggiornamento sta SOTTO il gate offline:
                      // senza rete l'aggiornamento non si scarica, quindi la
                      // schermata utile è quella della connessione. Sta invece
                      // SOPRA il router perché deve coprire anche login e
                      // registrazione, che il gate di manutenzione lascia
                      // passare.
                      builder: (context, child) => FypBootstrapGate(
                        readiness: _readiness,
                        child: DismissKeyboard(
                          child: ConnectionGate(
                            notifier: _connectivity,
                            child: UpdateGate(
                              notifier: _aggiornamento,
                              child: child ?? const SizedBox.shrink(),
                            ),
                          ),
                        ),
                      ),
                      routerConfig: _router,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
