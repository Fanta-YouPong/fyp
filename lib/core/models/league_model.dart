import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

/// Modalità di una lega privata.
///
/// `points` usa il punteggio FantaYouPong esistente: NON esiste un secondo
/// punteggio fantasy. `headToHead` è la modalità a scontri diretti, di cui in
/// V1 esiste solo la fase di formazione (vedi [LeagueStatus.forming]).
enum LeagueMode {
  points,
  headToHead;

  /// Valore sul filo (Firestore/callable). Deve combaciare con il backend.
  String get wire => name;

  static LeagueMode fromWire(Object? raw) =>
      raw == 'headToHead' ? LeagueMode.headToHead : LeagueMode.points;

  String get etichetta =>
      this == LeagueMode.headToHead ? 'Scontri diretti' : 'Punti';
}

/// Ruolo di un membro dentro una lega.
///
/// L'autorità è SEMPRE il documento membership scritto dal backend: questo
/// enum serve a decidere cosa mostrare, mai cosa è permesso fare.
enum LeagueRole {
  owner,
  admin,
  member;

  String get wire => name;

  static LeagueRole fromWire(Object? raw) => switch (raw) {
    'owner' => LeagueRole.owner,
    'admin' => LeagueRole.admin,
    _ => LeagueRole.member,
  };

  /// Chi può generare/revocare inviti e rimuovere membri. Il permesso reale lo
  /// riverifica il backend: qui decide solo la visibilità dei controlli.
  bool get puoAmministrare =>
      this == LeagueRole.owner || this == LeagueRole.admin;

  String get etichetta => switch (this) {
    LeagueRole.owner => 'Fondatore',
    LeagueRole.admin => 'Amministratore',
    LeagueRole.member => 'Membro',
  };
}

/// Ciclo di vita della lega.
///
/// `forming` = creata ma competizione non ancora partita (l'unico stato reale
/// per le leghe a scontri diretti finché i requisiti non sono soddisfatti).
enum LeagueStatus {
  forming,
  active,
  archived;

  String get wire => name;

  static LeagueStatus fromWire(Object? raw) => switch (raw) {
    'active' => LeagueStatus.active,
    'archived' => LeagueStatus.archived,
    _ => LeagueStatus.forming,
  };

  /// Una lega archiviata resta leggibile ma non accetta nuovi ingressi.
  bool get accettaIngressi => this != LeagueStatus.archived;
}

/// Vincoli di prodotto delle leghe private.
///
/// Sono qui per la UI (contatori, messaggi, disabilitazione dei bottoni):
/// l'enforcement autorevole vive nelle callable in gestfyp. Se i due valori
/// divergessero vince il server e il client mostra il suo errore.
abstract final class LeagueRules {
  /// Leghe a cui un utente può appartenere, incluse quelle che ha creato.
  static const int maxLeaguePerUtente = 5;

  /// Membri di una singola lega.
  static const int maxMembri = 50;

  /// Membri minimi perché una lega a scontri diretti possa partire.
  static const int minMembriHeadToHead = 4;

  static const int nomeMinCaratteri = 3;

  /// Specchio di `NOME_MAX` del backend (gestfyp `functions/leagues.js`).
  ///
  /// **40, non 30.** Il server e' l'autorita' e accetta 40 caratteri: un
  /// client piu' severo rifiuta prima di chiamare nomi che il server
  /// accetterebbe, e chi digita non capisce perche'; un client piu'
  /// permissivo fa scoprire il rifiuto dopo aver atteso la callable. Il
  /// limite si applica al nome NORMALIZZATO — spazi ai bordi tolti, spazi
  /// interni collassati — come lo normalizza `validaNome` lato server.
  static const int nomeMaxCaratteri = 40;

  /// Requisiti di avvio degli scontri diretti: almeno 4 membri e numero pari.
  /// Puro e testabile; NON decide come si gioca, solo se si può iniziare.
  static bool headToHeadAvviabile(int membri) =>
      membri >= minMembriHeadToHead && membri.isEven;
}

/// Nome lega normalizzato come lo normalizza il server prima di misurarlo:
/// spazi ai bordi tolti, spazi interni collassati a uno.
///
/// `"  Lega   Rossi  "` vale `"Lega Rossi"`, cioe' 10 caratteri e non 16.
String normalizzaNomeLega(String raw) =>
    raw.trim().replaceAll(RegExp(r'\s+'), ' ');

