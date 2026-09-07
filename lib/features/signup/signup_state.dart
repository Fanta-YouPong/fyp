import 'package:equatable/equatable.dart';

import '../../core/models/signup_errors.dart';

/// I passi dell'iscrizione, che sono anche le schermate.
enum PassoIscrizione {
  /// Campo email → `requestSignupCode`.
  email,

  /// Sei cifre → `verifySignupCode` → sessione.
  codice,

  /// La credenziale con cui si rientrerà: `updatePassword`.
  password,

  /// Password salvata: si attende che la guardia porti all'attivazione.
  conclusa,
}

/// Stato del flusso d'iscrizione. IMMUTABILE: ogni transizione è un
/// [copyWith], e la schermata è una funzione di questo oggetto.
class SignupState extends Equatable {
  const SignupState({
    this.passo = PassoIscrizione.email,
    this.email = '',
    this.inCorso = false,
    this.errore,
    this.codiceErrore,
    this.avviso,
    this.reinvioFra = 0,
    this.ripresa = false,
  });

  final PassoIscrizione passo;

  /// L'email con cui si è chiesto il codice. Vuota se il passo password è
  /// stato RIPRESO al riavvio: la sessione c'è, l'email in memoria no.
  final String email;

  /// Una richiesta è in volo: i pulsanti sono disabilitati. È ciò che rende
  /// un doppio tocco una richiesta sola.
  final bool inCorso;

  /// Messaggio d'errore per l'utente, oppure `null`.
  final String? errore;

  /// Codice macchina dell'ultimo errore ([SignupErrorCodes]), se noto.
  final String? codiceErrore;

  /// Messaggio informativo (l'esito generico della richiesta del codice).
  final String? avviso;

  /// Secondi che mancano al prossimo reinvio del codice; `0` = disponibile.
  final int reinvioFra;

  /// Il passo password è stato ripreso al riavvio: chi ha chiuso l'app fra
  /// il codice e la password ritrova questa schermata, senza email.
  final bool ripresa;

  bool get reinvioDisponibile => reinvioFra == 0 && !inCorso;

  /// Il codice scritto non serve più: scaduto, sbagliato troppe volte. La
  /// schermata mette in evidenza «Invia di nuovo».
  bool get serveNuovoCodice =>
      codiceErrore == SignupErrorCodes.codeInvalid ||
      codiceErrore == SignupErrorCodes.tooManyAttempts;

  /// La sessione non basta più per scegliere la password (accesso non
  /// recente, o sessione sparita): l'unica uscita è un nuovo codice.
  bool get serveNuovoAccesso =>
      codiceErrore == SignupErrorCodes.recentLoginRequired ||
      codiceErrore == SignupErrorCodes.noSession;

  /// [azzeraMessaggi] svuota errore, codice e avviso a meno che non vengano
  /// passati esplicitamente: è la forma di ogni nuova richiesta.
  SignupState copyWith({
    PassoIscrizione? passo,
    String? email,
    bool? inCorso,
    String? errore,
    String? codiceErrore,
    String? avviso,
    int? reinvioFra,
    bool? ripresa,
    bool azzeraMessaggi = false,
  }) => SignupState(
    passo: passo ?? this.passo,
    email: email ?? this.email,
    inCorso: inCorso ?? this.inCorso,
    errore: errore ?? (azzeraMessaggi ? null : this.errore),
    codiceErrore: codiceErrore ?? (azzeraMessaggi ? null : this.codiceErrore),
    avviso: avviso ?? (azzeraMessaggi ? null : this.avviso),
    reinvioFra: reinvioFra ?? this.reinvioFra,
    ripresa: ripresa ?? this.ripresa,
  );

  @override
  List<Object?> get props => [
    passo,
    email,
    inCorso,
    errore,
    codiceErrore,
    avviso,
    reinvioFra,
    ripresa,
  ];
}
