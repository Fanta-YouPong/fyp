import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

import '../utils/dati_remoti.dart';

/// Voce denormalizzata di una classifica (piano v3 §13), scritta dalla
/// fase publish in `classifiche/{gid|generale}/entries/{uid}` con DENSE
/// RANKING (1,1,2) precalcolato e SOLO utenti `role=='user'`.
class ClassificaEntry extends Equatable {
  final String uid;
  final int rank;
  final double punti;
  final String username;
  final String teamName;
  final String? profileImageUrl;

  const ClassificaEntry({
    required this.uid,
    required this.rank,
    required this.punti,
    this.username = '',
    this.teamName = '',
    this.profileImageUrl,
  });

  factory ClassificaEntry.fromFirestore(
    DocumentSnapshot doc, {
    bool generale = false,
  }) {
    final map = doc.data() as Map<String, dynamic>? ?? {};
    // Il totale ufficiale comprende i macrobonus. Le proiezioni di stagioni
    // precedenti possono contenere soltanto il campo storico `punti`.
    final totale = generale ? map['generalTotal'] : null;
    return ClassificaEntry(
      uid: doc.id,
      rank: int.tryParse(map['rank']?.toString() ?? '') ?? 0,
      punti: totale is num && totale.isFinite
          ? totale.toDouble()
          : numeroRemoto(map['punti'], 'classifica.punti'),
      username: map['username']?.toString() ?? '',
      teamName: map['teamName']?.toString() ?? '',
      profileImageUrl: map['profileImageUrl']?.toString(),
    );
  }

  @override
  List<Object?> get props => [
    uid,
    rank,
    punti,
    username,
    teamName,
    profileImageUrl,
  ];
}
