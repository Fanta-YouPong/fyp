import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/giornata_score_model.dart';
import '../models/player_model.dart';
import 'players_query.dart';

/// Letture dei punteggi di giornata dell'utente
/// (`users/{uid}/scores/{giornataId}`, scritti SOLO dalla Cloud Function).
/// Centralizza le query che prima vivevano dentro i widget della home.
class ScoresService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Ultimo punteggio calcolato, o null se non esiste ancora.
  Future<GiornataScoreModel?> lastScore(String uid) async {
    final snap = await _firestore
        .collection('users')
        .doc(uid)
        .collection('scores')
        .orderBy('calcolatoAt', descending: true)
        .limit(1)
        .get();
    if (snap.docs.isEmpty) return null;
    return GiornataScoreModel.fromFirestore(snap.docs.first);
  }

  /// Giocatori citati nel dettaglio di uno score (lettura mirata per id).
  Future<Map<String, PlayerModel>> playersOfScore(
    GiornataScoreModel score,
  ) async {
    final ids = score.dettaglio.map((d) => d.playerId).toSet().toList();
    final players = await fetchPlayersByIds(_firestore, ids);
    return {for (final p in players) p.id: p};
  }
}
