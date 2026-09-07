/// Contratto d'errore dell'attivazione dell'iscrizione, lato client.
///
/// Come per `APP_MODE_BLOCK`, `USER_BLOCKED` e le leghe private, la UI ragiona
/// sul CODICE MACCHINA in `details.codice`, mai sul testo: la stringa è per gli
/// umani e può cambiare, il codice è il contratto stabile con gestfyp
/// (`functions/paid_claim.js`, costante `CODICI`).
///
/// ── PERCHÉ I MESSAGGI SONO SCRITTI QUI E NON PRESI DAL SERVER ──────────────
///
/// Perché i testi di `paid_claim.js` sono scritti per chi legge un log, e
/// perché uno di essi non deve MAI essere ripetuto così com'è: vedi
/// [ActivationErrorCodes.noPaidClaim].
library;

import '../account_status/account_status.dart';
import '../app_mode/app_mode_errors.dart';

/// Codici che `claimPaidActivation` può mettere in `details.codice`.
/// Devono combaciare con `CODICI` in gestfyp `functions/paid_claim.js`.
abstract final class ActivationErrorCodes {
  /// Nessun diritto riscuotibile per questa identità.
  ///
  /// **DELIBERATAMENTE AMBIGUO, e non è una svista da correggere.** Il server
  /// usa lo stesso codice per due fatti diversi — «non ti sei mai iscritto» e
  /// «esiste un diritto su quell'email ma è intestato a un altro account» —
  /// perché separarli regalerebbe a chi prova indirizzi un modo per sapere
  /// quali sono iscritti. La distinzione resta nei log del server.
  ///
  /// Il client non deve ricostruirla, né suggerirla, né lasciarla intuire dal
  /// testo: il messaggio non nomina l'email, non dice «questo indirizzo non
  /// risulta» e non propone di cercare l'iscrizione altrove.
  static const String noPaidClaim = 'NO_PAID_CLAIM';

  /// Il diritto è dell'uid autenticato ma non riguarda la stagione in corso.
  ///
  /// Distinto da [noPaidClaim] e NON è un'incoerenza: per arrivare qui il
  /// diritto dev'essere già intestato a chi sta chiedendo, quindi si sta
  /// raccontando alla persona un fatto suo. Serve, perché è il caso in cui
  /// l'assistenza può fare qualcosa.
  static const String unsupportedSeason = 'UNSUPPORTED_SEASON';

  /// Il diritto è dell'uid ma il documento non è utilizzabile.
  static const String claimInvalid = 'CLAIM_INVALID';

  /// Il diritto è già stato consumato da un'ALTRA identità.
  static const String claimAlreadyRedeemed = 'CLAIM_ALREADY_REDEEMED';

  /// `config/season.currentSeasonId` mancante sul backend.
  static const String seasonNotConfigured = 'SEASON_NOT_CONFIGURED';

  /// `username`/`teamName` rifiutati dalla validazione server.
  static const String nameInvalid = 'NAME_INVALID';

  /// Account sospeso o bannato.
  ///
  /// Stesso valore di [kUserBlockedCode]: è lo stesso fatto, e il server lo
  /// emette dalla stessa costante condivisa (`userStatus.STATO_BLOCCO`).
  static const String userBlocked = kUserBlockedCode;
}

/// Estrae il codice macchina dal `details` di una `FirebaseFunctionsException`.
///
/// PURA (prende `Object?`, non l'eccezione) per restare testabile senza
/// inizializzare i plugin Firebase, come le sorelle appMode/moderazione/leghe.
String? activationErrorCode(Object? details) {
  if (details is! Map) return null;
  final codice = details['codice'] ?? details['reason'];
  return codice is String && codice.isNotEmpty ? codice : null;
}

/// Lunghezza massima di `username` e `teamName`.
///
/// Specchio dichiarato di `NOME_MAX` in `functions/paid_claim.js` e del limite
/// `userProfiloValido` delle rules. Scriverlo qui invece che nel testo del
/// messaggio è ciò che impedisce a validazione e messaggio di divergere.
const int kActivationNomeMaxCaratteri = 40;

