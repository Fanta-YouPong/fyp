import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/widgets.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../models/user_model.dart';

/// I requisiti di password applicati dai progetti Firebase, in UNA frase sola.
///
/// Sono una configurazione di console (`REQUIRE`, 8-64 caratteri, almeno una
/// maiuscola e almeno una cifra), quindi questo repository non può verificarli:
/// può però dirli in un posto solo, invece di ripeterli sotto il campo della
/// registrazione e dentro il messaggio d'errore, dove sono già andati a
/// divergere una volta — il campo prometteva «almeno 6 caratteri» mentre il
/// server ne pretendeva 8 con una maiuscola.
///
/// Il client NON li rivalida: la politica è del server e riscriverla qui come
/// espressione regolare significherebbe avere due regole che possono
/// smentirsi. Qui si dichiara l'attesa e si traduce il rifiuto.
const String kRequisitiPasswordTesto =
    'Almeno 8 caratteri, con una maiuscola e un numero.';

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

class AuthService implements PasswordResetSender {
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

  Future<UserCredential> registerWithEmailAndPassword({
    required String email,
    required String password,
    required String username,
    required String teamName,
    Uint8List? profileImage,
  }) async {
    // Serve a sapere, nel `catch`, se l'account Firebase è stato creato DA
    // QUESTA chiamata: solo in quel caso c'è una sessione nostra da annullare.
    UserCredential? userCredential;
    try {
      userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final uid = userCredential.user!.uid;
      String? imageUrl;

      if (profileImage != null) {
        imageUrl = await _uploadProfileImage(uid, profileImage);
      }

      // Salvataggio su Firestore (funzionerà perfettamente senza imageUrl)
      await _firestore.collection('users').doc(uid).set({
        'username': username,
        'email': email,
        'teamName': teamName,
        'hasSeenOnboarding': false, // garantisce che il campo esista sempre
        'createdAt': FieldValue.serverTimestamp(),
        'role': 'user',
        if (imageUrl != null) 'profileImageUrl': imageUrl,
      });

      // Invio email di verifica (non bloccante: un errore qui non deve far
      // fallire la registrazione già completata).
      try {
        await userCredential.user?.sendEmailVerification();
      } catch (_) {}

      return userCredential;
    } catch (e) {
      // REGISTRAZIONE A META': si annulla la sessione, non l'account.
      //
      // Fra la creazione dell'account e la scrittura di `users/{uid}` possono
      // fallire il caricamento della foto o la scrittura stessa. Lasciando la
      // sessione aperta resterebbe un utente AUTENTICATO SENZA PROFILO — che
      // per la guardia e' esattamente lo stato di chi ha pagato sul sito: si
      // vedrebbe proporre l'attivazione di un acquisto mai fatto, e sentirsi
      // rispondere che non ne risulta nessuno.
      //
      // Uscendo, la persona resta sulla schermata di registrazione (e' una
      // rotta di auth, quindi la guardia non la sposta) e legge l'errore vero.
      //
      // `_auth.signOut()` e NON `signOut()`: quello esegue la pulizia
      // pre-logout delle notifiche, che qui non ha niente da ripulire e
      // costerebbe fino a tre secondi in un percorso gia' fallito.
      //
      // L'account Firebase NON viene cancellato: sarebbe un'operazione a se',
      // che fallirebbe proprio nelle condizioni in cui siamo (rete assente) e
      // che questa correzione non ha il mandato di introdurre. Resta come
      // limite noto: chi ci incappa ritrovera' `email-already-in-use` al
      // secondo tentativo con lo stesso indirizzo.
      if (userCredential != null) {
        try {
          await _auth.signOut();
        } catch (_) {
          // Se anche l'uscita fallisce non c'e' altro da fare qui: l'errore
          // che conta e' quello della registrazione, ed e' quello che esce.
        }
      }
      throw _handleAuthException(e);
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
  /// ancora (registrazione interrotta a metà), e `update()` fallirebbe con
  /// `not-found` lasciando l'utente bloccato sull'onboarding.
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

  /// Invia il link per IMPOSTARE o reimpostare la password.
  ///
  /// ── SERVE A DUE PERSONE DIVERSE, E LO STESSO MECCANISMO LE COPRE ENTRAMBE ──
  ///
  /// Chi ha dimenticato la password, e chi non ne ha mai avuta una: chi ha
  /// pagato sul sito ha un account Firebase creato dal link via email, con
  /// l'indirizzo già verificato e NESSUNA credenziale spendibile qui. Per
  /// Firebase i due casi sono lo stesso: il ripristino agisce su un utente che
  /// esiste già e vi AGGIUNGE una password, senza creare un secondo account e
  /// senza cambiare l'UID — che è il punto, perché è su quell'UID che è
  /// intestato il pagamento.
  ///
  /// ── NON DICE MAI SE L'INDIRIZZO ESISTE ─────────────────────────────────────
  ///
  /// `user-not-found` viene assorbito e trattato come un successo. Non è
  /// indulgenza verso un errore: distinguere «ti ho scritto» da «questo
  /// indirizzo non esiste» trasforma questa schermata in un elenco
  /// interrogabile di chi è iscritto — e, siccome il sito vende prima che
  /// l'app esista, di chi ha pagato.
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

      // 1. Elimina fisicamente dallo Storage (se esiste)
      try {
        final ref = _storage
            .ref()
            .child('profile_images')
            .child('${user.uid}.jpg');
        await ref.delete();
      } catch (_) {
        // Ignoriamo l'errore se il file non esiste già (es. object-not-found)
      }

      // 2. Elimina il campo dal documento Firestore
      await _firestore.collection('users').doc(user.uid).update({
        'profileImageUrl': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw _handleAuthException(e);
    }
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
        case 'email-already-in-use':
          return 'Email già registrata.';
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
        // Senza il secondo codice la registrazione mostrava «Errore Firebase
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
