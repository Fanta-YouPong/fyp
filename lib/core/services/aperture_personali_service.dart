import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/aperture_personali.dart';

/// Le APERTURE PER UTENTE dell'utente collegato, in tempo reale.
///
/// Combina `aperture/{uid}` (leggibile solo dal proprietario) e
/// `config/aperturaRistretta`. Se l'una o l'altra non arriva, si prosegue
/// con quello che c'è: è una proiezione, il permesso lo dà il server.
class AperturePersonaliService {
  AperturePersonaliService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestoreIniettato = firestore,
      _authIniettata = auth;

  final FirebaseFirestore? _firestoreIniettato;
  final FirebaseAuth? _authIniettata;

  late final FirebaseFirestore _firestore =
      _firestoreIniettato ?? FirebaseFirestore.instance;
  late final FirebaseAuth _auth = _authIniettata ?? FirebaseAuth.instance;

  /// Sostituibile nei test: senza, servirebbe Firebase inizializzato.
  static Stream<AperturePersonali>? streamOverride;

  /// Stream delle aperture dell'utente collegato. Senza utente: [assente].
  Stream<AperturePersonali> get stream {
    final override = streamOverride;
    if (override != null) return override;
    final String? uid;
    try {
      uid = _auth.currentUser?.uid;
    } catch (_) {
      // Firebase non inizializzato (test di widget che non lo usano): la
      // proiezione ricade sulle regole ordinarie, il server decide comunque.
      return Stream.value(AperturePersonali.assente);
    }
    if (uid == null) return Stream.value(AperturePersonali.assente);
    return _combina(
      _firestore.collection('aperture').doc(uid).snapshots(),
      _firestore.collection('config').doc('aperturaRistretta').snapshots(),
    );
  }

  Stream<AperturePersonali> _combina(
    Stream<DocumentSnapshot<Map<String, dynamic>>> personale,
    Stream<DocumentSnapshot<Map<String, dynamic>>> ristretta,
  ) {
    final controller = StreamController<AperturePersonali>();
    Map<String, dynamic>? p;
    Map<String, dynamic>? r;
    void emetti() => controller.add(AperturePersonali.daDocumenti(p, r));

    StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? subP;
    StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? subR;
    controller.onListen = () {
      // Prima di qualunque snapshot vale «nessuna apertura»: la regola
      // ordinaria resta valida finché non arriva altro.
      emetti();
      subP = personale.listen(
        (s) {
          p = s.data();
          emetti();
        },
        onError: (_) {
          p = null;
          emetti();
        },
      );
      subR = ristretta.listen(
        (s) {
          r = s.data();
          emetti();
        },
        onError: (_) {
          r = null;
          emetti();
        },
      );
    };
    controller.onCancel = () async {
      await subP?.cancel();
      await subR?.cancel();
    };
    return controller.stream;
  }
}
