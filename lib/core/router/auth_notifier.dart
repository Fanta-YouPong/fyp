import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Contratto minimo di cui la schermata di avvio ha bisogno per sapere quando
/// smettere di attendere. Tenerlo separato da [AuthNotifier] permette al gate
/// di essere testato senza toccare Firebase.
abstract interface class AppReadiness implements Listenable {
  bool get initialized;
  Future<void> retryResolution();
}

/// Legge il flag di onboarding dell'utente indicato.
typedef OnboardingFlagReader = Future<bool> Function(String uid);

/// Legge dal token se l'utente corrente ha un ruolo amministrativo.
///
/// Iniettabile come [OnboardingFlagReader] e per lo stesso motivo: il notifier
/// non deve conoscere i tipi di Firebase. Con `forza` il token viene riletto
/// dal server invece che dalla cache.
typedef AdminClaimReader = Future<bool> Function({required bool forza});

/// Stream degli uid dell'utente autenticato.
///
/// Condiviso fra i pezzi del bootstrap che devono partire appena l'utente è
/// noto, così girano in parallelo invece che in fila.
Stream<String?> firebaseUidStream() =>
    FirebaseAuth.instance.authStateChanges().map((user) => user?.uid);

Future<bool> _firestoreOnboardingFlag(String uid) async {
  final doc = await FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .get();
  return doc.data()?['hasSeenOnboarding'] == true;
}

Future<bool> _firebaseAdminClaim({required bool forza}) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return false;
  final claims = (await user.getIdTokenResult(forza)).claims;
  return claims != null &&
      (claims['adminRole'] != null || claims['admin'] == true);
}

/// Sorgente di verità reattiva per lo stato di autenticazione e per il flag
/// di onboarding. Viene usata da [GoRouter] come `refreshListenable`: ogni
/// `notifyListeners()` ri-valuta il `redirect`.
///
/// Sostituisce il vecchio `AuthGate` (StreamBuilder) e l'ascolto imperativo
/// dell'onboarding che stava dentro `MainShell`.
///
/// Le sorgenti esterne sono tutte iniettabili: in produzione arrivano da
/// Firebase, nei test da funzioni normali. Il notifier non conosce i tipi di
/// Firebase, solo un uid e due booleani.
class AuthNotifier extends ChangeNotifier implements AppReadiness {
  AuthNotifier({
    Stream<String?>? uidStream,
    OnboardingFlagReader? readOnboardingFlag,
    AdminClaimReader? readAdminClaim,
    Duration profileTimeout = const Duration(seconds: 4),
  }) : _readOnboardingFlag = readOnboardingFlag ?? _firestoreOnboardingFlag,
       _readAdminClaim = readAdminClaim ?? _firebaseAdminClaim,
       _profileTimeout = profileTimeout {
    _sub = (uidStream ?? firebaseUidStream()).listen(_onUidChanged);
  }

  final OnboardingFlagReader _readOnboardingFlag;
  final AdminClaimReader _readAdminClaim;
  final Duration _profileTimeout;
  late final StreamSubscription<String?> _sub;

  String? _uid;
  // null = ancora sconosciuto (profilo non caricato o errore di rete).
  bool? _hasSeenOnboarding;
  // false finché non arriva il primo evento di autenticazione: evita il
  // flash di /login all'avvio a freddo per un utente già autenticato.
  bool _initialized = false;
  // Claim admin dal token: serve SOLO al bypass manutenzione (un admin può
  // usare l'app in manutenzione se il documento lo consente). Fail-safe false.
  bool _isAdmin = false;
  // Il primo evento è l'unico che risolve ANCHE il profilo prima di
  // notificare: vedi _onUidChanged.
  bool _resolvedFirstEvent = false;

  String? get uid => _uid;
  bool get isLoggedIn => _uid != null;
  @override
  bool get initialized => _initialized;

  /// `true` se il token porta un ruolo amministrativo (`adminRole` o legacy
  /// `admin`). Non concede privilegi di scrittura (quelli sono server-side):
  /// abilita solo il bypass della schermata di manutenzione.
  bool get isAdmin => _isAdmin;

  /// `true` solo quando sappiamo con certezza che l'utente NON ha ancora visto
  /// l'onboarding. In caso di stato sconosciuto restituiamo `false`, così non
  /// blocchiamo mai l'utente fuori dall'app (degradazione gradevole, coerente
  /// con il comportamento precedente).
  bool get needsOnboarding => _hasSeenOnboarding == false;

