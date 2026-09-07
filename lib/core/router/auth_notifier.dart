import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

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
}

/// Legge lo stato del profilo dell'utente indicato.
typedef ProfileStateReader = Future<StatoProfilo> Function(String uid);

/// Legge dal token se l'utente corrente ha un ruolo amministrativo.
///
/// Iniettabile come [ProfileStateReader] e per lo stesso motivo: il notifier
/// non deve conoscere i tipi di Firebase. Con `forza` il token viene riletto
/// dal server invece che dalla cache.
typedef AdminClaimReader = Future<bool> Function({required bool forza});

/// Stream degli uid dell'utente autenticato.
///
/// Condiviso fra i pezzi del bootstrap che devono partire appena l'utente è
/// noto, così girano in parallelo invece che in fila.
Stream<String?> firebaseUidStream() =>
    FirebaseAuth.instance.authStateChanges().map((user) => user?.uid);

Future<StatoProfilo> _firestoreProfileState(String uid) async {
  final doc = await FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .get();
  // L'ESISTENZA del documento e il flag sono due domande separate, e vanno
  // lette come tali: `doc.data()?['hasSeenOnboarding']` su un documento
  // assente vale `null`, indistinguibile da un flag mai scritto.
  if (!doc.exists) return StatoProfilo.assente;
  return doc.data()?['hasSeenOnboarding'] == true
      ? StatoProfilo.pronto
      : StatoProfilo.daOnboarding;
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
class AuthNotifier extends ChangeNotifier implements AppReadiness {
  AuthNotifier({
    Stream<String?>? uidStream,
    ProfileStateReader? readProfileState,
    AdminClaimReader? readAdminClaim,
    Duration profileTimeout = const Duration(seconds: 4),
    List<Duration>? atteseRitentativoProfilo,
  }) : _readProfileState = readProfileState ?? _firestoreProfileState,
       _readAdminClaim = readAdminClaim ?? _firebaseAdminClaim,
       _profileTimeout = profileTimeout,
       _attese = atteseRitentativoProfilo ?? kAtteseRitentativoProfilo {
    _sub = (uidStream ?? firebaseUidStream()).listen(_onUidChanged);
  }

  final ProfileStateReader _readProfileState;
  final AdminClaimReader _readAdminClaim;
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

  /// LA CREAZIONE DEL PROFILO È IN CORSO, ed è uno stato a sé.
  ///
  /// ── LA CORSA ────────────────────────────────────────────────────────────
  ///
  /// `registerWithEmailAndPassword` fa tre cose in fila:
  ///
  ///   1. `createUserWithEmailAndPassword` — e QUI `authStateChanges` emette
  ///      subito il nuovo uid;
  ///   2. il caricamento della foto profilo, con un tetto di 30 secondi;
  ///   3. la scrittura di `users/{uid}`.
  ///
  /// Fra 1 e 3 l'utente è autenticato e il profilo non esiste ancora.
  ///
  /// ── PERCHÉ NON BASTAVA DIRE «SERVE L'ONBOARDING» ────────────────────────
  ///
  /// Perché `/onboarding` PRESUPPONE il documento: il suo unico pulsante
  /// chiama `markOnboardingSeen()`, che fa `set(merge: true)` — e su un
  /// documento inesistente quella è una CREATE che le rules rifiutano
  /// (`role == 'user'` e `userProfiloValido` mancanti). Mandarci chi sta
  /// ancora caricando la foto significa offrirgli un pulsante che dà
  /// `permission-denied`: è lo STESSO vicolo cieco che questo lavoro chiude,
  /// raggiunto da un'altra porta.
  ///
  /// Quindi lo stato non è «assente» e non è «serve l'onboarding»: è un terzo
  /// stato, ortogonale al profilo, e la guardia lo tratta come tale — si resta
  /// nel flusso di registrazione finché il documento non esiste davvero.
  ///
  /// Non si poteva risolvere con un'attesa a tempo: nessun ritardo distingue
  /// «il documento non c'è ancora» da «non ci sarà mai». Chi lo sta creando
  /// però lo sa, e lo dichiara.
  bool get creazioneProfiloInCorso => _creazioneProfiloInCorso;
  bool _creazioneProfiloInCorso = false;

  /// La registrazione ha cominciato a creare il profilo.
  void iniziaCreazioneProfilo() {
    if (_creazioneProfiloInCorso) return;
    _creazioneProfiloInCorso = true;
    notifyListeners();
  }

  /// Il profilo è stato scritto: si rilegge lo stato autorevole e SOLO DOPO si
  /// esce dallo stato di creazione.
  ///
  /// L'ordine è la sostanza: uscire prima di rileggere lascerebbe un istante
  /// con il vecchio «assente» ancora buono, cioè la stessa corsa spostata di
  /// due righe.
  ///
  /// Se la rilettura non vede il documento, lo si dichiara comunque presente.
  /// **Non è ottimismo**: qui il client è CHI HA SCRITTO, e ha atteso la
  /// conferma della scrittura prima di chiamare questo metodo. Un "assente"
  /// letto dopo è una lettura indietro, non un profilo mancante — e lasciarlo
  /// vincere manderebbe su `/attivazione` chi si è appena registrato. È il
  /// contrario del caso attivazione, dove a scrivere è il server e il client
  /// non può che rileggere.
  Future<void> concludiCreazioneProfilo() async {
    final presente = await attendiProfiloPresente();
    if (!presente) _profilo = StatoProfilo.daOnboarding;
    _creazioneProfiloInCorso = false;
    notifyListeners();
  }

  /// La registrazione è fallita dopo la creazione dell'account.
  ///
  /// Lo stato del profilo letto durante il tentativo non descrive più niente:
  /// si azzera a SCONOSCIUTO. Senza, un «assente» stantio sopravviverebbe al
  /// fallimento e produrrebbe un lampo di `/attivazione`.
  ///
  /// ── PERCHÉ IL CONTENIMENTO NON SI TOGLIE SEMPRE QUI ─────────────────────
  ///
  /// Perché quando la creazione fallisce a metà `AuthService` esce da Firebase
  /// Auth, e quell'evento arriva un istante DOPO questa chiamata. Rilasciando
  /// il contenimento adesso, in quell'istante la guardia vedrebbe un utente
  /// ancora autenticato, senza creazione in corso e con profilo ignoto: dalla
  /// registrazione convergerebbe in `/home` — una schermata che legge
  /// `users/{uid}`, cioè esattamente ciò che non deve essere raggiungibile.
  ///
  /// Quindi il contenimento lo toglie l'evento di autenticazione, in
  /// [_onUidChanged]. Non è un'attesa a tempo: è l'ordine dei fatti.
  ///
  /// Se invece nessuna sessione è stata creata — `email-already-in-use`, dove
  /// `AuthService` non esce da niente — non c'è nessun evento da attendere e
  /// si rilascia subito. In quel caso il gate di login viene comunque prima
  /// del contenimento, quindi la registrazione resta navigabile.
  void annullaCreazioneProfilo() {
    if (!_creazioneProfiloInCorso) return;
    _profilo = null;
    if (_uid == null) _creazioneProfiloInCorso = false;
    notifyListeners();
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
      // proprio `createUserWithEmailAndPassword`, cioe' il momento in cui il
      // contenimento deve COMINCIARE — azzerarlo li' lo annullerebbe un
      // istante dopo che la registrazione lo ha dichiarato.
      //
      // Qui invece siamo al logout: o quello volontario, o quello di ripiego
      // che `AuthService` esegue quando la creazione fallisce a meta'.
      // Rilasciare adesso, e non prima, e' cio' che impedisce alla guardia di
      // vedere per un istante un utente autenticato, senza creazione in corso
      // e con profilo ignoto — e di mandarlo in /home.
      _creazioneProfiloInCorso = false;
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

    await _caricaProfilo(uid);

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
  /// Restituisce `true` se il profilo risulta presente.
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
      if (_profilo != null && _profilo != StatoProfilo.assente) return true;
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
