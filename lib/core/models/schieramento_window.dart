import 'package:equatable/equatable.dart';
import 'fantagiornata_model.dart';
import 'stato_beta.dart';

/// Anticipo del blocco formazione rispetto all'inizio della giornata, quando
/// la deadline non è salvata.
const Duration kAnticipoBlocco = Duration(minutes: 15);

const String kLineupWaitingCalcMessage =
    'La giornata è chiusa e i punteggi sono in calcolo. Potrai schierare la '
    'formazione della prossima giornata appena saranno pubblicati.';

const String kLineupClosedByAdminMessage =
    'La formazione è stata chiusa dall\'organizzazione. Riaprirà a breve.';

const String kLineupNoMatchdayMessage =
    'Non c\'è ancora una giornata in calendario. Appena ne verrà programmata '
    'una potrai schierare la tua formazione.';

/// Perché la finestra è chiusa. Serve alla UI per dire *cosa sta succedendo*
/// invece di un generico "non disponibile".
enum MotivoFinestraSchieramento {
  /// Formazione modificabile.
  disponibile,

  /// Deadline superata: si attende il calcolo della giornata. Solo dopo il
  /// calcolo si apre la giornata successiva.
  attesaCalcolo,

  /// Chiusura manuale decisa da un amministratore.
  chiusaDaAdmin,

  /// Apertura manuale decisa da un amministratore, per una prova.
  apertaDaAdmin,

  /// Nessuna giornata utile a calendario, oppure dati incompleti.
  indisponibile,
}

/// Esito del calcolo della finestra di schieramento.
class FinestraSchieramento extends Equatable {
  /// `true` quando la formazione è modificabile.
  final bool aperta;

  /// Motivo dello stato della finestra.
  final MotivoFinestraSchieramento motivo;

  /// La prima giornata utile non ancora calcolata, o null se non c'è target.
  final FantagiornataModel? giornataTarget;

  /// Deadline salvata, o dataInizio − 15min come fallback, se c'è un target.
  final DateTime? termine;

  const FinestraSchieramento({
    required this.aperta,
    this.motivo = MotivoFinestraSchieramento.disponibile,
    this.giornataTarget,
    this.termine,
  });

  /// Messaggio da mostrare quando la finestra è chiusa.
  String get messaggio {
    switch (motivo) {
      case MotivoFinestraSchieramento.disponibile:
        return '';
      case MotivoFinestraSchieramento.attesaCalcolo:
        return kLineupWaitingCalcMessage;
      case MotivoFinestraSchieramento.chiusaDaAdmin:
        return kLineupClosedByAdminMessage;
      case MotivoFinestraSchieramento.apertaDaAdmin:
        return '';
      case MotivoFinestraSchieramento.indisponibile:
        return kLineupNoMatchdayMessage;
    }
  }

  @override
  List<Object?> get props => [aperta, motivo, giornataTarget, termine];
}

/// Istante oltre il quale la giornata non è più modificabile.
DateTime? _termineDi(FantagiornataModel g) {
  final deadline = g.deadline;
  if (deadline != null) return deadline;
  return g.dataInizio?.subtract(kAnticipoBlocco);
}

/// Chiave di ordinamento: `dataInizio` se c'è, altrimenti il termine.
DateTime _chiaveOrdine(FantagiornataModel g) => g.dataInizio ?? _termineDi(g)!;