  Future<void> _onUidChanged(String? uid) async {
    _uid = uid;

    if (uid == null) {
      _hasSeenOnboarding = null;
      _isAdmin = false;
      _initialized = true;
      _resolvedFirstEvent = true;
      notifyListeners();
      return;
    }

    // Il PRIMO evento (avvio a freddo) risolve anche il profilo prima di
    // notificare. Notificando subito, `needsOnboarding` sarebbe ancora false
    // e il redirect manderebbe l'utente in /home; poi l'arrivo del flag lo
    // strapperebbe verso /onboarding — una doppia navigazione visibile.
    //
    // Dal secondo evento in poi (login a app già avviata) notifichiamo subito:
    // le pagine di auth devono lasciare il posto all'app senza attendere
    // Firestore.
    final isFirstEvent = !_resolvedFirstEvent;

    if (!isFirstEvent) {
      _hasSeenOnboarding = null;
      _isAdmin = false;
      _initialized = true;
      notifyListeners();
    }

    // Claim admin dal token (per il bypass manutenzione): fail-safe a false.
    // Non fa parte dell'attesa del primo evento: il redirect non ne ha
    // bisogno per scegliere la rotta, e bloccarci qui allungherebbe l'avvio.
    unawaited(_leggiClaimAdmin(uid, forza: false));

    await _loadOnboardingFlag(uid);

    if (isFirstEvent) {
      _resolvedFirstEvent = true;
      _initialized = true;
      notifyListeners();
    }
  }

  /// Carica il flag onboarding. Se fallisce o scade il tempo restiamo in
  /// "sconosciuto" (needsOnboarding == false) per non bloccare l'accesso.
  Future<void> _loadOnboardingFlag(String uid) async {
    try {
      final seen = await _readOnboardingFlag(uid).timeout(_profileTimeout);
      // L'utente potrebbe essere cambiato durante l'await: ignoriamo dati stale.
      if (_uid != uid) return;
      _hasSeenOnboarding = seen;
      if (_resolvedFirstEvent) notifyListeners();
    } catch (_) {
      // Stato sconosciuto: nessuna azione (non forziamo l'onboarding).
    }
  }

  Future<void> _leggiClaimAdmin(String uid, {required bool forza}) async {
    try {
      final admin = await _readAdminClaim(forza: forza);
      // L'utente potrebbe essere cambiato durante l'await: ignoriamo dati stale.
      if (_uid != uid) return;
      if (admin == _isAdmin) return;
      _isAdmin = admin;
      notifyListeners();
    } catch (_) {
      // Fail-safe: nessun privilegio (non blocca nulla lato giocatore).
    }
  }

  /// Rilegge la claim admin dal token FORZANDO il refresh: da chiamare al
  /// ritorno da background, così un cambio di privilegi si riflette.
  Future<void> refreshClaimAdmin() async {
    final uid = _uid;
    if (uid != null) await _leggiClaimAdmin(uid, forza: true);
  }

  /// Rilancia la risoluzione dello stato iniziale dopo un errore di avvio.
  ///
  /// Se l'utente è noto ritenta la lettura del profilo; se non lo è, sblocca
  /// comunque il gate lasciando che il redirect porti al login.
  @override
  Future<void> retryResolution() async {
    final uid = _uid;
    if (uid != null) await _loadOnboardingFlag(uid);
    _resolvedFirstEvent = true;
    _initialized = true;
    notifyListeners();
  }

  /// Chiamato dalla pagina di onboarding dopo aver salvato il flag su Firestore,
  /// così il redirect smette immediatamente di rimandare a `/onboarding`.
  void markOnboardingSeen() {
    _hasSeenOnboarding = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

/// Espone [AuthNotifier] all'albero dei widget (incluse le pagine costruite da
/// go_router) senza ricorrere a singleton globali mutabili.
class AuthScope extends InheritedWidget {
  const AuthScope({super.key, required this.notifier, required super.child});

  final AuthNotifier notifier;

  static AuthNotifier of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AuthScope>();
    assert(scope != null, 'AuthScope non trovato nel widget tree');
    return scope!.notifier;
  }

  @override
  bool updateShouldNotify(AuthScope oldWidget) =>
      notifier != oldWidget.notifier;
}
