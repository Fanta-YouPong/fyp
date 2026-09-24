import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/models/fantagiornata_model.dart';
import '../../../core/models/giornata_score_model.dart';
import '../../../core/models/player_model.dart';
import '../../../core/models/schieramento_window.dart';
import '../../../core/services/players_query.dart';
import '../../../core/services/scores_repository.dart';
import '../../team/services/lineup_service.dart';

/// Riga di voto di un giocatore (per titolari/panchina in Fase A, quando
/// il dettaglio per-slot dell'altro utente non è disponibile): [voto]
/// null ⇒ S.V.
typedef RigaVoto = ({PlayerModel player, double? voto});

/// Dettaglio della giornata di UN altro utente, costruito con soli dati
/// leggibili: totale da `classifiche/{gid}/entries/{uid}`, formazione da
/// snapshot `lineups/{gid}`, voti da `results/{gid}/{pid}`. Se la
/// proiezione sanificata (Fase B) è presente in `entries` con `dettaglio`,
/// vengono usati gli slot risolti (subentri/politico) al posto delle righe.
class UserGiornataDetail {
  const UserGiornataDetail({
    required this.gid,
    required this.totale,
    required this.ufficio,
    this.slots = const [],
    this.titolari = const [],
    this.panchina = const [],
    this.players = const {},
    this.assente = false,
    this.aPronostici = false,
  });

  final String gid;
  final double totale;
  final bool ufficio;

  /// Slot risolti (Fase B): subentri e voto politico visibili.
  final List<ScoreDetail> slots;

  /// Righe titolari/panchina (Fase A): voto pubblico, S.V. se assente.
  final List<RigaVoto> titolari;
  final List<RigaVoto> panchina;

  final Map<String, PlayerModel> players;

  /// L'utente non ha una entry per questa giornata (nessun dato).
  final bool assente;

  /// La giornata si gioca con la scheda di pronostici (torneo, ci): non c'è
  /// formazione da mostrare, e la sua assenza non significa «d'ufficio».
  final bool aPronostici;
}

/// Carica il dettaglio-giornata di un altro utente rispettando le regole
/// (nessuna lettura degli `scores` privati altrui).
class UserGiornataRepository {
  UserGiornataRepository({
    FirebaseFirestore? firestore,
    ScoresRepository? scores,
    LineupService? lineup,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _scores = scores ?? ScoresRepository(),
       _lineup = lineup ?? LineupService();

  final FirebaseFirestore _firestore;
  final ScoresRepository _scores;
  final LineupService _lineup;

  Future<List<FantagiornataModel>> giornateCalcolate() =>
      _scores.giornateCalcolate();

  Future<UserGiornataDetail> load(String uid, String gid) async {
    final entrySnap = await _firestore
        .collection('classifiche')
        .doc(gid)
        .collection('entries')
        .doc(uid)
        .get();
    if (!entrySnap.exists) {
      return UserGiornataDetail(
        gid: gid,
        totale: 0,
        ufficio: false,
        assente: true,
      );
    }
    final entry = entrySnap.data() ?? const {};
    final totale = (entry['punti'] ?? 0).toDouble();
    final ufficioFlag = entry['ufficio'] == true;

    // Fantagiornata Torneo o CI: si gioca con la scheda di pronostici e il
    // motore non congela MAI `lineups/{gid}` (gestfyp snapshot.js). Qui
    // l'assenza di snapshot è la norma, non un indizio d'ufficio: decide solo
    // il flag dell'entry (#105).
    final giornataSnap = await _firestore
        .collection('fantagiornate')
        .doc(gid)
        .get();
    final tipo = FantagiornataModel.tipoFromString(
      giornataSnap.data()?['tipo'] as String?,
    );
    if (giornataAPronostici(tipo)) {
      return UserGiornataDetail(
        gid: gid,
        totale: totale,
        ufficio: ufficioFlag,
        aPronostici: true,
      );
    }

    final snapshot = await _lineup.snapshotLineup(uid, gid);

    // Caso d'ufficio: flag esplicito (Fase B) OPPURE assenza di snapshot
    // (Fase A) — mai dedotto dal totale.
    final senzaFormazione = snapshot == null || snapshot.titolari.isEmpty;
    if (ufficioFlag || senzaFormazione) {
      return UserGiornataDetail(gid: gid, totale: totale, ufficio: true);
    }

    // Fase B: proiezione sanificata con dettaglio per-slot.
    final rawDettaglio = entry['dettaglio'];
    if (rawDettaglio is List && rawDettaglio.isNotEmpty) {
      final slots = rawDettaglio
          .map((e) => ScoreDetail.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
      final ids = <String>{
        for (final s in slots) ...[s.playerId, s.titolareId],
      }.toList();
      final players = await fetchPlayersByIds(_firestore, ids);
      return UserGiornataDetail(
        gid: gid,
        totale: totale,
        ufficio: false,
        slots: slots,
        players: {for (final p in players) p.id: p},
      );
    }

    // Fase A: titolari/panchina dallo snapshot + voti pubblici da results.
    final tutti = [...snapshot.titolari, ...snapshot.panchina];
    final voti = await _scores.votiResults(gid, tutti);
    final players = await fetchPlayersByIds(_firestore, tutti);
    final mappa = {for (final p in players) p.id: p};
    RigaVoto? riga(String id) =>
        mappa[id] == null ? null : (player: mappa[id]!, voto: voti[id]);
    return UserGiornataDetail(
      gid: gid,
      totale: totale,
      ufficio: false,
      titolari: [
        for (final id in snapshot.titolari)
          if (riga(id) != null) riga(id)!,
      ],
      panchina: [
        for (final id in snapshot.panchina)
          if (riga(id) != null) riga(id)!,
      ],
      players: mappa,
    );
  }
}
