import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

import '../constants/calendario_fyp_2026_27.dart';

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
  final String? statoPipeline;
  final DateTime? pubblicataAt;

  /// Istante in cui la giornata si APRE allo schieramento. È il gemello della
  /// [deadline]: quella chiude la finestra, questo la apre. Il calendario lo
  /// pubblica per ogni giornata e l'orchestratore server lo usa per commutare
  /// `programmata → aperta`; senza di esso il client aprirebbe la giornata
  /// successiva nell'istante stesso in cui la precedente viene calcolata,
  /// contraddicendo il calendario che la mostra ancora "In programma".
  final DateTime? aperturaAt;

  /// Che cosa si gioca («Campionati a squadre», «Torneo assoluto»…), quando
  /// il documento lo porta. Per leggerlo usare [titoloEvento], che ripiega
  /// sul calendario pubblicato.
  final String? evento;

  /// Precisazione del calendario («Inclusa la V giornata di Serie A1 M…»),
  /// quando il documento la porta. Per leggerla usare [notaEvento].
  final String? nota;

  const FantagiornataModel({
    required this.id,
    required this.numero,
    this.tipo = TipoGiornata.campionato,
    this.stato = StatoGiornata.programmata,
    this.dataInizio,
    this.dataFine,
    this.deadline,
    this.statoPipeline,
    this.pubblicataAt,
    this.aperturaAt,
    this.evento,
    this.nota,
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

  /// Voce del calendario pubblicato che corrisponde a questa giornata.
  VoceCalendario? get _voceUfficiale =>
      voceCalendarioUfficiale(numero, dataInizio);

  /// Che cosa si gioca in questa giornata, o `null` se non si sa.
  ///
  /// Il campo del documento vince; altrimenti si usa il calendario pubblicato,
  /// ma solo se numero e giorno d'inizio coincidono con quelli previsti.
  String? get titoloEvento {
    final proprio = evento?.trim();
    if (proprio != null && proprio.isNotEmpty) return proprio;
    return _voceUfficiale?.evento;
  }

  /// La precisazione del calendario, o `null` se non c'è.
  String? get notaEvento {
    final propria = nota?.trim();
    if (propria != null && propria.isNotEmpty) return propria;
    // Un documento che dichiara il proprio evento non eredita la nota della
    // tabella: sarebbe la nota di un'altra giornata.
    final proprio = evento?.trim();
    if (proprio != null && proprio.isNotEmpty) return null;
    return _voceUfficiale?.nota;
  }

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
      statoPipeline: map['statoPipeline'] is String
          ? map['statoPipeline'] as String
          : null,
      pubblicataAt: switch (map['pubblicataAt']) {
        Timestamp t => t.toDate(),
        _ => null,
      },
      aperturaAt: (map['aperturaAt'] as Timestamp?)?.toDate(),
      evento: map['evento'] is String ? map['evento'] as String : null,
      nota: map['nota'] is String ? map['nota'] as String : null,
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
    statoPipeline,
    pubblicataAt,
    aperturaAt,
    evento,
    nota,
  ];
}
