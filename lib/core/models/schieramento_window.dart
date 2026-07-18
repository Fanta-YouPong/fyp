import 'package:equatable/equatable.dart';
import 'fantagiornata_model.dart';

/// Anticipo del blocco formazione rispetto all'inizio della giornata.
const Duration kAnticipoBlocco = Duration(minutes: 15);

const String kLineupNotOpenMessage =
    'Le formazioni non sono ancora aperte. Potrai schierare la tua squadra '
    'quando verrà aperta la prossima giornata.';

const String kLineupLockedMessage =
    'La formazione è bloccata per la giornata in corso. Potrai modificarla '
    'quando si aprirà la prossima finestra di schieramento.';

enum MotivoFinestraSchieramento {
  disponibile,
  nonAncoraAperta,
  bloccata,
  indisponibile,
}

/// Esito del calcolo della finestra di schieramento.
class FinestraSchieramento extends Equatable {
  /// `true` quando la formazione è modificabile.
  final bool aperta;

  /// Motivo leggibile dello stato della finestra.
  final MotivoFinestraSchieramento motivo;

  /// La prima giornata datata non ancora calcolata, o null se non c'è target.
  final FantagiornataModel? giornataTarget;

  /// Deadline salvata, o dataInizio − 15min come fallback, se c'è un target.
  final DateTime? termine;

  /// Apertura successiva, solo quando nota in modo autorevole.
  final DateTime? prossimaApertura;

  const FinestraSchieramento({
    required this.aperta,
    this.motivo = MotivoFinestraSchieramento.disponibile,
    this.giornataTarget,
    this.termine,
    this.prossimaApertura,
  });

  @override
  List<Object?> get props => [
    aperta,
    motivo,
    giornataTarget,
    termine,
    prossimaApertura,
  ];
}

/// Calcola la finestra di schieramento a partire dal calendario importato.
///
/// Il target è la prima giornata datata non ancora calcolata. È modificabile
/// solo quando lo stato è `aperta` e la deadline non è trascorsa. Se la
/// deadline non è salvata, usa dataInizio − 15 minuti. Senza target, fail-open.
FinestraSchieramento finestraSchieramento(
  List<FantagiornataModel> giornate,
  DateTime now,
) {
  FantagiornataModel? target;
  for (final g in giornate) {
    final inizio = g.dataInizio;
    if (inizio == null || g.stato == StatoGiornata.calcolata) continue;
    if (target == null || inizio.isBefore(target.dataInizio!)) {
      target = g;
    }
  }

  if (target == null) {
    return const FinestraSchieramento(aperta: true);
  }

  final termine =
      target.deadline ?? target.dataInizio!.subtract(kAnticipoBlocco);
  final aperta = target.stato == StatoGiornata.aperta && now.isBefore(termine);
  final motivo = aperta
      ? MotivoFinestraSchieramento.disponibile
      : target.stato == StatoGiornata.programmata
      ? MotivoFinestraSchieramento.nonAncoraAperta
      : MotivoFinestraSchieramento.bloccata;
  return FinestraSchieramento(
    aperta: aperta,
    motivo: motivo,
    giornataTarget: target,
    termine: termine,
    prossimaApertura: null,
  );
}
