import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

/// Riga di dettaglio del punteggio di uno slot titolare in una
/// fantagiornata.
class ScoreDetail extends Equatable {
  /// Chi produce il voto dello slot (titolare, oppure il subentrato).
  final String playerId;

  /// Il titolare originale dello slot (== [playerId] se non sostituito).
  final String titolareId;
  final double votoFinale;
  // Il titolare era assente ed è stato rimpiazzato da un subentrante.
  final bool sostituito;
  // Nessun subentrante idoneo: applicato il voto politico (4).
  final bool votoPolitico;
  // Voto assegnato dall'admin SOLO per questo utente (campo Firestore
  // `override`; rinominato qui per non oscurare l'annotazione @override).
  final bool overrideVoto;

  const ScoreDetail({
    required this.playerId,
    String? titolareId,
    required this.votoFinale,
    this.sostituito = false,
    this.votoPolitico = false,
    this.overrideVoto = false,
  }) : titolareId = titolareId ?? playerId;

  factory ScoreDetail.fromMap(Map<String, dynamic> map) {
    final playerId = (map['playerId'] ?? '').toString();
    return ScoreDetail(
      playerId: playerId,
      titolareId: (map['titolareId'] ?? playerId).toString(),
      votoFinale: (map['votoFinale'] ?? 0).toDouble(),
      sostituito: map['sostituito'] ?? false,
      votoPolitico: map['votoPolitico'] ?? false,
      overrideVoto: map['override'] ?? false,
    );
  }

  @override
  List<Object?> get props => [
        playerId,
        titolareId,
        votoFinale,
        sostituito,
        votoPolitico,
        overrideVoto,
      ];
}

/// Punteggio di un utente in una fantagiornata.
/// Documento in `users/{uid}/scores/{giornataId}`.
/// Scritto SOLO dalla Cloud Function di calcolo (server-authoritative).
class GiornataScoreModel extends Equatable {
  final String giornataId;

  /// Punteggio FINALE (= calcolato + eventuale correzione admin).
  /// Il campo Firestore autoritativo è `punteggioFinale`; `punti` resta come
  /// alias retro-compatibile (lo score scritto dal motore valorizza entrambi).
  final double punti;
  final List<ScoreDetail> dettaglio;
  final DateTime? calcolatoAt;

  /// Voto d'ufficio 44: l'utente non aveva mai salvato una formazione
  /// (regolamento §8.7). In tal caso [dettaglio] è vuoto.
  final bool ufficio;

  /// Totale della giornata come nome reale dello score (== [punti]): usato
  /// dalle Pagelle per non riferirsi a denominazioni inesistenti.
  double get punteggioFinale => punti;

  const GiornataScoreModel({
    required this.giornataId,
    this.punti = 0.0,
    this.dettaglio = const [],
    this.calcolatoAt,
    this.ufficio = false,
  });

  factory GiornataScoreModel.fromFirestore(DocumentSnapshot doc) {
    final map = doc.data() as Map<String, dynamic>? ?? {};
    final rawDettaglio = (map['dettaglio'] as List<dynamic>? ?? const []);
    return GiornataScoreModel(
      giornataId: doc.id,
      punti: (map['punti'] ?? map['punteggioFinale'] ?? 0).toDouble(),
      dettaglio: rawDettaglio
          .map((e) => ScoreDetail.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      calcolatoAt: (map['calcolatoAt'] as Timestamp?)?.toDate(),
      ufficio: map['ufficio'] ?? false,
    );
  }

  @override
  List<Object?> get props =>
      [giornataId, punti, dettaglio, calcolatoAt, ufficio];
}