/// Validazione del nome lega, PURA e condivisa da chi un nome lo SCEGLIE.
///
/// È solo UX: il server rivalida con `validaNome` e può rifiutare per motivi
/// che il client non conosce. Restituisce `null` quando va bene, il motivo
/// altrimenti.
///
/// **Sta qui, accanto a [LeagueRules], e non nel cubit di creazione.** Ci è
/// nata insieme alla creazione, quando creare era l'unico modo di dare un nome
/// a una lega; da quando si può anche RINOMINARE sono due schermate a
/// chiedersi la stessa cosa, e la seconda avrebbe dovuto importare il cubit
/// della prima per una funzione pura. I limiti li dichiara [LeagueRules]:
/// questa è la frase che li racconta a chi sta scrivendo.
String? validaNomeLega(String raw) {
  // NORMALIZZAZIONE PRIMA DEL TAGLIO, come sul server: gli spazi ai bordi si
  // tolgono e quelli interni si collassano, poi si misura. Misurare il grezzo
  // avrebbe rifiutato «Lega  dei  Rossi» a 40 caratteri per due spazi che il
  // server avrebbe tolto da se'.
  final nome = normalizzaNomeLega(raw);
  if (nome.isEmpty) return 'Dai un nome alla lega.';
  if (nome.length < LeagueRules.nomeMinCaratteri) {
    return 'Almeno ${LeagueRules.nomeMinCaratteri} caratteri.';
  }
  if (nome.length > LeagueRules.nomeMaxCaratteri) {
    return 'Massimo ${LeagueRules.nomeMaxCaratteri} caratteri.';
  }
  return null;
}

/// Lega privata canonica (`leagues/{leagueId}`), scritta SOLO dal backend.
class League extends Equatable {
  final String id;
  final String name;
  final LeagueMode mode;
  final LeagueStatus status;
  final String seasonId;
  final String ownerUid;
  final String? logoUrl;
  final int memberCount;
  final DateTime? createdAt;

  /// Istante in cui la competizione si e' avviata, cioe' in cui il calendario
  /// head-to-head si e' congelato. `null` finche' non e' successo — ed e'
  /// SEMPRE `null` per le leghe `points`, che non si avviano mai.
  ///
  /// Non e' un dettaglio di visualizzazione: dopo l'avvio la lega non accetta
  /// piu' ingressi (`JOIN_CLOSED_AFTER_START`) e un invito generato adesso e'
  /// un link che non fara' entrare nessuno. Nascondere il comando «invita» e'
  /// compito del client, che questo campo ce l'ha.
  final DateTime? competitionStartedAt;

  /// Istante dello SCIOGLIMENTO volontario. Distingue le due origini di
  /// `archived`, che altrimenti sarebbero indistinguibili: l'archiviazione
  /// amministrativa e' una sospensione REVERSIBILE decisa da un moderatore,
  /// lo scioglimento e' definitivo e ha gia' restituito i posti.
  final DateTime? dissolvedAt;

  /// Chi ha sciolto la lega. `null` se non e' stata sciolta.
  final String? dissolvedBy;

  const League({
    required this.id,
    required this.name,
    required this.mode,
    required this.status,
    this.seasonId = '',
    this.ownerUid = '',
    this.logoUrl,
    this.memberCount = 0,
    this.createdAt,
    this.competitionStartedAt,
    this.dissolvedAt,
    this.dissolvedBy,
  });

  factory League.fromMap(String id, Map<String, dynamic> map) => League(
    id: id,
    name: map['name']?.toString() ?? '',
    mode: LeagueMode.fromWire(map['mode']),
    status: LeagueStatus.fromWire(map['status']),
    seasonId: map['seasonId']?.toString() ?? '',
    ownerUid: map['ownerUid']?.toString() ?? '',
    logoUrl: map['logoUrl']?.toString(),
    memberCount: (map['memberCount'] as num?)?.toInt() ?? 0,
    createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    competitionStartedAt: (map['competitionStartedAt'] as Timestamp?)?.toDate(),
    dissolvedAt: (map['dissolvedAt'] as Timestamp?)?.toDate(),
    dissolvedBy: map['dissolvedBy']?.toString(),
  );

  factory League.fromFirestore(DocumentSnapshot doc) =>
      League.fromMap(doc.id, doc.data() as Map<String, dynamic>? ?? const {});

  /// La lega è piena: nessun altro ingresso è possibile.
  bool get piena => memberCount >= LeagueRules.maxMembri;

  /// La competizione e' partita: il calendario e' congelato sugli uid
  /// presenti in quell'istante.
  bool get competizioneAvviata => competitionStartedAt != null;

  /// La lega e' stata SCIOLTA dal proprietario: definitiva, posti gia'
  /// liberati, specchi cancellati. Non e' l'archiviazione amministrativa, che
  /// condivide lo `status` ma non questo campo.
  bool get sciolta => dissolvedAt != null;