/// Messaggi utente, uno per codice.
const Map<String, String> _messaggi = {
  // NON nomina l'email, NON dice «non risulta questo indirizzo», NON invita a
  // provarne un altro: sarebbero tre modi diversi di dire a chi sta tentando
  // indirizzi altrui se ha indovinato. Dice che con QUESTO account non c'è
  // nulla da attivare, e lascia due uscite oneste (cambia account, supporto).
  ActivationErrorCodes.noPaidClaim:
      'Con questo account non risulta nessuna iscrizione da attivare.',
  ActivationErrorCodes.unsupportedSeason:
      'La tua iscrizione non riguarda la stagione in corso.',
  ActivationErrorCodes.claimInvalid:
      'La tua iscrizione risulta incompleta. Scrivi al supporto: possiamo '
      'sistemarla noi.',
  ActivationErrorCodes.claimAlreadyRedeemed:
      'Questa iscrizione è già stata usata per attivare un altro account.',
  // Come per le leghe: il testo non nomina `config/season` né parla di
  // configurazione mancante. Sarebbe il messaggio di chi gestisce il sistema,
  // letto da chi voleva solo entrare.
  ActivationErrorCodes.seasonNotConfigured:
      'La stagione FantaYouPong non è ancora aperta. Riprova più tardi.',
  ActivationErrorCodes.nameInvalid:
      'Nome allenatore e nome squadra devono avere da 1 a '
      '$kActivationNomeMaxCaratteri caratteri.',
};

/// Tutti i codici noti al client, per le verifiche di copertura: nessuno deve
/// cadere nel messaggio generico. Cresce insieme a [ActivationErrorCodes].
const Set<String> kActivationErrorCodesNoti = {
  ActivationErrorCodes.noPaidClaim,
  ActivationErrorCodes.unsupportedSeason,
  ActivationErrorCodes.claimInvalid,
  ActivationErrorCodes.claimAlreadyRedeemed,
  ActivationErrorCodes.seasonNotConfigured,
  ActivationErrorCodes.nameInvalid,
  ActivationErrorCodes.userBlocked,
};

/// Traduce l'errore della callable di attivazione in un messaggio per il
/// giocatore.
///
/// L'ordine delle precedenze ricalca `leagueErrorMessage`: blocco personale,
/// poi modalità operativa, poi il motivo specifico, poi la rete.
String activationErrorMessage(String code, String? message, [Object? details]) {
  if (isUserBlockedDetails(details)) return kUserBlockedMessage;
  if (isAppModeBlockDetails(details)) return kAppModeBlockMessage;

  final codice = activationErrorCode(details);
  final noto = _messaggi[codice];
  if (noto != null) return noto;

  if (code == 'unauthenticated') {
    return 'Sessione scaduta. Accedi di nuovo e riprova.';
  }
  if (code == 'deadline-exceeded' || code == 'unavailable') {
    return 'Server non raggiungibile. Controlla la connessione e riprova.';
  }
  return message ?? 'Attivazione non riuscita. Riprova.';
}

/// Eccezione di dominio dell'attivazione: porta il codice macchina oltre al
/// testo, così la pagina può distinguere gli stati che hanno un'uscita (nomi
/// da correggere, account da cambiare) da quelli che chiedono solo di
/// riprovare.
class ActivationException implements Exception {
  final String? codice;
  final String messaggio;

  const ActivationException(this.messaggio, {this.codice});

  /// `true` se il rifiuto riguarda i nomi di gioco appena inviati: la pagina
  /// riapre il modulo con i valori scritti invece di ricominciare da capo.
  bool get nomiDaCorreggere => codice == ActivationErrorCodes.nameInvalid;

  /// `true` per gli esiti in cui riprovare la stessa richiesta non cambia
  /// niente: serve un altro account, o serve il supporto. La pagina mostra
  /// quelle uscite al posto del pulsante "Riprova".
  bool get senzaRitentativo =>
      codice == ActivationErrorCodes.noPaidClaim ||
      codice == ActivationErrorCodes.claimAlreadyRedeemed ||
      codice == ActivationErrorCodes.claimInvalid ||
      codice == ActivationErrorCodes.unsupportedSeason;

  @override
  String toString() => messaggio;
}