/// Calcola la finestra di schieramento a partire dal calendario.
///
/// LA REGOLA — identica al server (`gestfyp/functions/lineup_window.js`):
///
///   target  = la PRIMA giornata utile in ordine di `dataInizio`, dove
///             "utile" significa non ancora calcolata;
///   aperta ⇔ esiste un target ∧ now < termine ∧ nessuna chiusura forzata.
///
/// `termine` è `deadline`, oppure `dataInizio − 15 min` se non è salvata.
///
/// COSA È CAMBIATO (21/07/2026): prima serviva anche `stato == aperta`, quindi
/// una giornata `programmata` — regolarmente a calendario, con la deadline
/// lontana giorni — teneva la formazione chiusa finché un amministratore non
/// commutava lo stato. Quel periodo morto non proteggeva nulla: la deadline da
/// sola protegge già la giornata in corso. Ora `stato` descrive il ciclo di
/// vita della giornata e non è più il permesso di scrivere.
///
/// Superata la deadline il target NON avanza finché la giornata non è
/// `calcolata`: accettare formazioni per la successiva mentre la precedente è
/// in lavorazione rischierebbe di far modificare ciò che sta per essere
/// valutato. Da qui [MotivoFinestraSchieramento.attesaCalcolo], che la UI usa
/// per dirlo esplicitamente invece di un generico "chiusa".
///
/// Funzione PURA: [now] arriva da fuori e non viene letto alcun orologio.
/// Resta comunque una comodità per l'interfaccia — l'ora del telefono non è
/// attendibile e il salvataggio è sempre riverificato dal server.
FinestraSchieramento finestraSchieramento(
  List<FantagiornataModel> giornate,
  DateTime now, {
  BetaMode mode = BetaMode.automatic,
  String? giornataForzataId,
}) {
  if (mode == BetaMode.forcedOpen) {
    // Scavalca stato e deadline: eccezione temporanea per i test, così la
    // deadline reale della giornata non va spostata per provare. Non si
    // applica a una giornata già calcolata: accettare formazioni per una
    // giornata valutata falserebbe risultati e classifiche.
    for (final g in giornate) {
      if (g.id != giornataForzataId) continue;
      if (g.stato == StatoGiornata.calcolata) break;
      return FinestraSchieramento(
        aperta: true,
        motivo: MotivoFinestraSchieramento.apertaDaAdmin,
        giornataTarget: g,
        termine: _termineDi(g),
      );
    }
    // Non applicabile: si ricade sulla regola ordinaria invece di forzare.
  }

  FantagiornataModel? target;
  for (final g in giornate) {
    if (g.stato == StatoGiornata.calcolata) continue;
    // Senza alcun riferimento temporale la giornata non è ordinabile né
    // verificabile: ignorarla è meglio che lasciarle fare da tappo.
    if (g.dataInizio == null && g.deadline == null) continue;

    if (target == null) {
      target = g;
      continue;
    }
    final chiave = _chiaveOrdine(g);
    final chiaveTarget = _chiaveOrdine(target);
    if (chiave.isBefore(chiaveTarget) ||
        (chiave == chiaveTarget && g.id.compareTo(target.id) < 0)) {
      // A parità di data l'id rende deterministico il target, che altrimenti
      // dipenderebbe dall'ordine di lettura da Firestore.
      target = g;
    }
  }

  if (target == null) {
    return const FinestraSchieramento(
      aperta: false,
      motivo: MotivoFinestraSchieramento.indisponibile,
    );
  }

  final termine = _termineDi(target);
  if (termine == null) {
    return FinestraSchieramento(
      aperta: false,
      motivo: MotivoFinestraSchieramento.indisponibile,
      giornataTarget: target,
    );
  }

  // Applicato DOPO l'individuazione del target: la UI deve poter dire QUALE
  // giornata è bloccata, non solo che qualcosa lo è.
  if (mode == BetaMode.forcedClosed) {
    return FinestraSchieramento(
      aperta: false,
      motivo: MotivoFinestraSchieramento.chiusaDaAdmin,
      giornataTarget: target,
      termine: termine,
    );
  }

  if (!now.isBefore(termine)) {
    return FinestraSchieramento(
      aperta: false,
      motivo: MotivoFinestraSchieramento.attesaCalcolo,
      giornataTarget: target,
      termine: termine,
    );
  }

  return FinestraSchieramento(
    aperta: true,
    motivo: MotivoFinestraSchieramento.disponibile,
    giornataTarget: target,
    termine: termine,
  );
}
