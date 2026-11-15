import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/widgets.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../models/user_model.dart';

/// UN requisito della password: come si chiama e come si verifica.
///
/// Esiste perché la frase sotto il campo e le spunte che l'utente vede mentre
/// digita devono essere la stessa cosa. Tenerle separate significa che prima o
/// poi divergono — è già successo una volta fra il campo, che prometteva
/// «almeno 6 caratteri», e il server, che ne pretendeva 8 con una maiuscola.
class RequisitoPassword {
  const RequisitoPassword(this.etichetta, this._verifica);

  /// Come si legge nell'elenco: un sostantivo, non una frase.
  final String etichetta;
  final bool Function(String password) _verifica;

  bool soddisfattoDa(String password) => _verifica(password);
}

/// Lunghezza minima. Il massimo (64) è del server e non si mostra: nessuno
/// sbaglia per eccesso.
const int kPasswordLunghezzaMinima = 8;

final RegExp _kMaiuscola = RegExp(r'[A-Z]');
final RegExp _kCifra = RegExp(r'[0-9]');

/// «Speciale» = tutto ciò che non è lettera latina né cifra, spazio compreso.
/// Elencare i simboli ammessi vorrebbe dire rifiutare quelli dimenticati.
final RegExp _kSpeciale = RegExp(r'[^A-Za-z0-9]');

/// I requisiti della password, in UN elenco solo.
///
/// ── COSA APPLICA IL SERVER, E COSA IN PIÙ APPLICA IL CLIENT ─────────────────
///
/// La politica del progetto Firebase è configurazione di console (`REQUIRE`,
/// 8-64 caratteri, almeno una maiuscola e almeno una cifra) e questo
/// repository non la può leggere. Il carattere speciale è una scelta del
/// titolare ed è applicata QUI: il client è quindi più severo del server, mai
/// più permissivo — ogni password che passa di qui il server la accetta.
/// La direzione conta: il contrario sarebbe una promessa che il server
/// smentisce davanti all'utente.
///
/// Se un giorno la console venisse allineata, questo elenco resta valido senza
/// modifiche. Se invece la console diventasse più severa di qui, se ne
/// accorgerebbe `signup_service.dart`, che traduce
/// `password-does-not-meet-requirements` proprio con questa frase.
final List<RequisitoPassword> kRequisitiPassword = [
  RequisitoPassword(
    'Almeno $kPasswordLunghezzaMinima caratteri',
    (p) => p.length >= kPasswordLunghezzaMinima,
  ),
  RequisitoPassword('Una lettera maiuscola', _kMaiuscola.hasMatch),
  RequisitoPassword('Un numero', _kCifra.hasMatch),
  RequisitoPassword('Un carattere speciale', _kSpeciale.hasMatch),
];

/// `true` se la password soddisfa tutti i requisiti.
bool passwordRispettaRequisiti(String password) =>
    kRequisitiPassword.every((r) => r.soddisfattoDa(password));

/// Gli stessi requisiti in UNA frase sola: è ciò che si mostra quando non c'è
/// spazio per l'elenco, e ciò con cui si traduce il rifiuto del server.
///
/// Scritta a mano, perché una frase composta a pezzi si legge male in
/// italiano. A tenerla onesta ci pensa una prova: `auth_service_test.dart`
/// verifica che nomini ogni requisito dell'elenco.
final String kRequisitiPasswordTesto =
    'Almeno $kPasswordLunghezzaMinima caratteri, con una maiuscola, '
    'un numero e un carattere speciale.';

/// Il contratto minimo di cui la pagina «imposta la password» ha bisogno.
///
/// Esiste per poterla provare senza Firebase inizializzato — [AuthService] ne
/// costruisce tre istanze nei campi — nello stesso stile di `AppReadiness`,
/// `PrefetchReader` e `PaidActivationApi`. La schermata che non deve MAI
/// rivelare se un indirizzo è registrato è anche quella che va verificata con
/// una prova, non a vista.
abstract interface class PasswordResetSender {
  Future<void> sendPasswordResetEmail(String email);
}

/// Il contratto minimo per caricare la foto profilo da una schermata
/// provabile senza Firebase: l'attivazione la chiede come passo facoltativo.
abstract interface class ProfileImageUploader {
  Future<void> updateProfileImage(Uint8List imageBytes);
}

