import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/notification_preferences.dart';

/// Legge e scrive le preferenze notifiche su `users/{uid}`.
///
/// La scrittura è un `set(merge:true)` che tocca ESCLUSIVAMENTE
/// `notificationsEnabled` e `notificationPrefs` (vedi [NotificationPreferences.toUserMergeMap]):
/// mai i campi competitivi (ruolo, punteggio, crediti, rosa…). Le Firestore
/// rules impongono comunque lo stesso vincolo lato server via `affectedKeys()`.
///
/// La lettura passa dallo stream utente esistente (`AuthService.getUserProfile`),
/// quindi qui non c'è un secondo listener: questo servizio si occupa solo delle
/// scritture.
class NotificationPreferencesService {
  NotificationPreferencesService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  Future<void> salva(NotificationPreferences prefs) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    await _firestore
        .collection('users')
        .doc(uid)
        .set(prefs.toUserMergeMap(), SetOptions(merge: true));
  }

  /// Aggiorna solo la preferenza generale, conservando le categorie correnti
  /// (la disattivazione generale non deve perderle).
  Future<void> impostaGenerale(bool enabled, NotificationPreferences correnti) {
    return salva(correnti.copyWith(enabled: enabled));
  }
}
