import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

/// Modalità di una risorsa nei controlli beta.
enum BetaMode {
  automatic,
  forcedOpen,
  forcedClosed;

  static BetaMode fromId(String? id) {
    for (final m in values) {
      if (m.name == id) return m;
    }
    // Una modalità sconosciuta (schema più recente del client) non deve
    // diventare un blocco: si ricade sull'automatico, che è lo stato
    // prevedibile, e il server resta comunque l'unico a decidere davvero.
    return BetaMode.automatic;
  }
}

/// Codici macchina emessi dal backend.
///
/// Il testo mostrato all'utente vive QUI, non nel server: così cambiare una
/// frase non richiede un deploy delle Functions, e un client vecchio non
/// mostra messaggi pensati per uno schema che non conosce.
enum BetaReason {
  manualMarketOpen('MANUAL_MARKET_OPEN'),
  manualMarketClosed('MANUAL_MARKET_CLOSED'),
  manualLineupOpen('MANUAL_LINEUP_OPEN'),
  manualLineupClosed('MANUAL_LINEUP_CLOSED'),
  waitingForCalculation('WAITING_FOR_CALCULATION'),
  notYetOpen('NOT_YET_OPEN'),
  pastDeadline('PAST_DEADLINE'),
  noAvailableMatchday('NO_AVAILABLE_MATCHDAY'),
  automaticState('AUTOMATIC_STATE'),

  /// Codice non riconosciuto: schema più recente del client.
  sconosciuto('');

  const BetaReason(this.id);
  final String id;

  static BetaReason fromId(String? id) {
    for (final r in values) {
      if (r.id == id && r != BetaReason.sconosciuto) return r;
    }
    return BetaReason.sconosciuto;
  }

  /// Messaggio per l'utente. Vuoto quando non c'è nulla da spiegare.
  String get messaggio {
    switch (this) {
      case BetaReason.manualLineupClosed:
        return 'La formazione è stata chiusa dall\'organizzazione. '
            'Riaprirà a breve.';
      case BetaReason.manualLineupOpen:
        return 'La formazione è stata aperta dall\'organizzazione per una '
            'prova.';
      case BetaReason.manualMarketClosed:
        return 'Il mercato è stato chiuso dall\'organizzazione.';
      case BetaReason.manualMarketOpen:
        return 'Il mercato è stato aperto dall\'organizzazione per una prova.';
      case BetaReason.waitingForCalculation:
      case BetaReason.pastDeadline:
        return 'La giornata è chiusa e i punteggi sono in calcolo. Potrai '
            'schierare la formazione della prossima giornata appena saranno '
            'pubblicati.';
      case BetaReason.notYetOpen:
        // Il codice non porta l'istante: la data esatta la conosce il
        // calendario, che il client legge comunque (v. FinestraSchieramento).
        return 'Le formazioni di questa giornata non sono ancora aperte.';
      case BetaReason.noAvailableMatchday:
        return 'Non c\'è ancora una giornata in calendario. Appena ne verrà '
            'programmata una potrai schierare la tua formazione.';
      case BetaReason.automaticState:
      case BetaReason.sconosciuto:
        return '';
    }
  }
}

/// Proiezione pubblica dello stato beta (`config/statoBeta`).
///
/// È una PROIEZIONE, non la fonte di verità: serve a mostrare subito ciò che
/// sta accadendo e a disabilitare i comandi. Il permesso reale lo concede il
/// server, che ricalcola tutto per conto proprio a ogni salvataggio — quindi
/// una proiezione stantia non può autorizzare nulla di sbagliato.
class StatoBeta extends Equatable {
  const StatoBeta({
    required this.disponibile,
    this.schemaVersion = 0,
    this.marketMode = BetaMode.automatic,
    this.lineupMode = BetaMode.automatic,
    this.marketEffectiveOpen,
    this.lineupEffectiveOpen,
    this.targetGiornataId,
    this.reason = BetaReason.sconosciuto,
    this.expiresAt,
    this.updatedAt,
  });

  /// Versione dello schema che questo client sa interpretare.
  static const int schemaSupportato = 1;

  /// `false` quando il documento manca o non è interpretabile: in quel caso
  /// l'app si comporta come se non ci fossero override, perché è il
  /// comportamento sicuro — il server resta comunque l'ultima parola.
  final bool disponibile;

  final int schemaVersion;
  final BetaMode marketMode;
  final BetaMode lineupMode;
  final bool? marketEffectiveOpen;
  final bool? lineupEffectiveOpen;
  final String? targetGiornataId;
  final BetaReason reason;
  final DateTime? expiresAt;
  final DateTime? updatedAt;

  /// Stato di ripiego: nessun override noto.
  static const StatoBeta assente = StatoBeta(disponibile: false);

  /// La formazione è forzata (in un verso o nell'altro)?
  bool get lineupForzata => lineupMode != BetaMode.automatic;

  /// `true` se l'override dichiarato è scaduto secondo [ora].
  ///
  /// Il client non "applica" la scadenza — lo fa il server — ma evitare di
  /// mostrare un vincolo già finito è meglio che aspettare il tick.
  bool scaduto(DateTime ora) => expiresAt != null && !ora.isBefore(expiresAt!);

  factory StatoBeta.fromFirestore(DocumentSnapshot doc) {
    if (!doc.exists) return StatoBeta.assente;
    final data = doc.data();
    if (data is! Map<String, dynamic>) return StatoBeta.assente;
    return StatoBeta.fromMap(data);
  }

  /// Costruisce dallo snapshot. Non lancia mai: un documento malformato
  /// diventa [assente], perché rompere la pagina Formazione per un campo
  /// sbagliato sarebbe peggio che ignorare la proiezione.
  factory StatoBeta.fromMap(Map<String, dynamic> data) {
    final versione = _int(data['schemaVersion']);
    // Schema più recente di quello conosciuto: si ignora invece di
    // interpretare a caso campi che potrebbero aver cambiato significato.
    if (versione > schemaSupportato) return StatoBeta.assente;

    return StatoBeta(
      disponibile: true,
      schemaVersion: versione,
      marketMode: BetaMode.fromId(data['marketMode']?.toString()),
      lineupMode: BetaMode.fromId(data['lineupMode']?.toString()),
      marketEffectiveOpen: _bool(data['marketEffectiveOpen']),
      lineupEffectiveOpen: _bool(data['lineupEffectiveOpen']),
      targetGiornataId: _str(data['targetGiornataId']),
      reason: BetaReason.fromId(data['reasonCode']?.toString()),
      expiresAt: _data(data['expiresAt']),
      updatedAt: _data(data['updatedAt']),
    );
  }

  static int _int(dynamic v) => v is int ? v : int.tryParse('$v') ?? 0;

  static bool? _bool(dynamic v) => v is bool ? v : null;

  static String? _str(dynamic v) {
    if (v == null) return null;
    final s = v.toString();
    return s.isEmpty ? null : s;
  }

  static DateTime? _data(dynamic v) {
    if (v is Timestamp) return v.toDate();
    if (v is DateTime) return v;
    if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
    if (v is String) return DateTime.tryParse(v);
    return null;
  }

  @override
  List<Object?> get props => [
    disponibile,
    schemaVersion,
    marketMode,
    lineupMode,
    marketEffectiveOpen,
    lineupEffectiveOpen,
    targetGiornataId,
    reason,
    expiresAt,
    updatedAt,
  ];
}
