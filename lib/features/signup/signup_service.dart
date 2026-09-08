import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/constants/backend.dart';
import '../../core/models/signup_errors.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/sessione_sentinella.dart';

/// Il contratto minimo di cui il flusso d'iscrizione ha bisogno.
///
/// Tenerlo separato dall'implementazione permette di provare cubit e
/// schermate senza Firebase inizializzato, nello stesso stile di
/// `PaidActivationApi` e `PasswordResetSender`.
abstract interface class SignupApi {
  /// `requestSignupCode({email})`. Risponde sempre allo stesso modo: che
  /// l'email sia iscritta o no, il client non lo sa e non deve saperlo.
  Future<void> richiediCodice(String email);

  /// `verifySignupCode({email, code})` → token di accesso.
  Future<String> verificaCodice({required String email, required String code});

  /// `signInWithCustomToken(token)`: apre la sessione dell'identità che il
  /// server ha riconosciuto dal codice.
  Future<void> accediConToken(String token);

  /// `updatePassword` sull'utente autenticato: la credenziale con cui si
  /// accederà le volte successive.
  Future<void> impostaPassword(String password);

  /// Chiude la sessione aperta dal token quando la password non si può più
  /// scegliere (accesso non recente) o quando chi riapre l'app non riconosce
  /// l'iscrizione in corso. Nessuna pulizia pre-logout: quella sessione non ha
  /// registrato niente da ripulire.
  Future<void> esci();
}

/// UNICA porta d'accesso all'iscrizione con codice via email.
///
/// ── COSA NON FA ─────────────────────────────────────────────────────────────
///
/// Non crea account: `createUserWithEmailAndPassword` non compare qui né
/// altrove nel client. L'identità la stabilisce il server, che accetta il
/// codice solo per un'email che risulta iscritta e verificata sul sito, e la
/// consegna come token firmato. Questo servizio trasporta due richieste e
/// traduce gli esiti.
///
/// ── PERCHÉ IL CUSTOM TOKEN STA QUI E NON IN `AuthService` ───────────────────
///
/// Perché `signInWithCustomToken` è l'unico modo in cui questo client entra
/// senza password, e deve esserci UN posto solo che lo fa: una prova legge il
/// sorgente e verifica che non ne esistano altri.
class SignupService implements SignupApi {
  SignupService({FirebaseFunctions? functions, FirebaseAuth? auth})
    : _functions =
          functions ?? FirebaseFunctions.instanceFor(region: kFunctionsRegion),
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFunctions _functions;
  final FirebaseAuth _auth;

  /// Nomi delle callable in gestfyp (`functions/index.js`).
  static const String callableRichiesta = 'requestSignupCode';
  static const String callableVerifica = 'verifySignupCode';

  /// Timeout esplicito, come per attivazione, leghe e mercato: senza, un
  /// backend irraggiungibile lascia la UI in attesa fino a ~70s.
  static const Duration callableTimeout = Duration(seconds: 20);

  @override
  Future<void> richiediCodice(String email) async {
    await _chiama(callableRichiesta, {'email': email});
  }

  @override
  Future<String> verificaCodice({
    required String email,
    required String code,
  }) async {
    final risposta = await _chiama(callableVerifica, {
      'email': email,
      'code': code,
    });
    final token = risposta['token'];
    if (token is! String || token.isEmpty) {
      // Una risposta riuscita senza token non è prevista dal contratto: si
      // tratta come un guasto, non si indovina.
      throw const SignupException('Iscrizione non riuscita. Riprova.');
    }
    return token;
  }

  /// Le due callable sono NON autenticate: non passano dalla sentinella di
  /// sessione — chi si iscrive non ha ancora una sessione da cui essere
  /// scaduto — e non ne registrano l'esito.
  Future<Map<String, dynamic>> _chiama(
    String nome,
    Map<String, dynamic> payload,
  ) async {
    try {
      final res = await _functions
          .httpsCallable(
            nome,
            options: HttpsCallableOptions(timeout: callableTimeout),
          )
          .call<Map<String, dynamic>>(payload);
      return Map<String, dynamic>.from(res.data);
    } on FirebaseFunctionsException catch (e) {
      throw SignupException(
        signupErrorMessage(e.code, e.message, e.details),
        codice: signupErrorCode(e.details),
      );
    }
  }

  @override
  Future<void> accediConToken(String token) async {
    try {
      await _auth.signInWithCustomToken(token);
      // Sessione NUOVA: un avviso di sessione scaduta rimasto da prima non
      // descrive più niente.
      SessioneSentinella.istanza.reimposta();
    } on FirebaseAuthException catch (e) {
      throw SignupException(_traduciAuth(e));
    }
  }

  @override
  Future<void> impostaPassword(String password) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const SignupException(
        'Sessione non trovata. Ricomincia l\'iscrizione.',
        codice: SignupErrorCodes.noSession,
      );
    }
    try {
      await user.updatePassword(password);
    } on FirebaseAuthException catch (e) {
      throw SignupException(_traduciAuth(e), codice: _codiceAuth(e));
    }
  }

  @override
  Future<void> esci() => _auth.signOut();

  static String? _codiceAuth(FirebaseAuthException e) => switch (e.code) {
    'weak-password' ||
    'password-does-not-meet-requirements' => SignupErrorCodes.passwordWeak,
    'requires-recent-login' => SignupErrorCodes.recentLoginRequired,
    _ => null,
  };

  static String _traduciAuth(FirebaseAuthException e) => switch (e.code) {
    // Stessa costante del campo: se cambia la politica, cambiano insieme.
    'weak-password' ||
    'password-does-not-meet-requirements' => kRequisitiPasswordTesto,
    'requires-recent-login' =>
      'Per scegliere la password serve un accesso recente: esci e richiedi '
          'un nuovo codice.',
    'network-request-failed' => 'Assenza di connessione internet.',
    'invalid-custom-token' ||
    'custom-token-mismatch' => 'Iscrizione non riuscita. Riprova.',
    _ => 'Iscrizione non riuscita. Riprova.',
  };
}
