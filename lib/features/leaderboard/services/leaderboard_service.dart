import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/models/classifica_entry.dart';
import '../../../core/models/fantagiornata_model.dart';
import '../../../core/models/user_model.dart';

/// Risultato di una classifica denormalizzata (generale o di giornata).
class ClassificaResult {
  final List<ClassificaEntry> entries;

  /// Riga dell'utente autenticato quando è fuori dalla Top 50.
  final ClassificaEntry? mia;

  /// true se la pagina è piena: la lista mostra SOLO la Top 50 e non
  /// rappresenta tutti gli utenti.
  final bool top50Pieno;

  const ClassificaResult({
    required this.entries,
    this.mia,
    required this.top50Pieno,
  });
}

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

  /// Giornate CALCOLATE (pubblicate): alimentano le chip della pagina.
  /// Le giornate non pubblicate restano nascoste.
  Future<List<FantagiornataModel>> getGiornateCalcolate() async {
    final snap = await _firestore
        .collection('fantagiornate')
        .where('stato', isEqualTo: 'calcolata')
        .orderBy('dataInizio')
        .get();
    return snap.docs.map(FantagiornataModel.fromFirestore).toList();
  }

  /// Classifica denormalizzata `classifiche/{classificaId}/entries`
  /// (dense ranking precalcolato dalla publish): Top 50 + riga
  /// dell'utente autenticato recuperata a parte se fuori dalla Top 50.
  /// Restituisce null se la classifica non esiste ancora (nessuna
  /// pubblicazione): per la generale si usa il fallback legacy.
  /// NB: NESSUNA lettura di formazioni o dettaglio score.
  Future<ClassificaResult?> getClassifica(
      String classificaId, String currentUserId) async {
    final col = _firestore
        .collection('classifiche')
        .doc(classificaId)
        .collection('entries');

    final top = await col.orderBy('rank').limit(50).get();
    if (top.docs.isEmpty) return null;

    final entries =
        top.docs.map(ClassificaEntry.fromFirestore).toList();

    ClassificaEntry? mia;
    if (!entries.any((e) => e.uid == currentUserId)) {
      final mio = await col.doc(currentUserId).get();
      if (mio.exists) mia = ClassificaEntry.fromFirestore(mio);
    }

    return ClassificaResult(
      entries: entries,
      mia: mia,
      top50Pieno: entries.length >= 50,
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