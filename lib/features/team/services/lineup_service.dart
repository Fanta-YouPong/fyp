import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import '../../../core/constants/backend.dart';
import '../../../core/models/player_model.dart';
import '../../../core/models/user_model.dart';
import '../../../core/services/players_query.dart';

class LineupService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Carica il roster dell'utente (lettura mirata per id, no scansione completa).
  Future<List<PlayerModel>> getRosterPlayers(String uid) async {
    final userDoc = await _firestore.collection('users').doc(uid).get();
    if (!userDoc.exists) throw Exception("Utente non trovato");

    final user = UserModel.fromFirestore(userDoc);
    return fetchPlayersByIds(_firestore, user.roster);
  }

  // Carica l'ultima formazione salvata (solo gli id), o null se non esiste.
  Future<({List<String> titolari, List<String> panchina})?> getSavedLineup(String uid) async {
    final doc = await _firestore
        .collection('users')
        .doc(uid)
        .collection('lineups')
        .doc('current')
        .get();
    if (!doc.exists) return null;
    final data = doc.data()!;
    return (
      titolari: List<String>.from(data['titolari'] ?? const []),
      panchina: List<String>.from(data['panchina'] ?? const []),
    );
  }

  /// Snapshot IMMUTABILE della formazione di una giornata
  /// (`lineups/{gid}`, congelato alla deadline). Serve al riepilogo Pagelle
  /// per i ruoli reali di quella giornata; null se non esiste.
  Future<({List<String> titolari, List<String> panchina})?> snapshotLineup(
      String uid, String gid) async {
    final doc = await _firestore
        .collection('users')
        .doc(uid)
        .collection('lineups')
        .doc(gid)
        .get();
    if (!doc.exists) return null;
    final data = doc.data()!;
    return (
      titolari: List<String>.from(data['titolari'] ?? const []),
      panchina: List<String>.from(data['panchina'] ?? const []),
    );
  }

  /// Stream della formazione salvata (null se non esiste ancora): alimenta
  /// il banner in home e si aggiorna da solo dopo il salvataggio via callable.
  Stream<({List<String> titolari, List<String> panchina})?> savedLineupStream(
      String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('lineups')
        .doc('current')
        .snapshots()
        .map((doc) {
      if (!doc.exists) return null;
      final data = doc.data()!;
      return (
        titolari: List<String>.from(data['titolari'] ?? const []),
        panchina: List<String>.from(data['panchina'] ?? const []),
      );
    });
  }

  // Salvataggio SERVER-AUTHORITATIVE: la callable valida la composizione
  // (11=5+6, panchina 5, tutti in rosa) e scrive lei lineups/current (le
  // rules vietano la scrittura diretta dal client). [uid] resta in firma per
  // compatibilità: il server usa l'utente autenticato.
  Future<void> saveLineup(String uid, List<String> titolariIds, List<String> panchinaIds) async {
    try {
      await FirebaseFunctions.instanceFor(region: kFunctionsRegion)
          .httpsCallable(
            'saveLineup',
            // Timeout esplicito: un backend irraggiungibile deve fallire in
            // fretta con un messaggio chiaro, non bloccare la UI ~70s.
            options: HttpsCallableOptions(timeout: const Duration(seconds: 20)),
          )
          .call<Map<String, dynamic>>({
        'titolariIds': titolariIds,
        'panchinaIds': panchinaIds,
      });
    } on FirebaseFunctionsException catch (e) {
      if (e.code == 'deadline-exceeded' || e.code == 'unavailable') {
        throw Exception('Server non raggiungibile. Controlla la connessione e riprova.');
      }
      throw Exception(e.message ?? 'Salvataggio della formazione non riuscito. Riprova.');
    }
  }
}
