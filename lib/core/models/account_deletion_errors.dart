/// Contratto d'errore della cancellazione account, lato client.
///
/// Come per le leghe e l'iscrizione, la UI ragiona sul CODICE MACCHINA in
/// `details.codice`, mai sul testo: la stringa è per gli umani e può cambiare,
/// il codice è il contratto stabile con gestfyp (`functions/account_deletion.js`).
library;

/// Codici che il backend mette in `details.codice`.
abstract final class AccountDeletionErrorCodes {
  /// L'accesso è più vecchio di 5 minuti: serve ridigitare la password.
  ///
  /// Non è un guasto: è la garanzia che chi cancella l'account sia chi ha la
  /// password, non chi ha trovato il telefono sbloccato.
  static const String reauthRequired = 'REAUTH_REQUIRED';

  /// L'utente autenticato non ha un documento su cui scrivere la richiesta.
  static const String userNotFound = 'USER_NOT_FOUND';

  /// I giorni di ripensamento sono finiti: non c'è più niente da annullare.
  static const String graceExpired = 'GRACE_EXPIRED';

  /// `saveRoster` / `saveLineup` rifiutati perché è in corso una richiesta di
  /// cancellazione.
  ///
  /// La risposta giusta in UI NON è «contatta l'assistenza»: è «annulla la
  /// cancellazione», che è un gesto che l'utente può fare da solo.
  static const String deletionPending = 'DELETION_PENDING';
}

/// Messaggi utente, uno per codice, definiti lato client.
///
/// NESSUNO nomina pagamenti, contributi o verbali (#56): la conservazione
/// delle attestazioni contabili è dichiarata sul sito, in `/elimina-account`
/// e in `/privacy`, e nell'app non si menziona.
const Map<String, String> _messaggi = {
  AccountDeletionErrorCodes.reauthRequired:
      'Per sicurezza inserisci di nuovo la password.',
  AccountDeletionErrorCodes.userNotFound:
      'Non riusciamo a trovare il tuo profilo. Riprova più tardi.',
  // Il testo dice che è FINITA, non che è andata male: chi legge deve capire
  // che l'account non c'è più e che non esiste un altro tentativo.
  AccountDeletionErrorCodes.graceExpired:
      'I giorni per cambiare idea sono finiti: questo account non si può più '
      'recuperare.',
  AccountDeletionErrorCodes.deletionPending:
      'Hai chiesto di eliminare l\'account, quindi il gioco è sospeso. Se '
      'cambi idea puoi annullare la richiesta dal profilo.',
};

/// Tutti i codici noti, per la verifica di copertura: nessuno deve cadere nel
/// messaggio generico.
const Set<String> kAccountDeletionErrorCodesNoti = {
  AccountDeletionErrorCodes.reauthRequired,
  AccountDeletionErrorCodes.userNotFound,
  AccountDeletionErrorCodes.graceExpired,
  AccountDeletionErrorCodes.deletionPending,
};

/// Estrae il codice macchina dal `details` di una `FirebaseFunctionsException`.
///
/// PURA (prende `Object?`, non l'eccezione) per restare testabile senza
/// inizializzare i plugin Firebase, come le sorelle leghe/iscrizione.
String? accountDeletionErrorCode(Object? details) {
  if (details is! Map) return null;
  final codice = details['codice'] ?? details['reason'];
  return codice is String && codice.isNotEmpty ? codice : null;
}

/// Traduce l'errore di una callable di cancellazione in un messaggio.
String accountDeletionErrorMessage(
  String code,
  String? message, [
  Object? details,
]) {
  final noto = _messaggi[accountDeletionErrorCode(details)];
  if (noto != null) return noto;

  if (code == 'unauthenticated') {
    return 'Sessione scaduta. Accedi di nuovo e riprova.';
  }
  if (code == 'deadline-exceeded' || code == 'unavailable') {
    return 'Server non raggiungibile. Controlla la connessione e riprova.';
  }
  return message ?? 'Operazione non riuscita. Riprova.';
}

/// Eccezione di dominio: porta il codice macchina oltre al testo.
class AccountDeletionException implements Exception {
  const AccountDeletionException(this.messaggio, {this.codice});

  final String? codice;
  final String messaggio;

  /// `true` quando ridigitare la password è ciò che serve, non un ritentativo.
  bool get serveLaPassword =>
      codice == AccountDeletionErrorCodes.reauthRequired;

  @override
  String toString() => messaggio;
}