class AuthService implements PasswordResetSender, ProfileImageUploader {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final FirebaseStorage _storage = FirebaseStorage.instance;

  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  /// Hook eseguito PRIMA del signOut, mentre l'utente è ancora autenticato
  /// (serve alle scritture protette dalle regole, es. disattivazione del device
  /// notifiche). Impostato una volta all'avvio (main.dart). Best-effort: né un
  /// suo errore né una sua attesa infinita devono impedire il logout.
  Future<void> Function(String uid)? onBeforeSignOut;

  /// Tetto all'attesa della pulizia pre-logout.
  ///
  /// Non basta il try/catch: una scrittura Firestore non si risolve finché il
  /// server non la conferma, quindi con la sessione scaduta o il dispositivo
  /// offline la Future resta PENDENTE e il logout non avviene mai. Osservato
  /// su device il 2026-07-26 con `INVALID_REFRESH_TOKEN`: il comando Logout
  /// non reagiva affatto. Il try/catch intercetta gli errori, non i blocchi.
  static const kTimeoutPuliziaPreLogout = Duration(seconds: 3);

  /// Esegue la pulizia pre-logout in modo davvero best-effort: assorbe sia gli
  /// errori sia l'attesa oltre [timeout]. Estratta da [signOut] perché quel
  /// metodo dipende da `FirebaseAuth.instance` e non sarebbe testabile.
  @visibleForTesting
  static Future<void> eseguiPuliziaPreLogout(
    Future<void> Function(String uid) hook,
    String uid, {
    Duration timeout = kTimeoutPuliziaPreLogout,
  }) async {
    try {
      await hook(uid).timeout(timeout);
    } on TimeoutException {
      debugPrint('FYP: pulizia pre-logout troppo lenta (ignorata), esco');
    } catch (e) {
      debugPrint('FYP: pulizia pre-logout fallita (ignorata): $e');
    }
  }

  Future<String> _uploadProfileImage(String uid, Uint8List imageBytes) async {
    try {
      final ref = _storage.ref().child('profile_images').child('$uid.jpg');
      // Timeout difensivo: senza, un fallimento di rete/CORS lascia l'SDK a
      // ritentare l'upload per minuti, bloccando la UI sullo spinner.
      await ref
          .putData(imageBytes, SettableMetadata(contentType: 'image/jpeg'))
          .timeout(const Duration(seconds: 30));
      return await ref.getDownloadURL().timeout(const Duration(seconds: 15));
    } catch (e) {
      throw Exception('Errore caricamento immagine: $e');
    }
  }

  Future<UserCredential> signInWithEmailAndPassword(
    String email,
    String password,
  ) async {
    try {
      return await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
    } catch (e) {
      throw _handleAuthException(e);
    }
  }

  Future<void> signOut() async {
    // Ordine (requisito notifiche): tenta la pulizia pre-logout mentre siamo
    // ancora autenticati, registra l'eventuale errore, ma completa COMUNQUE il
    // logout. Un fallimento della scrittura del device (offline/permessi) non
    // deve lasciare l'utente bloccato nell'app.
    final uid = _auth.currentUser?.uid;
    final hook = onBeforeSignOut;
    if (uid != null && hook != null) {
      await eseguiPuliziaPreLogout(hook, uid);
    }
    await _auth.signOut();
  }

  /// Stato di verifica dell'email (regolamento §5.1). In beta la verifica
  /// NON è bloccante: la UI mostra solo un promemoria con reinvio.
  bool get isEmailVerified => _auth.currentUser?.emailVerified ?? true;

  /// Reinvia l'email di verifica all'utente corrente.
  Future<void> sendEmailVerification() async {
    try {
      await _auth.currentUser?.sendEmailVerification();
    } catch (e) {
      throw _handleAuthException(e);
    }
  }

  /// Ricarica l'utente da Firebase Auth e ritorna lo stato di verifica
  /// aggiornato (il flag è cache-ato nel token locale finché non si fa
  /// reload: senza, il banner resterebbe visibile anche a verifica fatta).
  Future<bool> reloadEmailVerified() async {
    final user = _auth.currentUser;
    if (user == null) return true;
    try {
      await user.reload();
    } catch (_) {
      // Offline/errore transitorio: si mantiene lo stato corrente.
    }
    return _auth.currentUser?.emailVerified ?? true;
  }

