import 'package:equatable/equatable.dart';
import 'fantagiornata_model.dart';

/// Anticipo del blocco formazione rispetto all'inizio della giornata.
const Duration kAnticipoBlocco = Duration(minutes: 15);

/// Esito del calcolo della finestra di schieramento.
class FinestraSchieramento extends Equatable {
  /// `true` quando la formazione è modificabile.
  final bool aperta;

  /// La prossima giornata non ancora conclusa, o null se il calendario è
  /// vuoto/esaurito.
  final FantagiornataModel? giornataTarget;

  /// Momento del blocco (dataInizio − 15min del target), se c'è un target.
  final DateTime? termine;

  /// Quando la finestra riaprirà (fine della giornata target), solo se chiusa.
  final DateTime? prossimaApertura;

  const FinestraSchieramento({
    required this.aperta,
    this.giornataTarget,
    this.termine,
    this.prossimaApertura,
  });

  @override
  List<Object?> get props => [
    aperta,
    giornataTarget,
    termine,
    prossimaApertura,
  ];
}

/// Calcola la finestra di schieramento a partire dal calendario importato.
///
/// Regole (decise con l'utente): la formazione si blocca 15 minuti prima
/// dell'inizio della prossima giornata e riapre alla sua conclusione
/// (fine efficace = dataFine, o dataInizio se assente). FAIL-OPEN: senza
/// giornate future la finestra è aperta — il lock server-side arriverà col
/// motore di gioco.
FinestraSchieramento finestraSchieramento(
  List<FantagiornataModel> giornate,
  DateTime now,
) {
  FantagiornataModel? target;
  for (final g in giornate) {
    final inizio = g.dataInizio;
    if (inizio == null) continue; // senza data non concorre al calendario
    final fineEfficace = g.dataFine ?? inizio;
    if (fineEfficace.isBefore(now) || fineEfficace.isAtSameMomentAs(now)) {
      continue; // giornata conclusa
    }
    if (target == null || inizio.isBefore(target.dataInizio!)) {
      target = g;
    }
  }

  if (target == null) {
    return const FinestraSchieramento(aperta: true);
  }

  final termine = target.dataInizio!.subtract(kAnticipoBlocco);
  final aperta = now.isBefore(termine);
  return FinestraSchieramento(
    aperta: aperta,
    giornataTarget: target,
    termine: termine,
    prossimaApertura: aperta ? null : (target.dataFine ?? target.dataInizio),
  );
}
