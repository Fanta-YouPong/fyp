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
  static const int nomeMaxCaratteri = 30;

  /// Requisiti di avvio degli scontri diretti: almeno 4 membri e numero pari.
  /// Puro e testabile; NON decide come si gioca, solo se si può iniziare.
  static bool headToHeadAvviabile(int membri) =>
      membri >= minMembriHeadToHead && membri.isEven;
}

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
  final nome = raw.trim();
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
  );

  factory League.fromFirestore(DocumentSnapshot doc) =>
      League.fromMap(doc.id, doc.data() as Map<String, dynamic>? ?? const {});

  /// La lega è piena: nessun altro ingresso è possibile.
  bool get piena => memberCount >= LeagueRules.maxMembri;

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
/// I campi a scontri diretti restano nulli finché la competizione non esiste.
class LeagueStanding extends Equatable {
  final int rank;
  final String uid;
  final String username;
  final String teamName;
  final String? profileImageUrl;

  /// Punteggio fantasy FantaYouPong. `null` = nessuna classifica pubblicata
  /// per questo utente (mai zero inventato).
  final double? punti;

  /// Punti di classifica degli scontri diretti (3/1/0). Nulli in V1: la
  /// competizione non è ancora definita.
  final int? matchPoints;
  final int? played;

  const LeagueStanding({
    required this.rank,
    required this.uid,
    this.username = '',
    this.teamName = '',
    this.profileImageUrl,
    this.punti,
    this.matchPoints,
    this.played,
  });

  @override
  List<Object?> get props => [
    rank,
    uid,
    username,
    teamName,
    profileImageUrl,
    punti,
    matchPoints,
    played,
  ];
}

/// Punti di classifica degli scontri diretti. Definiti qui perché sono una
/// regola di prodotto già decisa; l'algoritmo che produce i risultati no.
abstract final class HeadToHeadPoints {
  static const int win = 3;
  static const int draw = 1;
  static const int loss = 0;
}
