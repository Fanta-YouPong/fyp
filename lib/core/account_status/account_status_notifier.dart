import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';

import 'account_status.dart';

/// Sorgente reattiva dello stato di moderazione dell'utente LOGGATO, letto da
/// `users/{uid}.moderazione` (il proprietario legge il proprio doc). Real-time:
/// se un admin sospende/banna un utente mentre gioca, il gate lo porta alla
/// schermata di blocco senza bisogno di riavviare. Il router vi si aggancia.
///
/// Fail-SAFE ad "attivo": un errore di lettura, un doc assente o uno stato
/// sconosciuto NON bloccano il giocatore (un problema di rete non deve chiuderlo
/// fuori). La SICUREZZA reale è server-side (le callable rifiutano comunque le
/// scritture di chi è bloccato): questo è solo lo strato UX.
class AccountStatusNotifier extends ChangeNotifier {
  AccountStatusNotifier({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance {
    _authSub = _auth.authStateChanges().listen(_onAuth);
  }

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  late final StreamSubscription<User?> _authSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _docSub;

  String _stato = 'attivo';
  String? _motivo;
  DateTime? _fineAt;

  /// Stato EFFETTIVO: attivo | sospeso | bannato (sospensione scaduta ⇒ attivo).
  String get stato => _stato;
  bool get bloccato => accountBloccato(_stato);
  String? get motivo => _motivo;
  DateTime? get fineAt => _fineAt;

  void _onAuth(User? user) {
    _docSub?.cancel();
    _docSub = null;
    if (user == null) {
      _reset();
      return;
    }
    _docSub = _firestore
        .collection('users')
        .doc(user.uid)
        .snapshots()
        .listen(_onDoc, onError: (_) => _reset());
  }

  void _onDoc(DocumentSnapshot<Map<String, dynamic>> snap) {
    final mod = (snap.data()?['moderazione'] as Map?)?.cast<String, dynamic>();
    final record = ModerazioneUtente.fromMap(mod);
    _aggiorna(
      record?.statoEffettivo(DateTime.now()) ?? 'attivo',
      record?.motivo,
      record?.fineAt,
    );
  }

  void _reset() => _aggiorna('attivo', null, null);

  void _aggiorna(String stato, String? motivo, DateTime? fineAt) {
    if (_stato == stato && _motivo == motivo && _fineAt == fineAt) return;
    _stato = stato;
    _motivo = motivo;
    _fineAt = fineAt;
    notifyListeners();
  }

  @override
  void dispose() {
    _docSub?.cancel();
    _authSub.cancel();
    super.dispose();
  }
}

/// Espone l'[AccountStatusNotifier] alla schermata di blocco, senza singleton
/// globali mutabili.
class AccountStatusScope extends InheritedNotifier<AccountStatusNotifier> {
  const AccountStatusScope({
    super.key,
    required AccountStatusNotifier notifier,
    required super.child,
  }) : super(notifier: notifier);

  static AccountStatusNotifier of(BuildContext context) {
    final n = context
        .dependOnInheritedWidgetOfExactType<AccountStatusScope>()
        ?.notifier;
    assert(n != null, 'AccountStatusScope non trovato nel widget tree');
    return n!;
  }
}