  /// Archiviata DALLA CONSOLE: sospensione reversibile decisa da un
  /// moderatore. Lo specchio in «Le mie leghe» resta, con lo stato archiviato.
  bool get archiviataDallaConsole =>
      status == LeagueStatus.archived && dissolvedAt == null;

  /// La lega puo' ancora accogliere qualcuno.
  ///
  /// DUE condizioni, non una: lo stato (una lega archiviata o sciolta rifiuta)
  /// e l'avvio della competizione (`JOIN_CLOSED_AFTER_START`). Il controllo
  /// autorevole resta di `joinLeague`: qui si decide solo cosa mostrare.
  bool get accettaIngressi => status.accettaIngressi && !competizioneAvviata;

  /// Per gli scontri diretti in formazione: quanti membri mancano al minimo.
  /// Zero se il minimo è raggiunto (può restare il vincolo del numero pari).
  int get membriMancantiPerAvvio {
    final mancanti = LeagueRules.minMembriHeadToHead - memberCount;
    return mancanti > 0 ? mancanti : 0;
  }

  @override
  List<Object?> get props => [
    id,
    name,
    mode,
    status,
    seasonId,
    ownerUid,
    logoUrl,
    memberCount,
    createdAt,
    competitionStartedAt,
    dissolvedAt,
    dissolvedBy,
  ];
}

/// Voce della lista "Le mie leghe": proiezione per-utente scritta dal backend
/// in `users/{uid}/leagues/{leagueId}`.
///
/// Esiste per non dover interrogare `leagues` con una collection group query
/// (e per non leggere 5 documenti lega uno a uno all'apertura della pagina).
class LeagueMembershipSummary extends Equatable {
  final String leagueId;
  final String name;
  final LeagueMode mode;
  final LeagueStatus status;
  final String? logoUrl;
  final int memberCount;
  final LeagueRole role;
  final DateTime? joinedAt;

  const LeagueMembershipSummary({
    required this.leagueId,
    required this.name,
    required this.mode,
    required this.status,
    required this.role,
    this.logoUrl,
    this.memberCount = 0,
    this.joinedAt,
  });

  factory LeagueMembershipSummary.fromFirestore(DocumentSnapshot doc) {
    final map = doc.data() as Map<String, dynamic>? ?? const {};
    return LeagueMembershipSummary(
      leagueId: map['leagueId']?.toString() ?? doc.id,
      name: map['name']?.toString() ?? '',
      mode: LeagueMode.fromWire(map['mode']),
      status: LeagueStatus.fromWire(map['status']),
      role: LeagueRole.fromWire(map['role']),
      logoUrl: map['logoUrl']?.toString(),
      memberCount: (map['memberCount'] as num?)?.toInt() ?? 0,
      joinedAt: (map['joinedAt'] as Timestamp?)?.toDate(),
    );
  }

  @override
  List<Object?> get props => [
    leagueId,
    name,
    mode,
    status,
    logoUrl,
    memberCount,
    role,
    joinedAt,
  ];
}

/// Membro di una lega (`leagues/{leagueId}/members/{uid}`).
///
/// I campi di display sono denormalizzati dal backend: `users/{uid}` è
/// leggibile solo dal proprietario, quindi senza denormalizzazione la pagina
/// dei membri sarebbe impossibile da comporre lato client.
class LeagueMember extends Equatable {
  final String uid;
  final LeagueRole role;
  final String username;
  final String teamName;
  final String? profileImageUrl;
  final DateTime? joinedAt;

  const LeagueMember({
    required this.uid,
    required this.role,
    this.username = '',
    this.teamName = '',
    this.profileImageUrl,
    this.joinedAt,
  });

  factory LeagueMember.fromFirestore(DocumentSnapshot doc) {
    final map = doc.data() as Map<String, dynamic>? ?? const {};
    return LeagueMember(
      uid: doc.id,
      role: LeagueRole.fromWire(map['role']),
      username: map['username']?.toString() ?? '',
      teamName: map['teamName']?.toString() ?? '',
      profileImageUrl: map['profileImageUrl']?.toString(),
      joinedAt: (map['joinedAt'] as Timestamp?)?.toDate(),
    );
  }

  @override
  List<Object?> get props => [
    uid,
    role,
    username,
    teamName,
    profileImageUrl,
    joinedAt,
  ];
}

