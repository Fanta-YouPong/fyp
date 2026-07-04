import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/models/user_model.dart';

class LeaderboardService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Stream<List<UserModel>> getLeaderboard() {
    return _firestore
        .collection('users')
        .where('role', isEqualTo: 'user') // Escludiamo gli admin dalla classifica
        .orderBy('punteggioTotale', descending: true)
        .limit(100) // Limitiamo la query ai primi 100 per performance
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList();
    });
  }
}