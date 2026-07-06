import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/models/user_model.dart';

/// DTO per contenere il risultato della query combinata della classifica
class LeaderboardResult {
  final List<UserModel> topUsers;
  final bool isCurrentUserInTop;
  final UserModel? currentUserOutsideTop;
  final int? currentUserRank;

  LeaderboardResult({
    required this.topUsers,
    required this.isCurrentUserInTop,
    this.currentUserOutsideTop,
    this.currentUserRank,
  });
}

class LeaderboardService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Recupera i primi 50 utenti.
  /// Se [currentUserId] non rientra nella top 50, lo recupera singolarmente
  /// e calcola la sua posizione assoluta tramite query di aggregazione `count()`.
  Future<LeaderboardResult> getLeaderboard(String currentUserId) async {
    // 1. Fetch Top 50
    final topUsersQuery = await _firestore
        .collection('users')
        .where('role', isEqualTo: 'user') // Escludiamo gli admin
        .orderBy('punteggioTotale', descending: true)
        .limit(50)
        .get();

    // Utilizziamo la factory pubblica (Step 1) per proteggere le email
    final topUsers = topUsersQuery.docs
        .map((doc) => UserModel.fromFirestorePublic(doc))
        .toList();

    // 2. Controllo presenza utente loggato nella Top 50
    final currentUserIndex = topUsers.indexWhere((u) => u.id == currentUserId);
    if (currentUserIndex != -1) {
      return LeaderboardResult(
        topUsers: topUsers,
        isCurrentUserInTop: true,
      );
    }

    // 3. Utente fuori dalla Top 50 - Fetch Mirato del singolo documento
    final userDoc = await _firestore.collection('users').doc(currentUserId).get();
    if (!userDoc.exists) {
       // In caso di anomalia torniamo solo la classifica standard
       return LeaderboardResult(topUsers: topUsers, isCurrentUserInTop: false);
    }

    final currentUser = UserModel.fromFirestorePublic(userDoc);
    
    // Se l'utente non è 'user' (es. è un admin), non mostriamo la sua riga a fondo classifica
    if (currentUser.role != 'user') {
       return LeaderboardResult(topUsers: topUsers, isCurrentUserInTop: false);
    }

    // 4. Calcolo Posizione Assoluta
    // Contiamo quanti utenti 'user' hanno un punteggio STRETTAMENTE MAGGIORE.
    // Query di aggregazione ultra-economica supportata da Firestore.
    final countQuery = await _firestore
        .collection('users')
        .where('role', isEqualTo: 'user')
        .where('punteggioTotale', isGreaterThan: currentUser.punteggioTotale)
        .count()
        .get();

    // Posizione = (numero di persone con più punti) + 1
    // N.B: in caso di pari merito prenderanno la stessa posizione in classifica
    final rank = (countQuery.count ?? 0) + 1;

    return LeaderboardResult(
      topUsers: topUsers,
      isCurrentUserInTop: false,
      currentUserOutsideTop: currentUser,
      currentUserRank: rank,
    );
  }

  /// Posizione assoluta dato un punteggio: quanti utenti 'user' hanno un
  /// punteggio strettamente maggiore, +1. Query di aggregazione economica.
  Future<int> getUserRank(double punteggio) async {
    final countQuery = await _firestore
        .collection('users')
        .where('role', isEqualTo: 'user')
        .where('punteggioTotale', isGreaterThan: punteggio)
        .count()
        .get();
    return (countQuery.count ?? 0) + 1;
  }
}