import 'package:equatable/equatable.dart';
import '../utils/date_format_it.dart';
import 'fantagiornata_model.dart';
import 'stato_beta.dart';

/// Anticipo del blocco formazione rispetto all'inizio della giornata, quando
/// la deadline non è salvata.
const Duration kAnticipoBlocco = Duration(minutes: 15);

const String kLineupWaitingCalcMessage =
    'La formazione di questa giornata è chiusa. Potrai schierare per la '
    'successiva dopo la conclusione delle gare, quando si aprirà la sua '
    'finestra.';

const String kLineupClosedByAdminMessage =
    'La formazione è stata chiusa dall\'organizzazione. Riaprirà a breve.';

const String kLineupNotYetOpenGenericMessage =
    'Le formazioni di questa giornata non sono ancora aperte.';

const String kLineupNoMatchdayMessage =
    'Non c\'è ancora una giornata in calendario. Appena ne verrà programmata '
    'una potrai schierare la tua formazione.';

const String kPronosticiWaitingCalcMessage =
    'La giornata è chiusa e i punteggi sono in calcolo. I pronostici di '
    'questa giornata non si modificano più.';

/// `true` quando la giornata si gioca con la SCHEDA DI PRONOSTICI invece che
/// con la formazione (FYP-CONTRACT-TP-001 §1).
///
/// Specchio di `TIPI_TORNEO` in `gestfyp/functions/phases/calcolo.js`:
/// `torneo` e `ci` (Campionati Italiani) sono le Fantagiornate dedicate a
/// eventi individuali, dove gli atleti della rosa non producono voti. Le
/// giornate di campionato — e le giovanili — restano alla formazione.
bool giornataAPronostici(TipoGiornata tipo) =>
    tipo == TipoGiornata.torneo || tipo == TipoGiornata.ci;

/// Che cosa chiude la deadline di una giornata di questo [tipo]: la
/// formazione o la scheda di pronostici. Il calendario pubblicato la chiama
/// «Scadenza formazioni» / «Scadenza predictions»; nell'app la scheda si
/// chiama «pronostici» ovunque, e qui pure.
String etichettaScadenza(TipoGiornata tipo) =>
    giornataAPronostici(tipo) ? 'Scadenza pronostici' : 'Scadenza formazioni';

/// Perché la finestra è chiusa. Serve alla UI per dire *cosa sta succedendo*
/// invece di un generico "non disponibile".
enum MotivoFinestraSchieramento {
  /// Formazione modificabile.
  disponibile,

  /// Deadline superata: formazione bloccata fino alla conclusione sportiva.
  /// Con dataFine assente o incoerente resta bloccata fino al calcolo.
  attesaCalcolo,

  /// La giornata è a calendario ma l'apertura (`aperturaAt`) non è ancora
  /// arrivata: c'è un target, c'è una data, e c'è un'attesa che ha una fine
  /// nota. Diverso da [indisponibile], che vuol dire "non c'è nulla".
  nonAncoraAperta,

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

  /// Istante di apertura del target (`aperturaAt`), quando è noto. Valorizzato
  /// soprattutto con [MotivoFinestraSchieramento.nonAncoraAperta]: è ciò che
  /// permette all'interfaccia di dire *quando* si apre invece di un generico
  /// "non ancora".
  final DateTime? apertura;

  const FinestraSchieramento({
    required this.aperta,
    this.motivo = MotivoFinestraSchieramento.disponibile,
    this.giornataTarget,
    this.termine,
    this.apertura,
  });

  /// `true` quando la giornata bersaglio si gioca a PRONOSTICI (TP-001 §1).
  ///
  /// Non cambia [aperta], che resta l'unico giudizio sulla finestra
  /// temporale: la deadline del calendario è la stessa per i due contratti
  /// (CF-001 §3), e ricalcolarla per tipo sarebbe due fonti di verità dove
  /// ce n'è una. Quello che cambia è COSA si compila dentro quella finestra.
  bool get aPronostici {
    final g = giornataTarget;
    return g != null && giornataAPronostici(g.tipo);
  }

  /// La FORMAZIONE è modificabile: finestra aperta e giornata di campionato.
  ///
  /// Nelle Fantagiornate Torneo non si schiera (TP-001 §1): la formazione non
  /// è «chiusa», semplicemente non c'entra con questa giornata.
  bool get formazioneAperta => aperta && !aPronostici;

  /// La SCHEDA DI PRONOSTICI è modificabile.
  bool get pronosticiAperti => aperta && aPronostici;

