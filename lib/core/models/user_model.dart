import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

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
    );
  }
  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final map = doc.data() as Map<String, dynamic>? ?? {};
    return UserModel(
      id: doc.id,
      email: map['email'] ?? '',
      username: map['username'] ?? '',
      teamName: map['teamName'] ?? '',
      punteggioTotale: (map['punteggioTotale'] ?? 0).toDouble(),
      role: map['role'] ?? 'user',
      roster: List<String>.from(map['roster'] ?? []),
      rosterCompletato: map['rosterCompletato'] ?? false,
      hasSeenOnboarding: map['hasSeenOnboarding'] ?? false, 
      profileImageUrl: map['profileImageUrl']?.toString(),
    );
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
      punteggioTotale: (map['punteggioTotale'] ?? 0).toDouble(),
      role: map['role'] ?? 'user',
      roster: List<String>.from(map['roster'] ?? []),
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
    profileImageUrl
  ];
}