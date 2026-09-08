/// Contratto d'errore dell'iscrizione con codice via email, lato client.
///
/// Come per l'attivazione e le leghe, la UI ragiona sul CODICE MACCHINA in
/// `details.codice`, mai sul testo: la stringa è per gli umani e può cambiare,
/// il codice è il contratto stabile con gestfyp (`requestSignupCode` e
/// `verifySignupCode`).
///
/// ── PERCHÉ I MESSAGGI SONO SCRITTI QUI E NON PRESI DAL SERVER ──────────────
///
/// Per la stessa ragione dell'attivazione: i testi del server sono scritti per
/// chi legge un log. E qui c'è una ragione in più — la richiesta del codice
/// risponde SEMPRE allo stesso modo, che l'email sia iscritta o no, e il testo
/// che lo dice deve stare in un posto solo ([kEsitoCodiceGenerico]).
library;

/// Codici che le due callable possono mettere in `details.codice`.
abstract final class SignupErrorCodes {
  /// `requestSignupCode`: l'indirizzo non è un'email (`invalid-argument`).
  ///
  /// Riguarda la FORMA, non l'esistenza: un indirizzo malformato non è un
  /// indizio su chi è iscritto, e dirlo è corretto.
  static const String emailInvalid = 'EMAIL_INVALID';

  /// Troppe richieste in poco tempo (`resource-exhausted`), da entrambe le
  /// callable.
  static const String rateLimited = 'RATE_LIMITED';

  /// `verifySignupCode`: codice sbagliato o scaduto (`failed-precondition`).
  ///
  /// DELIBERATAMENTE UNICO: il server non distingue «sbagliato» da «scaduto»
  /// né da «nessun codice richiesto per questa email», perché separarli
  /// direbbe a chi prova indirizzi se quell'email ha ricevuto un codice.
  static const String codeInvalid = 'CODE_INVALID';

  /// `verifySignupCode`: troppi tentativi con questo codice, blocco
  /// temporaneo (`failed-precondition`).
  static const String tooManyAttempts = 'TOO_MANY_ATTEMPTS';

  // ── Codici LOCALI, del passo password ─────────────────────────────────────
  //
  // Non arrivano da nessuna callable: li produce il client traducendo
  // Firebase Auth (`updatePassword`). Stanno qui per dare alla schermata un
  // codice da confrontare invece di un testo, e NON fanno parte di
  // [kSignupErrorCodesNoti], che censisce il contratto con il server.

  /// La password non rispetta la politica del progetto.
  static const String passwordWeak = 'PASSWORD_WEAK';

  /// Firebase pretende un accesso recente: succede a chi riapre l'app dopo
  /// aver ottenuto il token senza aver scelto la password. L'unica uscita è
  /// richiedere un nuovo codice.
  static const String recentLoginRequired = 'RECENT_LOGIN_REQUIRED';

  /// Nessun utente autenticato nel momento in cui si imposta la password.
  static const String noSession = 'NO_SESSION';
}

/// L'esito mostrato dopo la richiesta del codice, SEMPRE lo stesso.
///
/// Condizionale di proposito — «se l'email è iscritta» — perché la schermata
/// non deve poter rispondere alla domanda «questo indirizzo è iscritto?». Il
/// server collabora: risponde `{ok: true}` anche a un'email sconosciuta, con
/// la stessa latenza, e non manda niente.
const String kEsitoCodiceGenerico =
    'Se l\'email è iscritta riceverai un codice a 6 cifre. Controlla anche '
    'lo spam.';

/// Estrae il codice macchina dal `details` di una `FirebaseFunctionsException`.
///
/// PURA (prende `Object?`, non l'eccezione) per restare testabile senza
/// inizializzare i plugin Firebase, come le sorelle.
String? signupErrorCode(Object? details) {
  if (details is! Map) return null;
  final codice = details['codice'] ?? details['reason'];
  return codice is String && codice.isNotEmpty ? codice : null;
}

/// Messaggi utente, uno per codice.
const Map<String, String> _messaggi = {
  SignupErrorCodes.emailInvalid: 'Inserisci un\'email valida.',
  SignupErrorCodes.rateLimited:
      'Hai fatto troppe richieste. Aspetta qualche minuto e riprova.',
  // NON dice quale delle tre cose è successa (sbagliato, scaduto, mai
  // richiesto): la sola uscita onesta è la stessa in tutti i casi.
  SignupErrorCodes.codeInvalid:
      'Codice non valido o scaduto. Controlla le cifre oppure richiedi un '
      'nuovo codice.',
  SignupErrorCodes.tooManyAttempts:
      'Troppi tentativi sbagliati. Aspetta qualche minuto, poi richiedi un '
      'nuovo codice.',
};

/// Tutti i codici noti al client, per le verifiche di copertura: nessuno deve
/// cadere nel messaggio generico. Cresce insieme a [SignupErrorCodes].
const Set<String> kSignupErrorCodesNoti = {
  SignupErrorCodes.emailInvalid,
  SignupErrorCodes.rateLimited,
  SignupErrorCodes.codeInvalid,
  SignupErrorCodes.tooManyAttempts,
};

/// Traduce l'errore di una callable d'iscrizione in un messaggio per chi si
/// sta iscrivendo.
String signupErrorMessage(String code, String? message, [Object? details]) {
  final codice = signupErrorCode(details);
  final noto = _messaggi[codice];
  if (noto != null) return noto;

  // Il codice gRPC da solo, quando `details` non porta il codice macchina:
  // sono le due forme che il contratto prevede per questi errori.
  if (code == 'resource-exhausted') {
    return _messaggi[SignupErrorCodes.rateLimited]!;
  }
  if (code == 'invalid-argument') {
    return _messaggi[SignupErrorCodes.emailInvalid]!;
  }
  if (code == 'deadline-exceeded' || code == 'unavailable') {
    return 'Server non raggiungibile. Controlla la connessione e riprova.';
  }
  return message ?? 'Iscrizione non riuscita. Riprova.';
}

/// Eccezione di dominio dell'iscrizione: porta il codice macchina oltre al
/// testo, così la schermata può distinguere «richiedi un nuovo codice» da
/// «riprova fra un po'».
class SignupException implements Exception {
  final String? codice;
  final String messaggio;

  const SignupException(this.messaggio, {this.codice});

  /// `true` quando il codice scritto non serve più: scaduto, sbagliato troppe
  /// volte. La schermata mette in evidenza «Invia di nuovo».
  bool get serveNuovoCodice =>
      codice == SignupErrorCodes.codeInvalid ||
      codice == SignupErrorCodes.tooManyAttempts;

  @override
  String toString() => messaggio;
}
