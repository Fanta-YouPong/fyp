import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Sorgente di verità reattiva per lo stato di autenticazione e per il flag
/// di onboarding. Viene usata da [GoRouter] come `refreshListenable`: ogni
/// `notifyListeners()` ri-valuta il `redirect`.
///
/// Sostituisce il vecchio `AuthGate` (StreamBuilder) e l'ascolto imperativo
/// dell'onboarding che stava dentro `MainShell`.
class AuthNotifier extends ChangeNotifier {
  AuthNotifier({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance {
    _sub = _auth.authStateChanges().listen(_onAuthChanged);
  }

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  late final StreamSubscription<User?> _sub;

  User? _user;
  // null = ancora sconosciuto (profilo non caricato o errore di rete).
  bool? _hasSeenOnboarding;
  // false finché non arriva il primo evento di authStateChanges: evita il
  // flash di /login all'avvio a freddo per un utente già autenticato.
  bool _initialized = false;

  User? get user => _user;
  bool get isLoggedIn => _user != null;
  bool get initialized => _initialized;

  /// `true` solo quando sappiamo con certezza che l'utente NON ha ancora visto
  /// l'onboarding. In caso di stato sconosciuto restituiamo `false`, così non
  /// blocchiamo mai l'utente fuori dall'app (degradazione gradevole, coerente
  /// con il comportamento precedente).
  bool get needsOnboarding => _hasSeenOnboarding == false;

  Future<void> _onAuthChanged(User? user) async {
    _initialized = true;
    _user = user;

    if (user == null) {
      _hasSeenOnboarding = null;
      notifyListeners();
      return;
    }

    // Notifichiamo subito: il redirect può già spostare l'utente dalle pagine
    // di login/registrazione verso l'app, senza attendere Firestore.
    _hasSeenOnboarding = null;
    notifyListeners();

    // Carichiamo il flag onboarding. Se fallisce, restiamo in "sconosciuto"
    // (needsOnboarding == false) per non bloccare l'accesso.
    try {
      final doc = await _firestore.collection('users').doc(user.uid).get();
      // L'utente potrebbe essere cambiato durante l'await: ignoriamo dati stale.
      if (_user?.uid != user.uid) return;
      _hasSeenOnboarding = doc.data()?['hasSeenOnboarding'] == true;
      notifyListeners();
    } catch (_) {
      // Stato sconosciuto: nessuna azione (non forziamo l'onboarding).
    }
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