  /// Messaggio da mostrare quando la finestra è chiusa.
  String get messaggio {
    switch (motivo) {
      case MotivoFinestraSchieramento.disponibile:
        return '';
      case MotivoFinestraSchieramento.attesaCalcolo:
        return aPronostici
            ? kPronosticiWaitingCalcMessage
            : kLineupWaitingCalcMessage;
      case MotivoFinestraSchieramento.nonAncoraAperta:
        final quando = apertura;
        // L'attesa ha una fine nota: dirla è l'unica cosa utile qui.
        if (quando == null) {
          return aPronostici
              ? 'I pronostici di questa giornata non sono ancora aperti.'
              : kLineupNotYetOpenGenericMessage;
        }
        return aPronostici
            ? 'I pronostici si aprono ${formatScadenzaIt(quando)}.'
            : 'Le formazioni si aprono ${formatScadenzaIt(quando)}.';
      case MotivoFinestraSchieramento.chiusaDaAdmin:
        return aPronostici
            ? 'I pronostici sono stati chiusi dall\'organizzazione. '
                  'Riapriranno a breve.'
            : kLineupClosedByAdminMessage;
      case MotivoFinestraSchieramento.apertaDaAdmin:
        return '';
      case MotivoFinestraSchieramento.indisponibile:
        return kLineupNoMatchdayMessage;
    }
  }

  @override
  List<Object?> get props => [
    aperta,
    motivo,
    giornataTarget,
    termine,
    apertura,
  ];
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
///             "utile" significa non ancora calcolata né conclusa sportivamente;
///   aperta ⇔ esiste un target ∧ aperturaAt ≤ now < termine ∧ nessuna
///            chiusura forzata.
///
/// `termine` è `deadline`, oppure `dataInizio − 15 min` se non è salvata.
///
/// COSA È CAMBIATO (25/07/2026): la finestra ha di nuovo due estremi. Guardare
/// solo il termine bastava a proteggere la giornata in corso, ma faceva aprire
/// la successiva nell'istante esatto in cui la precedente veniva calcolata —
/// mentre il calendario, che legge `stato`, la mostrava ancora "In programma".
/// Due schermate della stessa app dicevano cose opposte sulla stessa giornata.
/// L'estremo sinistro è `aperturaAt`, lo stesso campo che l'orchestratore
/// server usa per commutare `programmata → aperta`: adesso client e calendario
/// derivano dallo stesso istante. `stato` resta descrittivo, non è tornato a
/// essere il permesso di scrivere. Una giornata SENZA `aperturaAt` si comporta
/// come prima (aperta fino al termine): il campo è opzionale e la sua assenza
/// non deve bloccare un calendario legittimo.
///
/// COSA È CAMBIATO (21/07/2026): prima serviva anche `stato == aperta`, quindi
/// una giornata `programmata` — regolarmente a calendario, con la deadline
/// lontana giorni — teneva la formazione chiusa finché un amministratore non
/// commutava lo stato. Quel periodo morto non proteggeva nulla: la deadline da
/// sola protegge già la giornata in corso. Ora `stato` descrive il ciclo di
/// vita della giornata e non è più il permesso di scrivere.
///
/// Dopo la deadline il target resta chiuso durante il periodo sportivo.
/// Avanza solo DOPO una dataFine coerente, anche senza risultati pubblicati.
/// DataFine mancante o precedente a inizio/deadline blocca l'avanzamento.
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
      // L'apertura forzata scavalca anche `aperturaAt`: è il senso stesso di
      // un'apertura anticipata decisa da un amministratore.
      return FinestraSchieramento(
        aperta: true,
        motivo: MotivoFinestraSchieramento.apertaDaAdmin,
        giornataTarget: g,
        termine: _termineDi(g),
        apertura: g.aperturaAt,
      );
    }
    // Non applicabile: si ricade sulla regola ordinaria invece di forzare.
  }

  FantagiornataModel? target;
  for (final g in giornate) {
    final fine = g.dataFine;
    final inizio = g.dataInizio;
    final termine = _termineDi(g);
    final fineCoerente =
        fine != null &&
        inizio != null &&
        termine != null &&
        !fine.isBefore(inizio) &&
        !fine.isBefore(termine);
    if (g.stato == StatoGiornata.calcolata && !fineCoerente) continue;
    if (fineCoerente && now.isAfter(fine)) continue;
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

  final apertura = target.aperturaAt;

  // Applicato DOPO l'individuazione del target: la UI deve poter dire QUALE
  // giornata è bloccata, non solo che qualcosa lo è.
  if (mode == BetaMode.forcedClosed) {
    return FinestraSchieramento(
      aperta: false,
      motivo: MotivoFinestraSchieramento.chiusaDaAdmin,
      giornataTarget: target,
      termine: termine,
      apertura: apertura,
    );
  }

  // Il termine prima dell'apertura: una deadline già scaduta descrive una
  // giornata da calcolare, e va detto anche se l'apertura fosse ancora avanti
  // (dato incoerente). L'attesa del calcolo vince sull'attesa dell'apertura.
  if (!now.isBefore(termine) || target.stato == StatoGiornata.calcolata) {
    return FinestraSchieramento(
      aperta: false,
      motivo: MotivoFinestraSchieramento.attesaCalcolo,
      giornataTarget: target,
      termine: termine,
      apertura: apertura,
    );
  }

  if (apertura != null && now.isBefore(apertura)) {
    return FinestraSchieramento(
      aperta: false,
      motivo: MotivoFinestraSchieramento.nonAncoraAperta,
      giornataTarget: target,
      termine: termine,
      apertura: apertura,
    );
  }

  return FinestraSchieramento(
    aperta: true,
    motivo: MotivoFinestraSchieramento.disponibile,
    giornataTarget: target,
    termine: termine,
    apertura: apertura,
  );
}
