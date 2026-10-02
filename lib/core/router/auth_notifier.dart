import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'password_setup_store.dart';

/// Contratto minimo di cui la schermata di avvio ha bisogno per sapere quando
/// smettere di attendere. Tenerlo separato da [AuthNotifier] permette al gate
/// di essere testato senza toccare Firebase.
abstract interface class AppReadiness implements Listenable {
  bool get initialized;
  Future<void> retryResolution();
}

/// Stato del profilo di gioco `users/{uid}`, per la guardia del router.
///
/// ── PERCHE' NON BASTA UN BOOLEANO ───────────────────────────────────────────
///
/// Prima qui c'era `Future<bool>`: «l'onboarding e' stato visto?». Quel
/// booleano collassava DUE fatti diversi in un solo `false`:
///
///   documento assente        l'utente e' autenticato ma non ha un profilo di
///                            gioco — e' chi ha pagato sul sito e non si e'
///                            ancora attivato;
///   documento presente,      l'utente ha un profilo e deve solo vedere la
///   flag non ancora visto    schermata di benvenuto (`OnboardingPage`, una
///                            pagina sola).
///
/// Il router li mandava entrambi su `/onboarding`. Per il secondo e' giusto;
/// per il primo era un vicolo cieco SENZA USCITA: `markOnboardingSeen()` fa un
/// `set(merge: true)` che su un documento inesistente e' una CREATE, e le
/// rules la rifiutano (serve `role == 'user'` e un profilo valido). L'utente
/// riceveva `permission-denied` e restava su `/onboarding` per sempre, perche'
/// la guardia ce lo riportava.
///
/// Distinguere i tre stati e' quindi il presupposto dell'attivazione a
/// pagamento, ma corregge un difetto che esisteva gia' da solo.
enum StatoProfilo {
  /// `users/{uid}` non esiste. Autenticato senza profilo: destinazione
  /// `/attivazione`.
  assente,

  /// Il documento esiste ma `hasSeenOnboarding` non e' `true`.
  daOnboarding,

  /// Documento presente e onboarding gia' visto.
  pronto,

  /// Il documento esiste ma l'iscrizione NON e' attiva: destinazione
  /// `/attivazione` (fyp#121).
  ///
  /// Decisione del titolare del 24/09/2026: solo chi ha completato
  /// l'iscrizione entra nell'app. E' il profilo precedente all'iscrizione, o
  /// quello con l'iscrizione revocata o rimborsata. Il server (gestfyp#275)
  /// rifiuta gia' rosa, formazione e pronostici con ENTITLEMENT_MISSING:
  /// senza questo stato l'utente entrava in home e scopriva il blocco solo al
  /// primo salvataggio.
  nonIscritto,
}

/// `true` solo se il profilo porta `entitlement.status == "active"`.
///
/// E' lo STESSO predicato del server (`iscrizioneAttiva` in gestfyp
/// `functions/entitlement.js`), e fail-closed come quello: entitlement
/// assente, `revoked`, `refunded`, `expired` o malformato non valgono.
bool iscrizioneAttiva(Map<String, dynamic>? dati) {
  final entitlement = dati?['entitlement'];
  return entitlement is Map && entitlement['status'] == 'active';
}

/// Classifica il documento `users/{uid}` per la guardia del router.
///
/// Pura, per essere provata senza Firestore. Gli admin (`role == 'admin'`)
/// non passano dal controllo dell'iscrizione: non vengono deviati.
StatoProfilo statoProfiloDaDocumento({
  required bool esiste,
  required Map<String, dynamic>? dati,
}) {
  if (!esiste) return StatoProfilo.assente;
  if (dati?['role'] != 'admin' && !iscrizioneAttiva(dati)) {
    return StatoProfilo.nonIscritto;
  }
  return dati?['hasSeenOnboarding'] == true
      ? StatoProfilo.pronto
      : StatoProfilo.daOnboarding;
}

/// Legge lo stato del profilo dell'utente indicato.
typedef ProfileStateReader = Future<StatoProfilo> Function(String uid);

