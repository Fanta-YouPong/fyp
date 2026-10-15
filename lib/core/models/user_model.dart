import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

import '../utils/dati_remoti.dart';

class UserModel extends Equatable {
  final String id;
  final String email;
  final String username;
  final String teamName;
  // MODIFICA: Il punteggio DEVE essere double per gestire i mezzi punti (es. 175.5)
  final double punteggioTotale;
  final String role;
  final List<String> roster;
  final bool rosterCompletato;
  // NUOVO: Flag per tracciare il primo accesso
  final bool hasSeenOnboarding;
  final String? profileImageUrl;

  /// Preferenza generale notifiche (toggle nel Profilo). Non presente sui
  /// documenti pre-esistenti ⇒ default false (nessuna notifica finché l'utente
  /// non attiva col consenso di sistema).
  final bool notificationsEnabled;

  /// Preferenze per categoria (`market`/`formation`/…), grezze come sul
  /// documento. Vuoto ⇒ tutte attive di default (vedi NotificationPreferences).
  final Map<String, bool> notificationPrefs;

  /// Crediti residui, scritti dal server con la rosa (`350 − costo`). `null`
  /// sui documenti che non lo portano: chi lo mostra non lo inventa.
  final int? budgetResiduo;

  const UserModel({
    required this.id,
    required this.email,
    required this.username,
    this.teamName = '',
    this.punteggioTotale = 0.0,
    this.role = 'user',
    this.roster = const [],
    this.rosterCompletato = false,
    this.hasSeenOnboarding = false, // Default a false per i nuovi utenti
    this.profileImageUrl,
    this.notificationsEnabled = false,
    this.notificationPrefs = const {},
    this.budgetResiduo,
  });

  UserModel copyWith({
    String? id,
    String? email,
    String? username,
    String? teamName,
    double? punteggioTotale,
    String? role,
    List<String>? roster,
    bool? rosterCompletato,
    bool? hasSeenOnboarding,
    String? profileImageUrl,
    bool? notificationsEnabled,
    Map<String, bool>? notificationPrefs,
    int? budgetResiduo,
  }) {
    return UserModel(
      id: id ?? this.id,
      email: email ?? this.email,
      username: username ?? this.username,
      teamName: teamName ?? this.teamName,
      punteggioTotale: punteggioTotale ?? this.punteggioTotale,
      role: role ?? this.role,
      roster: roster ?? this.roster,
      rosterCompletato: rosterCompletato ?? this.rosterCompletato,
      hasSeenOnboarding: hasSeenOnboarding ?? this.hasSeenOnboarding,
      profileImageUrl: profileImageUrl ?? this.profileImageUrl,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      notificationPrefs: notificationPrefs ?? this.notificationPrefs,
      budgetResiduo: budgetResiduo ?? this.budgetResiduo,
    );
  }

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final map = doc.data() as Map<String, dynamic>? ?? {};
    return UserModel(
      id: doc.id,
      email: map['email'] ?? '',
      username: map['username'] ?? '',
      teamName: map['teamName'] ?? '',
      punteggioTotale: numeroRemoto(
        map['punteggioTotale'],
        'utente.punteggioTotale',
      ),
      role: map['role'] ?? 'user',
      roster: testiRemoti(map['roster'] ?? const [], 'utente.roster'),
      rosterCompletato: map['rosterCompletato'] ?? false,
      hasSeenOnboarding: map['hasSeenOnboarding'] ?? false,
      profileImageUrl: map['profileImageUrl']?.toString(),
      notificationsEnabled: map['notificationsEnabled'] == true,
      notificationPrefs: _boolMap(map['notificationPrefs']),
      budgetResiduo: map['budgetResiduo'] is num
          ? (map['budgetResiduo'] as num).toInt()
          : null,
    );
  }

  static Map<String, bool> _boolMap(dynamic raw) {
    if (raw is! Map) return const {};
    return {
      for (final e in raw.entries)
        if (e.value is bool) e.key.toString(): e.value as bool,
    };
  }

  /// Factory per istanziare un utente pubblico (es. per la classifica o avversari).
  /// Oscura deliberatamente l'email e disabilita flag non necessari alla UI pubblica.
  factory UserModel.fromFirestorePublic(DocumentSnapshot doc) {
    final map = doc.data() as Map<String, dynamic>? ?? {};
    return UserModel(
      id: doc.id,
      email: '', // SECURITY: Campo oscurato intenzionalmente
      username: map['username'] ?? '',
      teamName: map['teamName'] ?? '',
      punteggioTotale: numeroRemoto(
        map['punteggioTotale'],
        'utente.punteggioTotale',
      ),
      role: map['role'] ?? 'user',
      roster: testiRemoti(map['roster'] ?? const [], 'utente.roster'),
      rosterCompletato: map['rosterCompletato'] ?? false,
      hasSeenOnboarding: false,
      profileImageUrl: map['profileImageUrl']?.toString(),
    );
  }

  @override
  List<Object?> get props => [
    id,
    email,
    username,
    teamName,
    punteggioTotale,
    role,
    roster,
    rosterCompletato,
    hasSeenOnboarding, // Aggiunto a Equatable
    profileImageUrl,
    notificationsEnabled,
    notificationPrefs,
    budgetResiduo,
  ];
}
