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
import 'league_model.dart';

/// Codici che il backend può mettere in `details.codice` rifiutando
/// un'operazione di lega. Devono combaciare con gestfyp `functions/leagues.js`.
abstract final class LeagueErrorCodes {
  /// L'utente non ha un'iscrizione valida: non può creare né entrare.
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

  /// Troppe chiamate nella finestra di frequenza, per uid.
  ///
  /// Non e' un rifiuto di merito: la stessa operazione fra qualche minuto
  /// riesce. Il backend lo applica a `createLeague`, `createLeagueInvite`,
  /// `joinLeague` e `setLeagueLogo` (gestfyp `functions/rate_limit.js`).
  ///
  /// L'app NON deve ritentare da sola dopo questo codice: su un limite di
  /// frequenza ogni tentativo in piu' lo rende solo piu' severo.
  static const String rateLimited = 'RATE_LIMITED';

  // --- Codici AGGIUNTIVI del backend ---------------------------------------
  //
  // Non erano nel contratto iniziale: l'implementazione di gestfyp li ha
  // introdotti per casi che il contratto lasciava indefiniti e che, senza un
  // codice, sarebbero arrivati come `internal` — indistinguibili da un guasto
  // vero. Sono additivi: nessuno dei codici sopra cambia significato.
  //
  // Tradurli qui non è pedanteria. Senza, il client ripeterebbe la stringa
  // del server: un testo scritto per un log, non per chi lo legge.

  /// L'utente non fa (più) parte della lega.
  static const String notMember = 'NOT_MEMBER';

  /// Il fondatore non può uscire dalla propria lega.
  static const String ownerCannotLeave = 'OWNER_CANNOT_LEAVE';

  /// Il fondatore non può essere rimosso.
  static const String ownerCannotBeRemoved = 'OWNER_CANNOT_BE_REMOVED';

  /// Rimozione a competizione avviata: comportamento non ancora definito.
  static const String removalUndefinedAfterStart =
      'REMOVAL_UNDEFINED_AFTER_START';

  /// `clientRequestId` assente o malformato.
  static const String requestIdInvalid = 'REQUEST_ID_INVALID';

  /// La modalità non si cambia dopo l'avvio della competizione.
  static const String modeLockedAfterStart = 'MODE_LOCKED_AFTER_START';

  /// Transizione di stato non ammessa.
  static const String statusTransitionInvalid = 'STATUS_TRANSITION_INVALID';

  /// Caricamento dello stemma non ancora disponibile.
  static const String logoUploadUnavailable = 'LOGO_UPLOAD_UNAVAILABLE';

  /// La stagione corrente non è configurata sul backend.
  ///
  /// Il server rifiuta la creazione invece di indovinare una stagione: il
  /// campo si scrive una volta sola alla nascita della lega, e una lega
  /// associata all'annata sbagliata resta sbagliata per sempre. Per il
  /// giocatore è un'attesa; per i dati sarebbe stato un danno permanente.
  static const String seasonNotConfigured = 'SEASON_NOT_CONFIGURED';

  // --- Codici delle DECISIONI DI PRODOTTO chiuse ---------------------------
  //
  // Tre rifiuti nuovi, tutti additivi: nessuno dei codici sopra cambia
  // significato. Un client che non li conoscesse mostrerebbe il `message` del
  // server — un testo scritto per un log — invece di una frase che si legge.

  /// La competizione e' partita: la lega non accetta piu' partecipanti.
  ///
  /// Il calendario e' congelato sugli uid presenti all'avvio: farne entrare
  /// uno in piu' significherebbe riscrivere il girone a partite gia' giocate.
  /// Il controllo del server e' su `competitionStartedAt`, non sulla
  /// modalita': le leghe `points` non lo valorizzano mai e non lo incontrano.
  static const String joinClosedAfterStart = 'JOIN_CLOSED_AFTER_START';

  /// Il proprietario ha provato a cedere la lega a se stesso.
  static const String transferToSelf = 'TRANSFER_TO_SELF';

  /// La lega e' stata SCIOLTA: da li' non si esce, non si viene tolti e non
  /// si cede niente. E' definitivo — lo scioglimento ha gia' restituito i
  /// posti nel limite di cinque leghe.
  static const String leagueDissolved = 'LEAGUE_DISSOLVED';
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
      'Serve un\'iscrizione attiva per partecipare alle leghe private.',
  LeagueErrorCodes.leagueLimitReached: 'Non puoi entrare in altre leghe.',
  LeagueErrorCodes.leagueFull:
      'Questa lega è al completo: ha raggiunto i 50 membri.',
  LeagueErrorCodes.alreadyMember: 'Sei già in questa lega',
  LeagueErrorCodes.inviteInvalid:
      'Questo invito non è valido. Chiedi un nuovo codice a chi ti ha invitato.',
  LeagueErrorCodes.inviteRevoked:
      'Questo invito è stato revocato. Chiedi un nuovo codice a chi ti ha invitato.',
  LeagueErrorCodes.inviteExpired:
      'Questo invito è scaduto. Chiedi un nuovo codice a chi ti ha invitato.',
  LeagueErrorCodes.leagueUnavailable: 'Questa lega non è più disponibile.',
  LeagueErrorCodes.notAuthorized: 'Non hai i permessi per questa operazione.',
  // I due numeri arrivano da [LeagueRules], che e' lo specchio dichiarato di
  // `NOME_MIN`/`NOME_MAX` del server: scriverli a mano qui era il modo in cui
  // il messaggio e la validazione sono rimasti a dire 30 mentre il server
  // accettava 40.
  LeagueErrorCodes.nameInvalid:
      'Il nome della lega non è valido. Usa da '
      '${LeagueRules.nomeMinCaratteri} a ${LeagueRules.nomeMaxCaratteri} '
      'caratteri.',
  LeagueErrorCodes.modeInvalid: 'Modalità di lega non valida.',

