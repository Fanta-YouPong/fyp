import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';

/// Modalità operativa globale dell'app, letta da `config/appMode` (scritta solo
/// dal backend admin). Real-time: un cambio lato server — o il ritorno da
/// background — riallinea la UI senza refresh manuale. Il router vi si aggancia
/// per il gate di manutenzione.
///
/// La SICUREZZA reale resta lato server (Security Rules + Cloud Functions
/// rifiutano le scritture fuori da `normal`): questo notifier è solo la parte
/// UX. Fail-SAFE: un errore di lettura o una modalità sconosciuta valgono
/// `normal`, così un problema di rete sul documento non blocca i giocatori.
class AppModeNotifier extends ChangeNotifier {
  AppModeNotifier({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance {
    _sub = _firestore
        .collection('config')
        .doc('appMode')
        .snapshots()
        .listen(_onSnapshot,
            onError: (_) => _aggiorna('normal', null, null, false));
  }

  final FirebaseFirestore _firestore;
  late final StreamSubscription<DocumentSnapshot<Map<String, dynamic>>> _sub;

  String _mode = 'normal';
  String? _titolo;
  String? _messaggio;
  bool _adminBypass = false;

  String get mode => _mode;
  String? get titolo => _titolo;
  String? get messaggio => _messaggio;

  /// `true` se il documento consente agli admin di usare l'app in manutenzione
  /// (collaudo). Vale solo se l'utente è davvero admin (deciso nel router).
  bool get adminBypass => _adminBypass;

  static const Set<String> _modi = {
    'normal',
    'readOnly',
    'maintenance',
    'emergencyLock',
  };

  void _onSnapshot(DocumentSnapshot<Map<String, dynamic>> snap) {
    final data = snap.data();
    final raw = data?['mode'];
    _aggiorna(
      _modi.contains(raw) ? raw as String : 'normal',
      data?['titolo']?.toString(),
      data?['messaggio']?.toString(),
      data?['adminBypass'] == true,
    );
  }

  void _aggiorna(
    String mode,
    String? titolo,
    String? messaggio,
    bool adminBypass,
  ) {
    _mode = mode;
    _titolo = titolo;
    _messaggio = messaggio;
    _adminBypass = adminBypass;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub.cancel();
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
}) =>
    (inManutenzione(mode) && adminBypass && isAdmin) ? 'normal' : mode;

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
  static AppModeNotifier? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<AppModeScope>()
      ?.notifier;
}
