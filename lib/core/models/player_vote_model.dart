import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

import '../utils/dati_remoti.dart';

/// Voto di un giocatore in una specifica fantagiornata.
/// Documento in `fantagiornate/{giornataId}/votes/{playerId}`.
///
/// Ora i valori sono fittizi (seeder admin) per popolare il DB e testare il
/// motore; in futuro `votoFinale` sarà calcolato dall'algoritmo sui risultati
/// reali (vittoria attesa/inattesa + bonus/malus + coefficienti). Il motore di
/// calcolo punteggi consuma SEMPRE `votoFinale`, indipendentemente dalla fonte.
class PlayerVoteModel extends Equatable {
  final String playerId;
  final double votoBase;
  final double bonus;
  final double malus;
  final double votoFinale;
  final bool presente;

  const PlayerVoteModel({
    required this.playerId,
    this.votoBase = 6.0,
    this.bonus = 0.0,
    this.malus = 0.0,
    this.votoFinale = 6.0,
    this.presente = true,
  });

  factory PlayerVoteModel.fromFirestore(DocumentSnapshot doc) {
    final map = doc.data() as Map<String, dynamic>? ?? {};
    return PlayerVoteModel(
      playerId: doc.id,
      votoBase: numeroRemoto(map['votoBase'], 'voto.votoBase', fallback: 6),
      bonus: numeroRemoto(map['bonus'], 'voto.bonus'),
      malus: numeroRemoto(map['malus'], 'voto.malus'),
      votoFinale: numeroRemoto(
        map['votoFinale'],
        'voto.votoFinale',
        fallback: 6,
      ),
      presente: booleanoRemoto(
        map['presente'],
        'voto.presente',
        fallback: true,
      ),
    );
  }

  @override
  List<Object?> get props => [
    playerId,
    votoBase,
    bonus,
    malus,
    votoFinale,
    presente,
  ];
}
