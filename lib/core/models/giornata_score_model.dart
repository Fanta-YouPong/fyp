import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

/// Riga di dettaglio del punteggio di un titolare in una fantagiornata.
class ScoreDetail extends Equatable {
  final String playerId;
  final double votoFinale;
  // Il titolare era assente ed è stato rimpiazzato da un subentrante.
  final bool sostituito;
  // Nessun subentrante idoneo: applicato il voto politico (4).
  final bool votoPolitico;

  const ScoreDetail({
    required this.playerId,
    required this.votoFinale,
    this.sostituito = false,
    this.votoPolitico = false,
  });

  factory ScoreDetail.fromMap(Map<String, dynamic> map) {
    return ScoreDetail(
      playerId: (map['playerId'] ?? '').toString(),
      votoFinale: (map['votoFinale'] ?? 0).toDouble(),
      sostituito: map['sostituito'] ?? false,
      votoPolitico: map['votoPolitico'] ?? false,
    );
  }

  @override
  List<Object?> get props => [playerId, votoFinale, sostituito, votoPolitico];
}

/// Punteggio di un utente in una fantagiornata.
/// Documento in `users/{uid}/scores/{giornataId}`.
/// Scritto SOLO dalla Cloud Function di calcolo (server-authoritative).
class GiornataScoreModel extends Equatable {
  final String giornataId;
  final double punti;
  final List<ScoreDetail> dettaglio;
  final DateTime? calcolatoAt;

  const GiornataScoreModel({
    required this.giornataId,
    this.punti = 0.0,
    this.dettaglio = const [],
    this.calcolatoAt,
  });

  factory GiornataScoreModel.fromFirestore(DocumentSnapshot doc) {
    final map = doc.data() as Map<String, dynamic>? ?? {};
    final rawDettaglio = (map['dettaglio'] as List<dynamic>? ?? const []);
    return GiornataScoreModel(
      giornataId: doc.id,
      punti: (map['punti'] ?? 0).toDouble(),
      dettaglio: rawDettaglio
          .map((e) => ScoreDetail.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      calcolatoAt: (map['calcolatoAt'] as Timestamp?)?.toDate(),
    );
  }

  @override
  List<Object?> get props => [giornataId, punti, dettaglio, calcolatoAt];
}
