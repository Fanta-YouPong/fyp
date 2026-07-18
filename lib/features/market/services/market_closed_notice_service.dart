import 'package:cloud_firestore/cloud_firestore.dart';

abstract interface class MarketClosedNoticeStore {
  Future<bool> claim(String uid);
}

class FirestoreMarketClosedNoticeStore implements MarketClosedNoticeStore {
  FirestoreMarketClosedNoticeStore({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Future<bool> claim(String uid) {
    final userRef = _firestore.collection('users').doc(uid);
    return _firestore.runTransaction((transaction) async {
      final user = await transaction.get(userRef);
      if (user.data()?.containsKey('marketClosedNoticeSeenAt') ?? false) {
        return false;
      }

      transaction.update(userRef, {
        'marketClosedNoticeSeenAt': FieldValue.serverTimestamp(),
      });
      return true;
    });
  }
}
