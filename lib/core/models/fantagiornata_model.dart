import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

/// Tipo di fantagiornata (dal regolamento).
enum TipoGiornata { campionato, torneo, ci, giovanile }

/// Ciclo di vita di una fantagiornata.
/// programmata → aperta (schierabile) → chiusa (deadline passata, in attesa voti)
/// → calcolata (punteggi assegnati).
enum StatoGiornata { programmata, aperta, chiusa, calcolata }

/// Una giornata del fantacampionato. Le scritture avvengono solo lato
/// admin/Cloud Function; il client legge soltanto.
class FantagiornataModel extends Equatable {
  final String id;
  final int numero;
  final TipoGiornata tipo;
  final StatoGiornata stato;
  final DateTime? dataInizio;
  final DateTime? dataFine;
  final DateTime? deadline;

  const FantagiornataModel({
    required this.id,
    required this.numero,
    this.tipo = TipoGiornata.campionato,
    this.stato = StatoGiornata.programmata,
    this.dataInizio,
    this.dataFine,
    this.deadline,
  });

  /// Parsing robusto degli enum: valori sconosciuti ⇒ default sensato.
  static TipoGiornata tipoFromString(String? value) =>
      TipoGiornata.values.firstWhere(
        (e) => e.name == value,
        orElse: () => TipoGiornata.campionato,
      );

  static StatoGiornata statoFromString(String? value) =>
      StatoGiornata.values.firstWhere(
        (e) => e.name == value,
        orElse: () => StatoGiornata.programmata,
      );

  /// `true` quando la giornata accetta modifiche alla formazione.
  bool get isSchierabile => stato == StatoGiornata.aperta;

  factory FantagiornataModel.fromFirestore(DocumentSnapshot doc) {
    final map = doc.data() as Map<String, dynamic>? ?? {};
    return FantagiornataModel(
      id: doc.id,
      numero: (map['numero'] ?? 0).toInt(),
      tipo: tipoFromString(map['tipo'] as String?),
      stato: statoFromString(map['stato'] as String?),
      dataInizio: (map['dataInizio'] as Timestamp?)?.toDate(),
      dataFine: (map['dataFine'] as Timestamp?)?.toDate(),
      deadline: (map['deadline'] as Timestamp?)?.toDate(),
    );
  }

  @override
  List<Object?> get props => [
    id,
    numero,
    tipo,
    stato,
    dataInizio,
    dataFine,
    deadline,
  ];
}
