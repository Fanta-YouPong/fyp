import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/fantagiornata_model.dart';
import '../models/giornata_score_model.dart';

/// Letture degli SCORE propri dell'utente (`users/{uid}/scores/{gid}`,
/// leggibili solo dal proprietario/admin) e delle giornate `calcolata`.
/// Fonte unica condivisa da Home "Le tue pagelle", riepilogo Squadra e
/// (refactor) pagina Dettaglio Giornata, per non duplicare le stesse query.
class ScoresRepository {
  ScoresRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _scores(String uid) =>
      _firestore.collection('users').doc(uid).collection('scores');

  /// Giornate PUBBLICATE (`stato == 'calcolata'`), più recenti per ultime.
  /// Determina se le Pagelle sono disponibili e alimenta il selettore
  /// (le giornate non calcolate non compaiono).
  Future<List<FantagiornataModel>> giornateCalcolate() async {
    final snap = await _firestore
        .collection('fantagiornate')
        .where('stato', isEqualTo: 'calcolata')
        .orderBy('dataInizio')
        .get();
    return snap.docs.map(FantagiornataModel.fromFirestore).toList();
  }

  /// Ultimo score calcolato dell'utente (default di Home e Squadra).
  Future<GiornataScoreModel?> latestScore(String uid) async {
    final snap = await _scores(uid)
        .orderBy('calcolatoAt', descending: true)
        .limit(1)
        .get();
    if (snap.docs.isEmpty) return null;
    return GiornataScoreModel.fromFirestore(snap.docs.first);
  }

  /// Score dell'utente per una specifica giornata (null se assente).
  Future<GiornataScoreModel?> scoreFor(String uid, String gid) async {
    final doc = await _scores(uid).doc(gid).get();
    if (!doc.exists) return null;
    return GiornataScoreModel.fromFirestore(doc);
  }

  /// Voto pubblico (vista `results`) per un elenco di giocatori in una
  /// giornata: `null` = S.V./assente. Letture puntuali (id limitati alla
  /// rosa), usate per panchina/riserve nel riepilogo Squadra.
  Future<Map<String, double?>> votiResults(
      String gid, List<String> ids) async {
    if (ids.isEmpty) return {};
    final col = _firestore
        .collection('fantagiornate')
        .doc(gid)
        .collection('results');
    final snaps = await Future.wait(ids.map((id) => col.doc(id).get()));
    final out = <String, double?>{};
    for (final s in snaps) {
      final data = s.data();
      final presente = data != null && data['presente'] == true;
      final v = data == null ? null : data['votoFinale'];
      out[s.id] = presente && v is num ? v.toDouble() : null;
    }
    return out;
  }
}
