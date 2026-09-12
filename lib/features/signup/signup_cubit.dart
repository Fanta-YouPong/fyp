import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/models/signup_errors.dart';
import '../../core/router/auth_notifier.dart';
import '../../core/services/auth_service.dart';
import '../../core/utils/validators.dart';
import 'signup_service.dart';
import 'signup_state.dart';

/// Il flusso d'iscrizione: email → codice → sessione → password.
///
/// ── COSA POSSIEDE ───────────────────────────────────────────────────────────
///
/// L'ordine delle operazioni e le due dichiarazioni al router. Le schermate
/// non chiamano nessun servizio: mandano qui i testi dei campi e disegnano lo
/// [SignupState] che ne esce.
///
/// ── IL DOPPIO TOCCO ─────────────────────────────────────────────────────────
///
/// Ogni azione comincia con `if (state.inCorso) return;`. È una regola sola,
/// in un posto solo, ed è ciò che garantisce che un doppio tocco su «Invia il
/// codice» produca UNA richiesta — e quindi UN codice, UN tentativo consumato.
///
/// ── L'ORDINE CON IL ROUTER ──────────────────────────────────────────────────
///
/// `iniziaImpostazionePassword()` viene chiamato PRIMA di `accediConToken`,
/// perché l'evento di autenticazione arriva subito dopo il token e la guardia
/// deve già sapere che quella sessione non ha una password. Se il token
/// fallisce, la dichiarazione si ritira: nessuna sessione, nessun contenimento.
class SignupCubit extends Cubit<SignupState> {
  SignupCubit({
    required SignupApi api,
    required PasswordSetupTracker tracker,
    Duration attesaReinvio = kAttesaReinvio,
  }) : _api = api,
       _tracker = tracker,
       _attesaReinvio = attesaReinvio,
       super(const SignupState());

  /// Distanza minima fra due invii del codice alla stessa email.
  ///
  /// Non è una difesa — quella è il rate limit del server — ma evita di
  /// mandare due codici a chi tocca due volte perché la posta tarda.
  static const Duration kAttesaReinvio = Duration(seconds: 60);

  final SignupApi _api;
  final PasswordSetupTracker _tracker;
  final Duration _attesaReinvio;
  Timer? _contoAllaRovescia;

  /// Il passo password RIPRESO al riavvio: la sessione esiste senza password.
  void riprendiDallaPassword() {
    _fermaContoAllaRovescia();
    emit(const SignupState(passo: PassoIscrizione.password, ripresa: true));
  }

  /* --- passo 1: l'email -------------------------------------------------- */

  Future<void> richiediCodice(String email) async {
    if (state.inCorso) return;
    final indirizzo = email.trim();
    if (indirizzo.isEmpty) {
      emit(state.copyWith(errore: 'Inserisci il tuo indirizzo email.'));
      return;
    }
    // Il FORMATO non è un indizio sull'esistenza: dirlo è corretto, e
    // risparmia una chiamata che il server rifiuterebbe comunque.
    if (!Validators.isValidEmail(indirizzo)) {
      emit(state.copyWith(errore: 'Inserisci un\'email valida.'));
      return;
    }
    emit(state.copyWith(inCorso: true, email: indirizzo, azzeraMessaggi: true));
    try {
      await _api.richiediCodice(indirizzo);
    } catch (e) {
      _fallimento(e);
      return;
    }
    // L'esito è SEMPRE lo stesso: la schermata del codice compare anche per
    // un'email che il server non conosce. Distinguere qui i due casi
    // renderebbe questa pagina un elenco interrogabile di chi è iscritto.
    emit(
      state.copyWith(
        passo: PassoIscrizione.codice,
        inCorso: false,
        avviso: kEsitoCodiceGenerico,
        azzeraMessaggi: true,
      ),
    );
    _avviaContoAllaRovescia();
  }

  /* --- passo 2: il codice ------------------------------------------------ */

  Future<void> reinviaCodice() async {
    if (state.passo != PassoIscrizione.codice) return;
    if (!state.reinvioDisponibile) return;
    emit(state.copyWith(inCorso: true, azzeraMessaggi: true));
    try {
      await _api.richiediCodice(state.email);
    } catch (e) {
      _fallimento(e);
      return;
    }
    emit(
      state.copyWith(
        inCorso: false,
        avviso: kEsitoCodiceGenerico,
        azzeraMessaggi: true,
      ),
    );
    _avviaContoAllaRovescia();
  }

