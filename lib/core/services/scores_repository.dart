import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/fantagiornata_model.dart';
import '../models/giornata_score_model.dart';
import '../models/schieramento_window.dart';
import '../models/ultimo_voto_atleta.dart';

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
    final snap = await _scores(
      uid,
    ).orderBy('calcolatoAt', descending: true).limit(1).get();
    if (snap.docs.isEmpty) return null;
    return GiornataScoreModel.fromFirestore(snap.docs.first);
  }

  /// Tutti gli score dell'utente, dal più recente. Alimenta lo storico
  /// giornate: passa dal modello e non dai campi grezzi, così il fallback
  /// `punti ?? punteggioFinale` vale anche qui. Il backend scrive oggi
  /// entrambi i campi, ma `punti` è dichiarato come compatibilità: leggerlo
  /// da solo significa mostrare 0 in silenzio il giorno in cui sparisce.
  Future<List<GiornataScoreModel>> allScores(String uid) async {
    final snap = await _scores(
      uid,
    ).orderBy('calcolatoAt', descending: true).get();
    return snap.docs.map(GiornataScoreModel.fromFirestore).toList();
  }

  /// Score dell'utente per una specifica giornata (null se assente).
  Future<GiornataScoreModel?> scoreFor(String uid, String gid) async {
    final doc = await _scores(uid).doc(gid).get();
    if (!doc.exists) return null;
    final data = doc.data();
    final totale = data?['punteggioFinale'] ?? data?['punti'];
    // Una correzione amministrativa può creare il documento prima del calcolo.
    if (totale is! num || !totale.isFinite) return null;
    return GiornataScoreModel.fromFirestore(doc);
  }

  /// Componente stagionale pubblicata nella classifica generale.
  Future<double?> macrobonusInClassifica(String uid) async {
    final doc = await _firestore
        .collection('classifiche')
        .doc('generale')
        .collection('entries')
        .doc(uid)
        .get();
    final valore = doc.data()?['macrobonusTotal'];
    return valore is num && valore.isFinite ? valore.toDouble() : null;
  }

  /// Voto pubblico (vista `results`) per un elenco di giocatori in una
  /// giornata: `null` = S.V./assente. Letture RAGGRUPPATE con `whereIn`
  /// (chunk di 30) invece di N letture puntuali: molte meno connessioni
  /// concorrenti → più robusto su device via adb reverse (evita i
  /// `unavailable` da saturazione del canale USB).
  Future<Map<String, double?>> votiResults(String gid, List<String> ids) async {
    if (ids.isEmpty) return {};
    final col = _firestore
        .collection('fantagiornate')
        .doc(gid)
        .collection('results');
    final out = {for (final id in ids) id: null as double?};
    const chunk = 30; // limite whereIn di Firestore
    for (var i = 0; i < ids.length; i += chunk) {
      final end = (i + chunk < ids.length) ? i + chunk : ids.length;
      final snap = await col
          .where(FieldPath.documentId, whereIn: ids.sublist(i, end))
          .get();
      for (final d in snap.docs) {
        final data = d.data();
        final presente = data['presente'] == true;
        final v = data['votoFinale'];
        out[d.id] = presente && v is num ? v.toDouble() : null;
      }
    }
    return out;
  }

  /// Voto di un atleta nell'ultima giornata CALCOLATA con voti atleta (le
  /// Fantagiornate Torneo non ne producono, TP-001 §1), per la scheda
  /// atleta. `null` se non c'e' ancora nessuna giornata calcolata.
  ///
  /// Con [uid] si legge anche la propria pagella di quella giornata: se
  /// l'atleta era uno dei propri slot, la sua scomposizione del voto e' li'.
  Future<UltimoVotoAtleta?> ultimoVotoAtleta(
    String playerId, {
    String? uid,
  }) async {
    final giornate = await giornateCalcolate();
    final conVoti = giornate.where((g) => !giornataAPronostici(g.tipo));
    if (conVoti.isEmpty) return null;
    final giornata = conVoti.last;
    final voti = await votiResults(giornata.id, [playerId]);
    ScoreDetail? dettaglio;
    if (uid != null) {
      final score = await scoreFor(uid, giornata.id);
      dettaglio = score?.dettaglio
          .where((d) => d.playerId == playerId)
          .firstOrNull;
    }
    return UltimoVotoAtleta(
      giornata: giornata,
      voto: voti[playerId],
      dettaglio: dettaglio,
    );
  }
}
