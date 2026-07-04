import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import '../../features/market/models/market_draft.dart';
import '../constants/backend.dart';
import '../models/player_model.dart';
import 'players_query.dart';

class MarketService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Salvataggio SERVER-AUTHORITATIVE: la callable valida budget/limiti e
  // scrive lei roster/budgetResiduo/rosterCompletato (le rules vietano la
  // scrittura diretta dal client). [uid] resta in firma per compatibilità:
  // il server usa l'utente autenticato.
  Future<void> saveUserDraft(String uid, MarketDraft draft, bool isComplete) async {
    final playerIds = draft.players.map((p) => p.id).toList();
    try {
      await FirebaseFunctions.instanceFor(region: kFunctionsRegion)
          .httpsCallable('saveRoster')
          .call<Map<String, dynamic>>({
        'playerIds': playerIds,
        'confirm': isComplete,
      });
    } on FirebaseFunctionsException catch (e) {
      // failed-precondition porta il motivo leggibile dal validatore server.
      throw Exception(e.message ?? 'Salvataggio della rosa non riuscito. Riprova.');
    }
  }

  // Recupera il roster attuale per la modalità "Modifica"
  Future<List<PlayerModel>> getUserRoster(String uid) async {
    final userDoc = await _firestore.collection('users').doc(uid).get();
    if (!userDoc.exists) return [];

    final rosterIds = List<String>.from(userDoc.data()?['roster'] ?? []);
    // Lettura mirata per id (no scansione dell'intera collection players).
    return fetchPlayersByIds(_firestore, rosterIds);
  }

  // Recupera tutti i giocatori attivi (catalogo completo necessario al mercato)
  Future<List<PlayerModel>> getAllActivePlayers() async {
    final playersSnap =
        await _firestore.collection('players').where('isActive', isEqualTo: true).get();
    return playersSnap.docs.map((d) => PlayerModel.fromFirestore(d)).toList();
  }

  // STREAM PER STATO MERCATO
  // Ascolta in tempo reale se l'admin ha aperto o chiuso il mercato
  Stream<bool> get isMercatoApertoStream {
    return _firestore.collection('config').doc('market').snapshots().map((snapshot) {
      if (snapshot.exists && snapshot.data() != null) {
        return snapshot.data()!['isMercatoAperto'] == true;
      }
      return false; // Di default il mercato è chiuso se il documento non esiste
    });
  }

  // Controlla se l'utente ha già completato la rosa in precedenza
  Future<bool> isRosterCompleted(String uid) async {
    final userDoc = await _firestore.collection('users').doc(uid).get();
    if (!userDoc.exists) return false;
    return userDoc.data()?['rosterCompletato'] ?? false;
  }
}