  Future<void> verificaCodice(String codice) async {
    if (state.inCorso) return;
    final cifre = codice.trim();
    if (!kFormaCodice.hasMatch(cifre)) {
      emit(state.copyWith(errore: 'Inserisci le 6 cifre del codice.'));
      return;
    }
    emit(state.copyWith(inCorso: true, azzeraMessaggi: true));

    final String token;
    try {
      token = await _api.verificaCodice(email: state.email, code: cifre);
    } catch (e) {
      _fallimento(e);
      return;
    }

    // DICHIARATO PRIMA DEL TOKEN: l'evento di autenticazione arriva subito, e
    // la guardia deve già sapere che questa sessione non ha una password.
    _tracker.iniziaImpostazionePassword();
    try {
      await _api.accediConToken(token);
    } catch (e) {
      // Nessuna sessione è stata aperta: la dichiarazione si ritira, e la
      // prossima — un altro account, magari sano — non eredita niente.
      _tracker.concludiImpostazionePassword();
      _fallimento(e);
      return;
    }

    _fermaContoAllaRovescia();
    emit(
      state.copyWith(
        passo: PassoIscrizione.password,
        inCorso: false,
        reinvioFra: 0,
        azzeraMessaggi: true,
      ),
    );
  }

  /// Torna al campo email SENZA chiedere niente al server: il codice già
  /// inviato resta valido, e un nuovo invio parte solo da «Invia il codice».
  void cambiaEmail() {
    if (state.inCorso) return;
    if (state.passo != PassoIscrizione.codice) return;
    _fermaContoAllaRovescia();
    emit(SignupState(email: state.email));
  }

  /* --- passo 3: la password ---------------------------------------------- */

  Future<void> impostaPassword(String password, String conferma) async {
    if (state.inCorso) return;
    if (password.isEmpty || conferma.isEmpty) {
      emit(state.copyWith(errore: 'Compila password e conferma.'));
      return;
    }
    if (password != conferma) {
      emit(state.copyWith(errore: 'Le password non coincidono.'));
      return;
    }
    // I requisiti si controllano QUI, prima della rete. Il rifiuto del server
    // esiste ed e' l'autorita' vera, ma dice solo «non va bene»: farci
    // arrivare una password che sappiamo gia' inadeguata costa un giro di
    // rete per un messaggio che non spiega niente. L'elenco spuntabile sotto
    // il campo mostra la stessa lista, quindi l'utente sa cosa manca.
    if (!passwordRispettaRequisiti(password)) {
      emit(state.copyWith(errore: kRequisitiPasswordTesto));
      return;
    }
    emit(state.copyWith(inCorso: true, azzeraMessaggi: true));
    try {
      await _api.impostaPassword(password);
    } catch (e) {
      _fallimento(e);
      return;
    }
    // ORA la sessione ha una credenziale: il contenimento finisce, e la
    // guardia porta all'attivazione. Nessuna navigazione da qui.
    _tracker.concludiImpostazionePassword();
    emit(
      state.copyWith(
        passo: PassoIscrizione.conclusa,
        inCorso: false,
        azzeraMessaggi: true,
      ),
    );
  }

  /// Chiude la sessione senza password e ricomincia dall'email.
  ///
  /// È l'unica uscita quando Firebase pretende un accesso recente (chi ha
  /// riaperto l'app ore dopo il codice), e la porta per chi, al riavvio, si
  /// ritrova in un'iscrizione che non riconosce.
  Future<void> ricomincia() async {
    if (state.inCorso) return;
    emit(state.copyWith(inCorso: true, azzeraMessaggi: true));
    try {
      await _api.esci();
    } catch (_) {
      // L'uscita è best-effort: la fine della sessione, quando arriva, chiude
      // comunque il contenimento nel notifier.
    }
    // DOPO l'uscita, non prima: rilasciare il contenimento con la sessione
    // ancora aperta esporrebbe /attivazione per un istante.
    _tracker.concludiImpostazionePassword();
    _fermaContoAllaRovescia();
    emit(SignupState(email: state.email));
  }

  /* --- interno ----------------------------------------------------------- */

  /// Sei cifre, e nient'altro.
  static final RegExp kFormaCodice = RegExp(r'^\d{6}$');

  void _fallimento(Object e) {
    final messaggio = e is SignupException
        ? e.messaggio
        : 'Iscrizione non riuscita. Riprova.';
    emit(
      state.copyWith(
        inCorso: false,
        errore: messaggio,
        codiceErrore: e is SignupException ? e.codice : null,
        azzeraMessaggi: true,
      ),
    );
  }

  void _avviaContoAllaRovescia() {
    _fermaContoAllaRovescia();
    final secondi = _attesaReinvio.inSeconds;
    if (secondi <= 0) return;
    emit(state.copyWith(reinvioFra: secondi));
    _contoAllaRovescia = Timer.periodic(const Duration(seconds: 1), (timer) {
      final resto = state.reinvioFra - 1;
      if (resto <= 0) {
        timer.cancel();
        _contoAllaRovescia = null;
      }
      if (isClosed) return;
      emit(state.copyWith(reinvioFra: resto < 0 ? 0 : resto));
    });
  }

  void _fermaContoAllaRovescia() {
    _contoAllaRovescia?.cancel();
    _contoAllaRovescia = null;
  }

  @override
  Future<void> close() {
    _fermaContoAllaRovescia();
    return super.close();
  }
}
