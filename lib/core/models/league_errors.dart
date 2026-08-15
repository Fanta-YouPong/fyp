/// Contratto d'errore delle leghe private, lato client.
///
/// Come per `APP_MODE_BLOCK` e `USER_BLOCKED`, la UI ragiona sul CODICE
/// MACCHINA in `details.codice`, mai sul testo: la stringa è per gli umani e
/// può cambiare, il codice è il contratto stabile con gestfyp.
///
/// `reason` è accettato come sinonimo di `codice` in lettura: i due nomi
/// convivono senza ambiguità (i valori sono disgiunti da quelli di appMode e
/// moderazione) e questo rende il client indifferente a quale dei due il
/// backend finisce per usare.
library;

import '../account_status/account_status.dart';
import '../app_mode/app_mode_errors.dart';

/// Codici che il backend può mettere in `details.codice` rifiutando
/// un'operazione di lega. Devono combaciare con gestfyp `functions/leagues.js`.
abstract final class LeagueErrorCodes {
  /// L'utente non ha un abbonamento valido: non può creare né entrare.
  static const String entitlementMissing = 'ENTITLEMENT_MISSING';

  /// L'utente è già in 5 leghe.
  static const String leagueLimitReached = 'LEAGUE_LIMIT_REACHED';

  /// La lega ha già 50 membri.
  static const String leagueFull = 'LEAGUE_FULL';

  /// L'utente è già dentro questa lega (non è un errore fatale: è un vicolo
  /// con uscita, la UI offre "Apri lega").
  static const String alreadyMember = 'ALREADY_MEMBER';

  /// Token inesistente o malformato.
  static const String inviteInvalid = 'INVITE_INVALID';

  /// Invito revocato da chi lo aveva generato.
  static const String inviteRevoked = 'INVITE_REVOKED';

  /// Invito scaduto o esaurito (slot di policy, non usato in V1).
  static const String inviteExpired = 'INVITE_EXPIRED';

  /// Lega archiviata, disattivata o non più esistente.
  static const String leagueUnavailable = 'LEAGUE_UNAVAILABLE';

  /// L'utente non è owner/admin della lega.
  static const String notAuthorized = 'NOT_AUTHORIZED';

  /// Nome lega rifiutato dalla validazione server.
  static const String nameInvalid = 'NAME_INVALID';

  /// Modalità non riconosciuta.
  static const String modeInvalid = 'MODE_INVALID';
}

/// Estrae il codice macchina dal `details` di una `FirebaseFunctionsException`.
///
/// PURA (prende `Object?`, non l'eccezione) per restare testabile senza
/// inizializzare i plugin Firebase, come le sorelle appMode/moderazione.
String? leagueErrorCode(Object? details) {
  if (details is! Map) return null;
  final codice = details['codice'] ?? details['reason'];
  return codice is String && codice.isNotEmpty ? codice : null;
}

/// Messaggi utente, uno per codice. Definiti lato client così non dipendono
/// dalle stringhe del server (che restano un fallback leggibile).
const Map<String, String> _messaggi = {
  LeagueErrorCodes.entitlementMissing:
      'Serve un abbonamento attivo per partecipare alle leghe private.',
  LeagueErrorCodes.leagueLimitReached: 'Non puoi entrare in altre leghe.',
  LeagueErrorCodes.leagueFull:
      'Questa lega è al completo: ha raggiunto i 50 membri.',
  LeagueErrorCodes.alreadyMember: 'Sei già in questa lega',
  LeagueErrorCodes.inviteInvalid:
      'Questo invito non è valido. Chiedi un nuovo link a chi ti ha invitato.',
  LeagueErrorCodes.inviteRevoked:
      'Questo invito è stato revocato. Chiedi un nuovo link a chi ti ha invitato.',
  LeagueErrorCodes.inviteExpired:
      'Questo invito è scaduto. Chiedi un nuovo link a chi ti ha invitato.',
  LeagueErrorCodes.leagueUnavailable: 'Questa lega non è più disponibile.',
  LeagueErrorCodes.notAuthorized: 'Non hai i permessi per questa operazione.',
  LeagueErrorCodes.nameInvalid:
      'Il nome della lega non è valido. Usa da 3 a 30 caratteri.',
  LeagueErrorCodes.modeInvalid: 'Modalità di lega non valida.',
};

/// Traduce l'errore di una callable di lega in un messaggio per il giocatore.
///
/// L'ordine delle precedenze ricalca `rosterSaveErrorMessage`: blocco
/// personale, poi modalità operativa, poi il motivo specifico, poi la rete.
String leagueErrorMessage(String code, String? message, [Object? details]) {
  if (isUserBlockedDetails(details)) return kUserBlockedMessage;
  if (isAppModeBlockDetails(details)) return kAppModeBlockMessage;

  final codice = leagueErrorCode(details);
  final noto = _messaggi[codice];
  if (noto != null) return noto;

  if (code == 'unauthenticated') {
    return 'Sessione scaduta. Accedi di nuovo e riprova.';
  }
  if (code == 'permission-denied') {
    return _messaggi[LeagueErrorCodes.notAuthorized]!;
  }
  if (code == 'not-found') {
    return _messaggi[LeagueErrorCodes.inviteInvalid]!;
  }
  if (code == 'deadline-exceeded' || code == 'unavailable') {
    return 'Server non raggiungibile. Controlla la connessione e riprova.';
  }
  return message ?? 'Operazione non riuscita. Riprova.';
}

/// Eccezione di dominio delle leghe: porta il codice macchina oltre al testo,
/// così la UI può distinguere gli stati recuperabili (già membro, limite
/// raggiunto) dagli errori generici senza confrontare stringhe.
class LeagueException implements Exception {
  final String? codice;
  final String messaggio;

  const LeagueException(this.messaggio, {this.codice});

  /// `true` per gli esiti che hanno un'uscita nella UI, non un semplice
  /// "riprova": la pagina di conferma mostra un'azione al posto dell'errore.
  bool get haUscita =>
      codice == LeagueErrorCodes.alreadyMember ||
      codice == LeagueErrorCodes.leagueLimitReached ||
      codice == LeagueErrorCodes.leagueFull ||
      codice == LeagueErrorCodes.entitlementMissing;

  @override
  String toString() => messaggio;
}