  // STESSO TESTO di `SignupErrorCodes.rateLimited`: e' lo stesso codice, dallo
  // stesso meccanismo, e due frasi diverse per la stessa cosa insegnerebbero
  // all'utente che sono due cose diverse. Dice di aspettare e NON invita a
  // ritentare subito.
  LeagueErrorCodes.rateLimited:
      'Hai fatto troppe richieste. Aspetta qualche minuto e riprova.',

  // Codici aggiuntivi del backend.
  LeagueErrorCodes.notMember: 'Non fai parte di questa lega.',
  LeagueErrorCodes.ownerCannotLeave:
      'Sei il fondatore: non puoi uscire dalla lega che hai creato.',
  LeagueErrorCodes.ownerCannotBeRemoved:
      'Il fondatore della lega non può essere rimosso.',
  LeagueErrorCodes.removalUndefinedAfterStart:
      'La competizione è iniziata: i membri non si possono più rimuovere.',
  // Il testo NON dice «identificativo non valido»: è vero e non aiuta
  // nessuno. Chi legge deve solo sapere che riprovare ha senso.
  LeagueErrorCodes.requestIdInvalid: 'Richiesta non valida. Riprova.',
  LeagueErrorCodes.modeLockedAfterStart:
      'La competizione è iniziata: la modalità non si può più cambiare.',
  LeagueErrorCodes.statusTransitionInvalid:
      'Questo cambiamento di stato non è consentito per la lega.',
  LeagueErrorCodes.logoUploadUnavailable:
      'Il caricamento dello stemma non è ancora disponibile.',
  // Il testo NON nomina `config/season` né parla di configurazione mancante:
  // sarebbe il messaggio d'errore di chi gestisce il sistema, letto da chi
  // voleva solo creare una lega con gli amici. Dice cosa succede e cosa fare.
  LeagueErrorCodes.seasonNotConfigured:
      'La stagione FantaYouPong non è ancora aperta. Riprova più tardi.',

  // Il testo NON parla di «calendario congelato»: e' vero, e' il motivo, e non
  // e' quello che chi ha ricevuto un invito ha bisogno di sapere. Dice cosa e'
  // successo e perche' non si puo' rimediare con un altro codice.
  LeagueErrorCodes.joinClosedAfterStart:
      'La competizione di questa lega è già iniziata: non accetta più nuovi '
      'membri.',
  LeagueErrorCodes.transferToSelf: 'La lega è già tua.',
  LeagueErrorCodes.leagueDissolved:
      "Questa lega è stata sciolta da chi l'aveva creata.",
};

/// Tutti i codici noti al client, per le verifiche di copertura: nessuno deve
/// cadere nel messaggio generico. Cresce insieme a [LeagueErrorCodes].
const Set<String> kLeagueErrorCodesNoti = {
  LeagueErrorCodes.entitlementMissing,
  LeagueErrorCodes.leagueLimitReached,
  LeagueErrorCodes.leagueFull,
  LeagueErrorCodes.alreadyMember,
  LeagueErrorCodes.inviteInvalid,
  LeagueErrorCodes.inviteRevoked,
  LeagueErrorCodes.inviteExpired,
  LeagueErrorCodes.leagueUnavailable,
  LeagueErrorCodes.notAuthorized,
  LeagueErrorCodes.nameInvalid,
  LeagueErrorCodes.modeInvalid,
  LeagueErrorCodes.rateLimited,
  LeagueErrorCodes.notMember,
  LeagueErrorCodes.ownerCannotLeave,
  LeagueErrorCodes.ownerCannotBeRemoved,
  LeagueErrorCodes.removalUndefinedAfterStart,
  LeagueErrorCodes.requestIdInvalid,
  LeagueErrorCodes.modeLockedAfterStart,
  LeagueErrorCodes.statusTransitionInvalid,
  LeagueErrorCodes.logoUploadUnavailable,
  LeagueErrorCodes.seasonNotConfigured,
  LeagueErrorCodes.joinClosedAfterStart,
  LeagueErrorCodes.transferToSelf,
  LeagueErrorCodes.leagueDissolved,
};

/// `true` quando riprovare ADESSO non puo' funzionare.
///
/// Due codici, per due motivi opposti che portano allo stesso comportamento:
///
///   USER_BLOCKED    l'account e' sospeso o bannato. Riprovare non
///                   funzionera' mai, e un pulsante «Riprova» promette una
///                   via d'uscita che non esiste;
///   RATE_LIMITED    la stessa operazione riuscira' fra qualche minuto, ma
///                   ogni tentativo dentro la finestra allarga la finestra.
///                   Qui il pulsante non e' inutile: e' dannoso.
///
/// USER_BLOCKED non e' in [LeagueErrorCodes] di proposito: la sua unica
/// definizione vive in `account_status.dart` come `kUserBlockedCode`, perche'
/// non e' un codice delle leghe — e' lo stato dell'account, e lo stesso codice
/// rifiuta rosa, formazione e pronostici. Duplicarlo qui avrebbe creato due
/// verita' da tenere allineate a mano.
bool ritentareNonAiutaOra(String? codice) =>
    codice == kUserBlockedCode || codice == LeagueErrorCodes.rateLimited;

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