/// Riga di classifica di lega.
///
/// Per la modalità `points` i valori arrivano dalla classifica generale già
/// pubblicata (`classifiche/generale/entries`): il punteggio NON viene
/// ricalcolato né duplicato, cambia solo la popolazione su cui si ordina.
///
/// **Non porta i campi degli scontri diretti.** Li ha portati finche' la
/// competizione non esisteva, come due slot sempre nulli in attesa di un
/// modello vero; ora quel modello c'e' — `H2HVoceClassifica` in
/// `league_h2h.dart` — con i campi che il backend manda davvero. Due
/// classifiche con due forme diverse sono meno confuse di una classifica
/// sola con meta' dei campi spenti.
class LeagueStanding extends Equatable {
  final int rank;
  final String uid;
  final String username;
  final String teamName;
  final String? profileImageUrl;

  /// Punteggio fantasy FantaYouPong. `null` = nessuna classifica pubblicata
  /// per questo utente (mai zero inventato).
  final double? punti;

  const LeagueStanding({
    required this.rank,
    required this.uid,
    this.username = '',
    this.teamName = '',
    this.profileImageUrl,
    this.punti,
  });

  @override
  List<Object?> get props => [
    rank,
    uid,
    username,
    teamName,
    profileImageUrl,
    punti,
  ];
}

/// Punti di classifica degli scontri diretti.
///
/// **Sono qui per ETICHETTARE, non per calcolare.** Il backend scrive
/// `puntiH2HCasa` e `puntiH2HTrasferta` dentro ogni risultato e la somma
/// dentro la classifica: il client non moltiplica vittorie per tre. Questi
/// tre numeri servono alla frase «3 punti per una vittoria» e a riconoscere,
/// leggendo un risultato, quale esito ha prodotto quel punteggio.
abstract final class HeadToHeadPoints {
  static const int win = 3;
  static const int draw = 1;
  static const int loss = 0;
}

/// Esito di `transferLeagueOwnership`.
///
/// [idempotente] non e' un dettaglio da ignorare: dice che questa chiamata ha
/// ritrovato un trasferimento GIA' avvenuto con lo stesso `clientRequestId`,
/// non che ne ha fatto uno nuovo. Senza quel registro il ritentativo di un
/// trasferimento riuscito arriverebbe quando chi chiama non e' piu'
/// proprietario, e riceverebbe `NOT_AUTHORIZED` — un errore che descrive
/// esattamente il successo appena ottenuto.
class LeagueTransferResult extends Equatable {
  const LeagueTransferResult({
    required this.leagueId,
    required this.precedenteProprietario,
    required this.nuovoProprietario,
    this.idempotente = false,
  });

  final String leagueId;
  final String precedenteProprietario;
  final String nuovoProprietario;
  final bool idempotente;

  factory LeagueTransferResult.fromCallable(Map<String, dynamic> map) =>
      LeagueTransferResult(
        leagueId: map['leagueId']?.toString() ?? '',
        precedenteProprietario: map['precedenteProprietario']?.toString() ?? '',
        nuovoProprietario: map['nuovoProprietario']?.toString() ?? '',
        idempotente: map['idempotente'] == true,
      );

  @override
  List<Object?> get props => [
    leagueId,
    precedenteProprietario,
    nuovoProprietario,
    idempotente,
  ];
}

/// Esito di `dissolveLeague`.
///
/// [giaSciolta] e' l'idempotenza per natura: sciogliere due volte risponde
/// `true` con [postiLiberati] a zero, e nessun secondo decremento. Per il
/// client i due casi si raccontano allo stesso modo — la lega e' chiusa — ma
/// il numero di posti liberati va letto da qui e non dedotto dai membri.
class LeagueDissolveResult extends Equatable {
  const LeagueDissolveResult({
    required this.leagueId,
    this.status = 'archived',
    this.memberCount = 0,
    this.postiLiberati = 0,
    this.giaSciolta = false,
    this.invitiRevocati = 0,
  });

  final String leagueId;
  final String status;
  final int memberCount;
  final int postiLiberati;
  final bool giaSciolta;
  final int invitiRevocati;

  factory LeagueDissolveResult.fromCallable(Map<String, dynamic> map) =>
      LeagueDissolveResult(
        leagueId: map['leagueId']?.toString() ?? '',
        status: map['status']?.toString() ?? 'archived',
        memberCount: (map['memberCount'] as num?)?.toInt() ?? 0,
        postiLiberati: (map['postiLiberati'] as num?)?.toInt() ?? 0,
        giaSciolta: map['giaSciolta'] == true,
        invitiRevocati: (map['invitiRevocati'] as num?)?.toInt() ?? 0,
      );

  @override
  List<Object?> get props => [
    leagueId,
    status,
    memberCount,
    postiLiberati,
    giaSciolta,
    invitiRevocati,
  ];
}
