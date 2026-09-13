import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';

import 'update_requirement.dart';

/// Modalità operativa globale dell'app, letta da `config/appMode` (scritta solo
/// dal backend admin). Real-time: un cambio lato server — o il ritorno da
/// background — riallinea la UI senza refresh manuale. Il router vi si aggancia
/// per il gate di manutenzione.
///
/// L'ascolto è AGGANCIATO ALL'AUTENTICAZIONE, come in AccountStatusNotifier, e
/// non aperto una volta sola nel costruttore. Le rules su `config/{docId}`
/// richiedono `isSignedIn()`: un listener aperto prima del login riceve
/// `permission-denied`, e uno stream Firestore che va in errore TERMINA. Il
/// risultato era un notifier morto per tutta la sessione di chi effettuava
/// l'accesso a app già avviata — il gate di manutenzione non scattava più fino
/// al riavvio (a freddo funzionava solo perché la sessione era già ripristinata
/// quando il listener partiva: una corsa vinta per caso).
///
/// La SICUREZZA reale resta lato server (Security Rules + Cloud Functions
/// rifiutano le scritture fuori da `normal`): questo notifier è solo la parte
/// UX. Fail-SAFE: un errore di lettura o una modalità sconosciuta valgono
/// `normal`, così un problema di rete sul documento non blocca i giocatori.
class AppModeNotifier extends ChangeNotifier {
  /// [autenticato] e [sorgenteConfig] esistono per i test: sono tipi Dart puri,
  /// così il ciclo di vita della sottoscrizione è verificabile senza Firebase.
  AppModeNotifier({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    Stream<bool>? autenticato,
    Stream<Map<String, dynamic>?> Function()? sorgenteConfig,
  }) : _sorgenteConfig =
           sorgenteConfig ??
           (() => (firestore ?? FirebaseFirestore.instance)
               .collection('config')
               .doc('appMode')
               .snapshots()
               .map((s) => s.data())) {
    final stato =
        autenticato ??
        (auth ?? FirebaseAuth.instance)
            .authStateChanges()
            .map((u) => u != null)
            .distinct();
    _authSub = stato.listen(_onAuth);
  }

  final Stream<Map<String, dynamic>?> Function() _sorgenteConfig;
  late final StreamSubscription<bool> _authSub;
  StreamSubscription<Map<String, dynamic>?>? _docSub;

  String _mode = 'normal';
  String? _titolo;
  String? _messaggio;
  bool _adminBypass = false;
  bool _configLetta = false;
  UpdateRequirement? _requisitoAggiornamento;

  String get mode => _mode;
  String? get titolo => _titolo;
  String? get messaggio => _messaggio;

  /// `true` quando almeno uno snapshot del documento e' arrivato.
  ///
  /// Serve a distinguere «non lo so ancora» da «lo so, e non c'e' nulla»: senza
  /// questa differenza il gate d'aggiornamento non potrebbe mai TOGLIERE un
  /// blocco, perche' un documento ripulito dall'admin e un documento non
  /// ancora letto avrebbero lo stesso aspetto.
  bool get configLetta => _configLetta;

  /// Requisito di versione minima pubblicato nello STESSO documento della
  /// modalita' operativa.
  ///
  /// Sta qui e non in un notifier suo perche' e' lo stesso `config/appMode`:
  /// un secondo ascolto significherebbe un secondo punto in cui sbagliare il
  /// ciclo di vita rispetto all'autenticazione — che e' esattamente l'errore
  /// gia' pagato una volta e documentato sopra. Chi lo consuma
  /// (`UpdateGateNotifier`) lo confronta con la versione installata e non ne
  /// tiene copie: vale solo la soglia letta in questa sessione.
  UpdateRequirement? get requisitoAggiornamento => _requisitoAggiornamento;

  /// `true` se il documento consente agli admin di usare l'app in manutenzione
  /// (collaudo). Vale solo se l'utente è davvero admin (deciso nel router).
  bool get adminBypass => _adminBypass;

  static const Set<String> _modi = {
    'normal',
    'readOnly',
    'maintenance',
    'emergencyLock',
  };

  /// Login/logout: (ri)apre l'ascolto del documento. Da sloggati non si legge
  /// affatto — le rules lo vieterebbero — e si torna al fail-safe `normal`.
  void _onAuth(bool loggato) {
    _docSub?.cancel();
    _docSub = null;
    if (!loggato) {
      _reset();
      return;
    }
    _docSub = _sorgenteConfig().listen(_onData, onError: (_) => _reset());
  }

  void _onData(Map<String, dynamic>? data) {
    final raw = data?['mode'];
    _aggiorna(
      _modi.contains(raw) ? raw as String : 'normal',
      data?['titolo']?.toString(),
      data?['messaggio']?.toString(),
      data?['adminBypass'] == true,
      configLetta: true,
      requisito: UpdateRequirement.fromConfig(data),
    );
  }

  void _reset() => _aggiorna(
    'normal',
    null,
    null,
    false,
    configLetta: false,
    requisito: null,
  );

  void _aggiorna(
    String mode,
    String? titolo,
    String? messaggio,
    bool adminBypass, {
    required bool configLetta,
    required UpdateRequirement? requisito,
  }) {
    if (_mode == mode &&
        _titolo == titolo &&
        _messaggio == messaggio &&
        _adminBypass == adminBypass &&
        _configLetta == configLetta &&
        _requisitoAggiornamento == requisito) {
      return;
    }
    _mode = mode;
    _titolo = titolo;
    _messaggio = messaggio;
    _adminBypass = adminBypass;
    _configLetta = configLetta;
    _requisitoAggiornamento = requisito;
    notifyListeners();
  }

  @override
  void dispose() {
    _docSub?.cancel();
    _authSub.cancel();
    super.dispose();
  }
}

/// `true` quando l'app è chiusa ai giocatori (schermata dedicata). PURA.
bool inManutenzione(String mode) =>
    mode == 'maintenance' || mode == 'emergencyLock';

/// `true` quando l'app è in sola lettura: le scritture sono sospese ma l'app
/// resta navigabile (banner globale + CTA di salvataggio disabilitate). PURA.
bool appInSolaLettura(String mode) => mode == 'readOnly';

/// Modalità EFFETTIVA per il gate del router: un admin, quando il documento
/// abilita `adminBypass`, "vede" `normal` anche in manutenzione, così può usare
/// l'app per collaudarla. NON è una scorciatoia di sicurezza: le scritture
/// restano rifiutate server-side. PURA.
String modoConBypassAdmin(
  String mode, {
  required bool adminBypass,
  required bool isAdmin,
}) => (inManutenzione(mode) && adminBypass && isAdmin) ? 'normal' : mode;

/// Espone l'[AppModeNotifier] alle pagine (es. la schermata di manutenzione),
/// senza singleton globali mutabili.
class AppModeScope extends InheritedNotifier<AppModeNotifier> {
  const AppModeScope({
    super.key,
    required AppModeNotifier notifier,
    required super.child,
  }) : super(notifier: notifier);

  static AppModeNotifier of(BuildContext context) {
    final n = maybeOf(context);
    assert(n != null, 'AppModeScope non trovato nel widget tree');
    return n!;
  }

  /// Come [of] ma restituisce null se lo scope non è presente (es. una pagina
  /// montata in isolamento nei test): i chiamanti che leggono readOnly usano un
  /// default fail-safe ("normal") invece di far crashare la pagina.
  static AppModeNotifier? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppModeScope>()?.notifier;
}