/// Legge dal token se l'utente corrente ha un ruolo amministrativo.
///
/// Iniettabile come [ProfileStateReader] e per lo stesso motivo: il notifier
/// non deve conoscere i tipi di Firebase. Con `forza` il token viene riletto
/// dal server invece che dalla cache.
typedef AdminClaimReader = Future<bool> Function({required bool forza});

/// Le due dichiarazioni con cui il flusso d'iscrizione racconta al router
/// dove si trova. Interfaccia a sé perché il cubit dell'iscrizione non deve
/// conoscere [AuthNotifier]: gli basta poter dire «sto per aprire una
/// sessione senza password» e «ora la password c'è».
abstract interface class PasswordSetupTracker {
  /// Sta per essere aperta una sessione (custom token) che non ha ancora una
  /// password: da chiamare PRIMA di `signInWithCustomToken`, perché l'evento
  /// di autenticazione arriva subito e la guardia deve già sapere.
  void iniziaImpostazionePassword();

  /// La password esiste, oppure la sessione non si è mai aperta: il
  /// contenimento sull'iscrizione finisce qui.
  void concludiImpostazionePassword();
}

/// Stream degli uid dell'utente autenticato.
///
/// Condiviso fra i pezzi del bootstrap che devono partire appena l'utente è
/// noto, così girano in parallelo invece che in fila.
Stream<String?> firebaseUidStream() =>
    FirebaseAuth.instance.authStateChanges().map((user) => user?.uid);

/// Il [ProfileStateReader] di produzione. [firestore] è iniettabile solo per
/// provare la lettura reale del documento contro un Firestore finto.
@visibleForTesting
Future<StatoProfilo> firestoreProfileState(
  String uid, {
  FirebaseFirestore? firestore,
}) async {
  final doc = await (firestore ?? FirebaseFirestore.instance)
      .collection('users')
      .doc(uid)
      .get();
  // L'ESISTENZA del documento e il flag sono due domande separate, e vanno
  // lette come tali: `doc.data()?['hasSeenOnboarding']` su un documento
  // assente vale `null`, indistinguibile da un flag mai scritto.
  return statoProfiloDaDocumento(esiste: doc.exists, dati: doc.data());
}

Future<bool> _firebaseAdminClaim({required bool forza}) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return false;
  final claims = (await user.getIdTokenResult(forza)).claims;
  return claims != null &&
      (claims['adminRole'] != null || claims['admin'] == true);
}