  /// Marca l'onboarding come visto sul profilo utente.
  ///
  /// `set(merge: true)` e non `update()`: il documento utente può non esistere
  /// ancora (attivazione appena conclusa, lettura indietro), e `update()`
  /// fallirebbe con `not-found` lasciando l'utente bloccato sull'onboarding.
  ///
  /// Aggiorna solo la persistenza: il notifier del router va aggiornato a
  /// parte e in modo sincrono, altrimenti il redirect rivaluta la rotta
  /// prima che lo stream Firestore abbia propagato il flag e rimanda
  /// l'utente su /onboarding.
  Future<void> markOnboardingSeen() async {
    final user = _auth.currentUser;
    if (user == null) return;
    await _firestore.collection('users').doc(user.uid).set({
      'hasSeenOnboarding': true,
    }, SetOptions(merge: true));
  }

  /// Invia il link per reimpostare la password.
  ///
  /// ── A CHI SERVE ────────────────────────────────────────────────────────────
  ///
  /// A chi la password l'ha dimenticata. Chi non ne ha mai avuta una passa
  /// dall'iscrizione con il codice via email (`lib/features/signup/`), non da
  /// qui: quel flusso verifica il possesso della casella PRIMA di aprire la
  /// sessione, e questo link non lo fa.
  ///
  /// ── NON DICE MAI SE L'INDIRIZZO ESISTE ─────────────────────────────────────
  ///
  /// `user-not-found` viene assorbito e trattato come un successo. Non è
  /// indulgenza verso un errore: distinguere «ti ho scritto» da «questo
  /// indirizzo non esiste» trasforma questa schermata in un elenco
  /// interrogabile di chi è iscritto.
  ///
  /// La protezione contro l'enumerazione è attiva sui progetti Firebase, e
  /// quindi Firebase quell'errore non lo solleva nemmeno più: questa riga vale
  /// per il giorno in cui qualcuno la disattivasse, o per un progetto nuovo
  /// configurato in fretta. Una difesa che dipende da un interruttore altrove
  /// non è una difesa.
  ///
  /// Gli altri errori NON vengono assorbiti — formato non valido, rete assente,
  /// troppi tentativi — perché nessuno di essi dice se un account esiste, e
  /// nasconderli lascerebbe la persona davanti a una schermata che finge di
  /// aver funzionato.
  @override
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found') return;
      throw _handleAuthException(e);
    } catch (e) {
      throw _handleAuthException(e);
    }
  }

  // 2. Solo eliminazione fisica (da chiamare a popup chiuso)
  Future<void> deleteAccount() async {
    try {
      final user = _auth.currentUser;
      if (user != null) {
        await user.delete();
      }
    } catch (e) {
      throw _handleAuthException(e);
    }
  }

  // 1. Solo verifica della password
  Future<void> reauthenticate(String password) async {
    try {
      final user = _auth.currentUser;
      if (user == null || user.email == null) {
        throw Exception("Utente non valido.");
      }

      AuthCredential credential = EmailAuthProvider.credential(
        email: user.email!,
        password: password,
      );
      await user.reauthenticateWithCredential(credential);
    } catch (e) {
      throw _handleAuthException(e);
    }
  }

  /// Cambia la password dell'utente autenticato.
  ///
  /// Richiede la password ATTUALE e non solo quella nuova: Firebase esige una
  /// riautenticazione recente per le operazioni sensibili, e senza si
  /// otterrebbe `requires-recent-login` a metà operazione. Ma soprattutto è
  /// ciò che impedisce a chi trova un telefono sbloccato di sostituire la
  /// password senza conoscerla.
  ///
  /// Esisteva solo l'invio della mail di ripristino: funziona, ma obbliga a
  /// uscire dall'app e ad avere accesso alla casella — proprio ciò che manca
  /// quando si vuole cambiare una password perché la si crede compromessa.
  Future<void> updatePassword({
    required String passwordAttuale,
    required String nuovaPassword,
  }) async {
    await reauthenticate(passwordAttuale);
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception("Utente non autenticato.");
      await user.updatePassword(nuovaPassword);
    } catch (e) {
      throw _handleAuthException(e);
    }
  }

  @override
  Future<void> updateProfileImage(Uint8List imageBytes) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception("Utente non autenticato.");

      // 1. Upload e sovrascrittura su Firebase Storage
      final imageUrl = await _uploadProfileImage(user.uid, imageBytes);

      // 2. Aggiornamento reattivo su Firestore
      await _firestore.collection('users').doc(user.uid).update({
        'profileImageUrl': imageUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw _handleAuthException(e);
    }
  }

  Future<void> deleteProfileImage() async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception("Utente non autenticato.");

      await eliminaFotoDaStorageEProfilo(
        _storage.ref().child('profile_images').child('${user.uid}.jpg'),
        _firestore.collection('users').doc(user.uid),
      );
    } catch (e) {
      throw _handleAuthException(e);
    }
  }

  @visibleForTesting
  static Future<void> eliminaFotoDaStorageEProfilo(
    Reference ref,
    DocumentReference<Map<String, dynamic>> profilo,
  ) async {
    try {
      await ref.delete();
    } on FirebaseException catch (error) {
      if (error.code != 'object-not-found') rethrow;
    }
    await profilo.update({
      'profileImageUrl': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<UserModel?> getUserProfile() {
    final user = _auth.currentUser;
    if (user == null) return Stream.value(null);

    // Trasformazione pura: nessun side-effect (es. signOut) dentro .map().
    // Il caso "doc mancante" è gestito a livello di UI (mostra stato vuoto + Esci);
    // se l'utente Auth viene eliminato, authStateChanges porta automaticamente al Login.
    return _firestore
        .collection('users')
        .doc(user.uid)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.exists ? UserModel.fromFirestore(snapshot) : null,
        );
  }

  String _handleAuthException(dynamic e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-credential':
        case 'user-not-found':
        case 'wrong-password':
          return 'Credenziali non valide o utente inesistente.';
        case 'invalid-email':
          return 'Formato email non valido.';
        case 'network-request-failed':
          return 'Assenza di connessione internet.';
        // I DUE codici della password rifiutata, e il motivo per cui sono due.
        //
        // `weak-password` è quello storico, che Firebase emette quando vale
        // solo il minimo di 6 caratteri. `password-does-not-meet-requirements`
        // è quello che arriva quando sul progetto è attiva una POLITICA di
        // password, ed è il caso di FantaYouPong: entrambi i progetti
        // pretendono 8-64 caratteri con almeno una maiuscola e una cifra.
        //
        // Senza il secondo codice si mostrava «Errore Firebase
        // (password-does-not-meet-requirements): ...» — cioè il ramo
        // `default`, con dentro il nome dell'errore — a chi aveva solo scelto
        // una password troppo semplice. Il testo dice ORA la regola vera, la
        // stessa scritta sotto il campo: se cambia la politica, cambiano
        // insieme (`kRequisitiPasswordTesto`).
        case 'weak-password':
        case 'password-does-not-meet-requirements':
          return kRequisitiPasswordTesto;
        case 'requires-recent-login':
          return 'Per motivi di sicurezza, questa operazione richiede un login recente. Esci, rientra e riprova.';
        // Finivano nel ramo default, e l'utente leggeva il codice e il testo
        // inglese di Firebase (#50). `too-many-requests` e' il piu' frequente:
        // arriva dopo alcune password sbagliate di fila.
        case 'too-many-requests':
          return 'Troppi tentativi ravvicinati. Attendi qualche minuto e riprova.';
        case 'user-disabled':
          return 'Questo account è disattivato. Per informazioni contatta l\'assistenza.';
        case 'operation-not-allowed':
          return 'Accesso non disponibile in questo momento. Riprova più tardi.';
        default:
          return 'Errore Firebase (${e.code}): ${e.message}';
      }
    }
    return 'Errore imprevisto. Riprova.';
  }
}

/// Espone una singola istanza condivisa di [AuthService] all'albero dei widget,
/// nello stesso stile di [AuthScope] (nessun singleton globale mutabile).
class AuthServiceScope extends InheritedWidget {
  const AuthServiceScope({
    super.key,
    required this.service,
    required super.child,
  });

  final AuthService service;

  static AuthService of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<AuthServiceScope>();
    assert(scope != null, 'AuthServiceScope non trovato nel widget tree');
    return scope!.service;
  }

  @override
  bool updateShouldNotify(AuthServiceScope oldWidget) =>
      service != oldWidget.service;
}
