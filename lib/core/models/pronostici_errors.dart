/// Contratto d'errore della scheda pronostici, lato client.
///
/// Come per le leghe, la UI ragiona sul CODICE MACCHINA in `details.codice`,
/// mai sul testo: la stringa del server è per gli umani e può cambiare, il
/// codice è il contratto stabile con gestfyp.
///
/// I codici sono lo specchio di `CODICE` in `functions/predictions_save.js`.
/// `savePronostici` li rilancia come `HttpsError('failed-precondition', …,
/// {codice})`.
library;

import '../account_status/account_status.dart';
import '../app_mode/app_mode_errors.dart';

/// Codici che il backend può mettere in `details.codice` rifiutando un
/// salvataggio di scheda.
abstract final class PronosticiErrorCodes {
  /// La deadline è passata: dopo, la scheda è bloccata (TP-001 §4).
  static const String deadlineSuperata = 'deadlineSuperata';

  /// Risposta a una domanda che non appartiene a questa Fantagiornata.
  static const String domandaSconosciuta = 'domandaSconosciuta';

  /// La domanda non accetta (più) risposte: bozza, congelata o già risolta.
  static const String domandaNonAperta = 'domandaNonAperta';

  /// Opzione fuori dall'elenco ammesso dalla domanda.
  static const String opzioneNonAmmessa = 'opzioneNonAmmessa';

  /// Payload di risposte malformato.
  static const String formatoRisposteNonValido = 'formatoRisposteNonValido';

  /// La Fantagiornata non si gioca a pronostici: si schiera la formazione.
  static const String fantagiornataSenzaPronostici =
      'fantagiornataSenzaPronostici';
}

/// Estrae il codice macchina dal `details` di una `FirebaseFunctionsException`.
///
/// PURA (prende `Object?`, non l'eccezione) per restare testabile senza
/// inizializzare i plugin Firebase, come le sorelle leghe/appMode.
String? pronosticiErrorCode(Object? details) {
  if (details is! Map) return null;
  final codice = details['codice'] ?? details['reason'];
  return codice is String && codice.isNotEmpty ? codice : null;
}

/// Messaggi utente, uno per codice.
///
/// Nessuno di questi testi nomina `questionId`, stati o collection: sono veri
/// e non aiutano chi sta compilando una scheda.
const Map<String, String> _messaggi = {
  PronosticiErrorCodes.deadlineSuperata:
      'I pronostici di questa giornata sono chiusi: vale l\'ultima scheda '
      'salvata entro la scadenza.',
  PronosticiErrorCodes.domandaSconosciuta:
      'La scheda non corrisponde più alle domande di questa giornata. '
      'Ricarica la pagina e riprova.',
  PronosticiErrorCodes.domandaNonAperta:
      'Una delle domande non accetta più risposte. Ricarica la pagina per '
      'vedere la scheda aggiornata.',
  PronosticiErrorCodes.opzioneNonAmmessa:
      'Una delle risposte non è tra quelle previste. Ricarica la pagina e '
      'scegli di nuovo.',
  PronosticiErrorCodes.formatoRisposteNonValido:
      'Scheda non valida. Ricarica la pagina e riprova.',
  PronosticiErrorCodes.fantagiornataSenzaPronostici:
      'Questa giornata si gioca con la formazione, non con i pronostici.',
};

/// Tutti i codici noti al client, per la verifica di copertura: nessuno deve
/// cadere nel messaggio generico.
const Set<String> kPronosticiErrorCodesNoti = {
  PronosticiErrorCodes.deadlineSuperata,
  PronosticiErrorCodes.domandaSconosciuta,
  PronosticiErrorCodes.domandaNonAperta,
  PronosticiErrorCodes.opzioneNonAmmessa,
  PronosticiErrorCodes.formatoRisposteNonValido,
  PronosticiErrorCodes.fantagiornataSenzaPronostici,
};

/// Traduce l'errore della callable in un messaggio per il giocatore.
///
/// L'ordine delle precedenze ricalca `leagueErrorMessage` e
/// `lineupSaveErrorMessage`: blocco personale, poi modalità operativa, poi il
/// motivo specifico, poi la rete.
String pronosticiErrorMessage(String code, String? message, [Object? details]) {
  if (isUserBlockedDetails(details)) return kUserBlockedMessage;
  if (isAppModeBlockDetails(details)) return kAppModeBlockMessage;

  final noto = _messaggi[pronosticiErrorCode(details)];
  if (noto != null) return noto;

  if (code == 'unauthenticated') {
    return 'Sessione scaduta. Accedi di nuovo e riprova.';
  }
  if (code == 'permission-denied') {
    return 'Non hai i permessi per questa operazione.';
  }
  if (code == 'deadline-exceeded' || code == 'unavailable') {
    return 'Server non raggiungibile. Controlla la connessione e riprova.';
  }
  return message ?? 'Salvataggio dei pronostici non riuscito. Riprova.';
}

/// Eccezione di dominio dei pronostici: porta il codice macchina oltre al
/// testo, così la schermata può distinguere «è scaduta» — che chiude la
/// scheda — da un errore su cui ha senso riprovare.
class PronosticiException implements Exception {
  const PronosticiException(this.messaggio, {this.codice});

  final String? codice;
  final String messaggio;

  /// `true` quando la scheda non è più modificabile: la pagina passa allo
  /// stato bloccato invece di riproporre il salvataggio.
  bool get bloccata => codice == PronosticiErrorCodes.deadlineSuperata;

  @override
  String toString() => messaggio;
}