/// Sorgente di verità reattiva per lo stato di autenticazione e per il flag
/// di onboarding. Viene usata da [GoRouter] come `refreshListenable`: ogni
/// `notifyListeners()` ri-valuta il `redirect`.
///
/// Sostituisce il vecchio `AuthGate` (StreamBuilder) e l'ascolto imperativo
/// dell'onboarding che stava dentro `MainShell`.
///
/// Le sorgenti esterne sono tutte iniettabili: in produzione arrivano da
/// Firebase, nei test da funzioni normali. Il notifier non conosce i tipi di
/// Firebase, solo un uid e due booleani.
class AuthNotifier extends ChangeNotifier
    implements AppReadiness, PasswordSetupTracker {
  AuthNotifier({
    Stream<String?>? uidStream,
    ProfileStateReader? readProfileState,
    AdminClaimReader? readAdminClaim,
    PasswordSetupStore? passwordSetupStore,
    Duration profileTimeout = const Duration(seconds: 4),
    List<Duration>? atteseRitentativoProfilo,
  }) : _readProfileState = readProfileState ?? firestoreProfileState,
       _readAdminClaim = readAdminClaim ?? _firebaseAdminClaim,
       _passwordSetup =
           passwordSetupStore ?? const SharedPrefsPasswordSetupStore(),
       _profileTimeout = profileTimeout,
       _attese = atteseRitentativoProfilo ?? kAtteseRitentativoProfilo {
    _sub = (uidStream ?? firebaseUidStream()).listen(_onUidChanged);
  }

  final ProfileStateReader _readProfileState;
  final AdminClaimReader _readAdminClaim;
  final PasswordSetupStore _passwordSetup;
  final Duration _profileTimeout;

  /// Scala delle attese fra un tentativo e il successivo. Iniettabile
  /// perche' le prove possano esercitare la POLITICA in millisecondi
  /// invece che in secondi: il comportamento e' lo stesso, l'attesa no.
  final List<Duration> _attese;
  late final StreamSubscription<String?> _sub;

  String? _uid;
  // null = ancora SCONOSCIUTO (profilo non caricato, timeout o errore di rete).
  //
  // Lo stato sconosciuto NON e' lo stato "assente", ed e' la distinzione che
  // tiene in piedi tutto il resto: un timeout di Firestore non deve spedire
  // un utente sano nella schermata di attivazione. Finche' e' `null`, sia
  // `needsOnboarding` sia `profiloAssente` valgono `false` — cioe' la guardia
  // non blocca nessuno, esattamente come faceva prima.
  StatoProfilo? _profilo;
  // false finché non arriva il primo evento di autenticazione: evita il
  // flash di /login all'avvio a freddo per un utente già autenticato.
  bool _initialized = false;
  // Claim admin dal token: serve SOLO al bypass manutenzione (un admin può
  // usare l'app in manutenzione se il documento lo consente). Fail-safe false.
  bool _isAdmin = false;
  // Il primo evento è l'unico che risolve ANCHE il profilo prima di
  // notificare: vedi _onUidChanged.
  bool _resolvedFirstEvent = false;

  String? get uid => _uid;
  bool get isLoggedIn => _uid != null;
  @override
  bool get initialized => _initialized;

  /// `true` se il token porta un ruolo amministrativo (`adminRole` o legacy
  /// `admin`). Non concede privilegi di scrittura (quelli sono server-side):
  /// abilita solo il bypass della schermata di manutenzione.
  bool get isAdmin => _isAdmin;

  /// Stato del profilo, `null` finché non è noto.
  StatoProfilo? get statoProfilo => _profilo;

  /// `true` solo quando sappiamo con certezza che l'utente NON ha ancora visto
  /// l'onboarding. In caso di stato sconosciuto restituiamo `false`, così non
  /// blocchiamo mai l'utente fuori dall'app (degradazione gradevole, coerente
  /// con il comportamento precedente).
  bool get needsOnboarding => _profilo == StatoProfilo.daOnboarding;

  /// `true` solo quando sappiamo con certezza che `users/{uid}` NON esiste.
  ///
  /// Fail-open come [needsOnboarding], e per una ragione più forte: uno stato
  /// sconosciuto trattato come "assente" manderebbe su `/attivazione` un
  /// utente con profilo e rosa solo perché Firestore ha risposto tardi.
  bool get profiloAssente => _profilo == StatoProfilo.assente;

  /// `true` solo quando sappiamo con certezza che il profilo esiste ma
  /// l'iscrizione non e' attiva (fyp#121). Fail-open come [profiloAssente]:
  /// uno stato ignoto non devia nessuno, e le scritture restano comunque
  /// rifiutate dal server.
  bool get iscrizioneNonAttiva => _profilo == StatoProfilo.nonIscritto;

  /// LA PASSWORD È ANCORA DA SCEGLIERE, ed è uno stato a sé.
  ///
  /// ── DA DOVE VIENE ───────────────────────────────────────────────────────
  ///
  /// L'iscrizione entra con un token: `verifySignupCode` riconosce l'email
  /// dal codice e `signInWithCustomToken` apre la sessione. In quell'istante
  /// `authStateChanges` emette l'uid — e la persona non ha ancora una
  /// password, cioè non ha niente con cui rientrare la prossima volta.
  ///
  /// ── PERCHÉ NON BASTAVA «PROFILO ASSENTE» ────────────────────────────────
  ///
  /// Perché la guardia, davanti a un utente autenticato senza `users/{uid}`,
  /// manda a `/attivazione`: giusto per chi ha già una password, sbagliato
  /// per chi deve ancora sceglierla. La password va scelta PRIMA di uscire
  /// dal flusso d'iscrizione, altrimenti chi chiude l'app a metà resta con
  /// un account in cui non può più entrare se non dal ripristino password.
  ///
  /// Quindi è un terzo stato, ortogonale al profilo, e la guardia lo tratta
  /// come CONTENIMENTO sull'iscrizione: lì si resta, da ogni altra rotta ci
  /// si torna, finché la password non c'è.
  ///
  /// Due sorgenti, e servono entrambe:
  ///
  ///   dichiarato   dal flusso d'iscrizione, PRIMA del custom token — nessun
  ///                ritardo distingue «la sta scegliendo» da «non l'ha mai
  ///                scelta», ma chi apre la sessione lo sa e lo dice;
  ///   letto        dal marcatore DUREVOLE ([PasswordSetupStore]) a ogni
  ///                evento di autenticazione — è il caso di chi ha chiuso
  ///                l'app fra il token e la password e la riapre.
  ///
  /// La seconda sorgente leggeva `user.providerData`, e rispondeva sempre «la
  /// password c'è»: Firebase elenca il provider `password` anche per un
  /// account creato dall'Admin SDK senza password, cioè per TUTTI gli account
  /// di questo progetto. Vedi [PasswordSetupStore] per la storia intera.
  bool get passwordDaImpostare => _passwordDaImpostare;
  bool _passwordDaImpostare = false;

  @override
  void iniziaImpostazionePassword() {
    if (_passwordDaImpostare) return;
    _passwordDaImpostare = true;
    // Nessuna scrittura qui: prima del custom token l'uid non esiste, e un
    // marcatore che non sa a chi si riferisce conterrebbe il prossimo che si
    // autentica. Lo scrive `_onUidChanged` appena la sessione ha un nome.
    notifyListeners();
  }

  @override
  void concludiImpostazionePassword() {
    if (!_passwordDaImpostare) return;
    _passwordDaImpostare = false;
    // Best-effort, e in questa direzione si può: se la cancellazione fallisce
    // la persona viene ricontenuta una volta di troppo sulla schermata della
    // password, non lasciata fuori senza credenziali.
    unawaited(_dimenticaMarcatore());
    notifyListeners();
  }

  Future<void> _ricordaMarcatore(String uid) async {
    try {
      await _passwordSetup.segna(uid);
    } catch (_) {
      // Un `shared_preferences` che non risponde non deve far fallire
      // l'iscrizione: resta il contenimento in memoria, come prima.
    }
  }

  Future<void> _dimenticaMarcatore() async {
    try {
      await _passwordSetup.pulisci();
    } catch (_) {
      // Idem: il contenimento in memoria è già finito.
    }
  }

  /// Rilegge dal marcatore durevole se manca la password.
  ///
  /// Un guasto NON forza niente: fail-open come il profilo. Uno stato
  /// dichiarato dal flusso non viene contraddetto da una lettura — la lettura
  /// può precedere il token, e direbbe «ha la password» di un utente che non
  /// c'è ancora.
  ///
  /// Quando invece è il flusso a dichiararlo, questa è anche l'occasione in
  /// cui il marcatore si scrive: è il primo istante in cui la sessione ha un
  /// uid da registrare.
  Future<void> _leggiPasswordMancante(String uid) async {
    if (_passwordDaImpostare) {
      await _ricordaMarcatore(uid);
      return;
    }
    bool inSospeso;
    try {
      inSospeso = await _passwordSetup.inSospesoPer(uid);
    } catch (_) {
      return;
    }
    // L'utente potrebbe essere cambiato durante l'await: ignoriamo dati stale.
    if (_uid != uid || _passwordDaImpostare) return;
    if (!inSospeso) return;
    _passwordDaImpostare = true;
    if (_resolvedFirstEvent) _notifica();
  }

  Future<void> _onUidChanged(String? uid) async {
    _uid = uid;

    // Un ritentativo in attesa riguarda l'utente PRECEDENTE: si annulla
    // qui, non quando scade. Il budget riparte pieno per la nuova
    // identita', altrimenti chi rientra dopo una rete andata male si
    // troverebbe i tentativi gia' consumati da qualcun altro.
    _annullaRitentativoProfilo();
    _tentativiProfilo = 0;

    if (uid == null) {
      // LA FINE DELLA SESSIONE CHIUDE IL CONTENIMENTO, e solo lei.
      //
      // Non ogni evento di autenticazione: l'evento che APRE la sessione e'
      // proprio `signInWithCustomToken`, cioe' il momento in cui il
      // contenimento deve COMINCIARE — azzerarlo li' lo annullerebbe un
      // istante dopo che l'iscrizione lo ha dichiarato.
      //
      // Qui invece siamo al logout: chi esce dall'iscrizione a meta' torna al
      // login senza password, e la prossima sessione — un altro account,
      // magari sano — non deve ereditare il contenimento.
      _passwordDaImpostare = false;
      _profilo = null;
      _isAdmin = false;
      _initialized = true;
      _resolvedFirstEvent = true;
      notifyListeners();
      return;
    }

    // Il PRIMO evento (avvio a freddo) risolve anche il profilo prima di
    // notificare. Notificando subito, `needsOnboarding` sarebbe ancora false
    // e il redirect manderebbe l'utente in /home; poi l'arrivo del flag lo
    // strapperebbe verso /onboarding — una doppia navigazione visibile.
    //
    // Dal secondo evento in poi (login a app già avviata) notifichiamo subito:
    // le pagine di auth devono lasciare il posto all'app senza attendere
    // Firestore.
    final isFirstEvent = !_resolvedFirstEvent;

    if (!isFirstEvent) {
      _profilo = null;
      _isAdmin = false;
      _initialized = true;
      notifyListeners();
    }

    // Claim admin dal token (per il bypass manutenzione): fail-safe a false.
    // Non fa parte dell'attesa del primo evento: il redirect non ne ha
    // bisogno per scegliere la rotta, e bloccarci qui allungherebbe l'avvio.
    unawaited(_leggiClaimAdmin(uid, forza: false));

    // La password mancante invece SI attende insieme al profilo: e' una
    // lettura locale, immediata, e la guardia ne ha bisogno per scegliere la
    // rotta — senza, un'iscrizione interrotta partirebbe verso /attivazione
    // e verrebbe strappata all'iscrizione un istante dopo.
    await Future.wait([_leggiPasswordMancante(uid), _caricaProfilo(uid)]);

    if (isFirstEvent) {
      _resolvedFirstEvent = true;
      _initialized = true;
      notifyListeners();
    }
  }

  /// Carica lo stato del profilo. Se fallisce o scade il tempo restiamo in
  /// "sconosciuto" — cioe' ne' onboarding ne' attivazione forzati — per non
  /// bloccare l'accesso a chi ha un profilo perfettamente valido.
  ///
  /// Un guasto NON diventa MAI [StatoProfilo.assente]: si ritenta.
  Future<void> _caricaProfilo(String uid) async {
    try {
      final stato = await _readProfileState(uid).timeout(_profileTimeout);
      // L'utente potrebbe essere cambiato durante l'await: ignoriamo dati stale.
      if (_uid != uid) return;
      _annullaRitentativoProfilo();
      _tentativiProfilo = 0;
      _profilo = stato;
      if (_resolvedFirstEvent) _notifica();
    } catch (_) {
      // Stato SCONOSCIUTO. Non si forza nessuna destinazione — un guasto di
      // rete non e' la prova che un profilo non esista — ma non ci si ferma
      // qui: si riprova.
      if (_uid != uid) return;
      _programmaRitentativoProfilo(uid);
    }
  }

  /* --- ri-risoluzione automatica del profilo ----------------------------- */

  /// Attese fra un tentativo e il successivo.
  ///
  /// ── PERCHE' ESISTONO ────────────────────────────────────────────────────
  ///
  /// Perche' senza, uno SCONOSCIUTO era DEFINITIVO. La lettura del profilo ha
  /// un tetto di pochi secondi — serve a non trattenere l'avvio — e alla prima
  /// connessione Firestore, su rete lenta, quel tetto scade davvero: osservato
  /// due volte contro la beta REALE, ad app fredda. L'eccezione veniva
  /// assorbita, `_profilo` restava `null`, e niente lo rileggeva piu'.
  ///
  /// Per chi ha un profilo il danno era sopportabile: entrava in home e gli
  /// stream la riempivano. Per chi ha PAGATO no: «autenticato senza profilo»
  /// e' lo stato che porta a `/attivazione`, e restando sconosciuto quella
  /// schermata non arrivava mai. Restava fermo su una home che diceva «Nessun
  /// profilo utente trovato», senza uscita se non riavviare — e al riavvio,
  /// con la connessione di nuovo fredda, di nuovo lo stesso.
  ///
  /// ── PERCHE' UNA SCALA CRESCENTE, E PERCHE' FINITA ───────────────────────
  ///
  /// Crescente perche' il caso tipico e' una connessione fredda che si scalda:
  /// il primo ritentativo quasi sempre basta, e martellare una rete assente
  /// consuma batteria senza cambiare niente. Finita perche' un ciclo senza
  /// fine sarebbe l'altro modo di sbagliare: chi resta offline deve poter
  /// stare in uno stato stabile, non in un'attesa perpetua.
  ///
  /// Circa 30 secondi in tutto: abbastanza perche' una rete lenta si riprenda,
  /// poco abbastanza da non lasciare timer vivi a lungo.
  static const List<Duration> kAtteseRitentativoProfilo = [
    Duration(seconds: 1),
    Duration(seconds: 2),
    Duration(seconds: 4),
    Duration(seconds: 8),
    Duration(seconds: 15),
  ];

  int _tentativiProfilo = 0;
  Timer? _ritentativoProfilo;
  bool _smaltito = false;

  /// `true` finche' un ritentativo e' in attesa. Distingue «sconosciuto, e ci
  /// stiamo lavorando» da «sconosciuto, e basta».
  bool get ritentativoProfiloInCorso => _ritentativoProfilo != null;

  void _programmaRitentativoProfilo(String uid) {
    _annullaRitentativoProfilo();
    // Budget esaurito: si resta SCONOSCIUTO, che e' fail-open e stabile.
    if (_tentativiProfilo >= _attese.length) return;

    final attesa = _attese[_tentativiProfilo];
    _tentativiProfilo++;
    _ritentativoProfilo = Timer(attesa, () {
      _ritentativoProfilo = null;
      // Tre condizioni, e servono tutte e tre: il notifier puo' essere stato
      // smaltito, l'utente puo' essere cambiato (logout, o un altro account) e
      // il profilo puo' essere gia' stato risolto per altra via.
      if (_smaltito || _uid != uid || _profilo != null) return;
      unawaited(_caricaProfilo(uid));
    });
  }

  void _annullaRitentativoProfilo() {
    _ritentativoProfilo?.cancel();
    _ritentativoProfilo = null;
  }

  /// `notifyListeners()` che tace dopo lo smaltimento.
  ///
  /// Un ritentativo puo' concludersi quando il notifier e' gia' stato
  /// smaltito — succede se l'app si chiude con una lettura in volo — e
  /// `ChangeNotifier` in quel caso solleva un errore.
  void _notifica() {
    if (_smaltito) return;
    notifyListeners();
  }

  Future<void> _leggiClaimAdmin(String uid, {required bool forza}) async {
    try {
      final admin = await _readAdminClaim(forza: forza);
      // L'utente potrebbe essere cambiato durante l'await: ignoriamo dati stale.
      if (_uid != uid) return;
      if (admin == _isAdmin) return;
      _isAdmin = admin;
      notifyListeners();
    } catch (_) {
      // Fail-safe: nessun privilegio (non blocca nulla lato giocatore).
    }
  }

  /// Rilegge la claim admin dal token FORZANDO il refresh: da chiamare al
  /// ritorno da background, così un cambio di privilegi si riflette.
  Future<void> refreshClaimAdmin() async {
    final uid = _uid;
    if (uid != null) await _leggiClaimAdmin(uid, forza: true);
  }

  /// Rilancia la risoluzione dello stato iniziale dopo un errore di avvio.
  ///
  /// Se l'utente è noto ritenta la lettura del profilo; se non lo è, sblocca
  /// comunque il gate lasciando che il redirect porti al login.
  @override
  Future<void> retryResolution() async {
    final uid = _uid;
    // Un tentativo CHIESTO da una persona merita un budget nuovo: le
    // attese automatiche possono essersi gia' esaurite, ed e' proprio
    // allora che qualcuno preme «Riprova».
    _annullaRitentativoProfilo();
    _tentativiProfilo = 0;
    if (uid != null) await _caricaProfilo(uid);
    _resolvedFirstEvent = true;
    _initialized = true;
    notifyListeners();
  }

  /// Rilegge il profilo dall'ARCHIVIO dopo un'attivazione riuscita.
  ///
  /// ── PERCHE' RILEGGERE, E NON DEDURRE ────────────────────────────────────
  ///
  /// Perche' `claimPaidActivation` e' l'autorita' su cosa e' stato scritto, e
  /// la sua risposta dice l'esito, non lo stato del documento. Dedurre qui
  /// «e' andata, quindi il profilo c'e'» significherebbe navigare su una
  /// convinzione: se la scrittura fosse parziale o l'esito fosse
  /// `already_active` per un profilo che nel frattempo non c'e' piu', la
  /// guardia e la pagina crederebbero due cose diverse.
  ///
  /// ── PERCHE' RITENTA ─────────────────────────────────────────────────────
  ///
  /// Perche' la callable ha scritto `users/{uid}` in transazione un istante
  /// fa: un "assente" letto subito dopo e' propagazione, non verita'. Senza
  /// questa attesa la guardia rimanderebbe l'utente su `/attivazione` appena
  /// arrivato altrove — un anello fra la pagina e il router.
  ///
  /// Limitato di proposito: dopo [tentativi] letture si smette e si lascia lo
  /// stato com'e'. Chi chiama deve offrire un'uscita manuale, perche' un
  /// riprova automatico senza fine e' lo stesso anello con un altro nome.
  ///
  /// Restituisce `true` se il profilo risulta presente e con l'iscrizione
  /// attiva: per chi aveva gia' il profilo, l'attivazione ripara solo
  /// l'iscrizione, e fermarsi a «il documento c'e'» lascerebbe la pagina in
  /// attesa di una guardia che non la porta via.
  Future<bool> attendiProfiloPresente({
    int tentativi = 5,
    Duration intervallo = const Duration(milliseconds: 300),
  }) async {
    final uid = _uid;
    if (uid == null) return false;
    for (var i = 0; i < tentativi; i++) {
      await _caricaProfilo(uid);
      // L'utente e' cambiato sotto (logout, cambio account): non e' piu' la
      // domanda che avevamo fatto.
      if (_uid != uid) return false;
      if (_profilo != null &&
          _profilo != StatoProfilo.assente &&
          _profilo != StatoProfilo.nonIscritto) {
        return true;
      }
      if (i < tentativi - 1) await Future<void>.delayed(intervallo);
    }
    return false;
  }

  /// Chiamato dalla pagina di onboarding dopo aver salvato il flag su Firestore,
  /// così il redirect smette immediatamente di rimandare a `/onboarding`.
  void markOnboardingSeen() {
    _profilo = StatoProfilo.pronto;
    notifyListeners();
  }

  @override
  void dispose() {
    // PRIMA il contrassegno, poi il resto: una lettura gia' in volo puo'
    // concludersi durante questo metodo, e senza il contrassegno
    // proverebbe a notificare un notifier smaltito.
    _smaltito = true;
    _annullaRitentativoProfilo();
    _sub.cancel();
    super.dispose();
  }
}

/// Espone [AuthNotifier] all'albero dei widget (incluse le pagine costruite da
/// go_router) senza ricorrere a singleton globali mutabili.
class AuthScope extends InheritedWidget {
  const AuthScope({super.key, required this.notifier, required super.child});

  final AuthNotifier notifier;

  static AuthNotifier of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AuthScope>();
    assert(scope != null, 'AuthScope non trovato nel widget tree');
    return scope!.notifier;
  }

  @override
  bool updateShouldNotify(AuthScope oldWidget) =>
      notifier != oldWidget.notifier;
}
