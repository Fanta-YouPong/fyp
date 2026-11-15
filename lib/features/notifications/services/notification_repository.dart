import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_notification.dart';

/// Una pagina di notifiche + il cursore per la successiva.
///
/// Il cursore è tipizzato `Object?` (opaco): a runtime è un `DocumentSnapshot`,
/// ma non esporlo tiene il tipo Firestore fuori dal cubit e lo rende testabile
/// con un sentinella qualsiasi.
class NotificationPage {
  const NotificationPage({
    required this.items,
    required this.lastDoc,
    required this.hasMore,
  });

  final List<AppNotification> items;
  final Object? lastDoc;
  final bool hasMore;
}

/// Accesso a `users/{uid}/notifications`. Il client legge e marca come lette;
/// NON crea né elimina notifiche (lo fa il backend via Admin SDK).
///
/// Paginazione robusta (niente mix fragile stream+cursore in un'unica query):
/// - [primaPaginaStream] è realtime con `limit`, per riflettere subito le
///   nuove notifiche e i cambi di stato;
/// - [caricaPaginaSuccessiva] è una query one-shot con cursore.
/// Il bloc unisce le due sorgenti deduplicando per id e ordinando in modo
/// stabile (createdAt desc, poi id), così una nuova notifica non causa perdite
/// né doppioni.
class NotificationRepository {
  NotificationRepository({FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  // Lazy: non tocca FirebaseFirestore.instance nel costruttore, così un fake di
  // test può estendere questa classe e sovrascrivere i metodi pubblici senza
  // richiedere l'inizializzazione di Firebase.
  final FirebaseFirestore? _firestoreOverride;
  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  static const int pageSize = 20;

  /// Tetto al conteggio non lette: si scarica al massimo questo numero di
  /// documenti per il badge (mai "tutte le notifiche"). Oltre, il badge mostra
  /// "99+".
  static const int unreadCap = 100;

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _firestore.collection('users').doc(uid).collection('notifications');

  /// Prima pagina, realtime.
  Stream<NotificationPage> primaPaginaStream(String uid) {
    return _col(uid)
        .orderBy('createdAt', descending: true)
        .limit(pageSize)
        .snapshots()
        .map((snap) {
          final items = snap.docs.map(AppNotification.fromFirestore).toList();
          return NotificationPage(
            items: items,
            lastDoc: snap.docs.isEmpty ? null : snap.docs.last,
            hasMore: snap.docs.length == pageSize,
          );
        });
  }

  /// Pagina successiva a partire dal cursore [dopo] (un DocumentSnapshot opaco
  /// restituito da una pagina precedente).
  Future<NotificationPage> caricaPaginaSuccessiva(
    String uid,
    Object dopo,
  ) async {
    final snap = await _col(uid)
        .orderBy('createdAt', descending: true)
        .startAfterDocument(dopo as DocumentSnapshot)
        .limit(pageSize)
        .get();
    return NotificationPage(
      items: snap.docs.map(AppNotification.fromFirestore).toList(),
      lastDoc: snap.docs.isEmpty ? dopo : snap.docs.last,
      hasMore: snap.docs.length == pageSize,
    );
  }

  /// Conteggio non lette in tempo reale, limitato a [unreadCap] documenti: il
  /// badge non deve mai scaricare l'intero storico. Emette il numero (cap+ se
  /// raggiunge il tetto, gestito a livello di UI come "99+").
  Stream<int> conteggioNonLette(String uid) {
    return _col(uid)
        .where('isRead', isEqualTo: false)
        .limit(unreadCap)
        .snapshots()
        .map((snap) => snap.docs.length);
  }

  /// Marca una notifica come letta. Scrive SOLO i campi consentiti dalle regole.
  Future<void> segnaLetta(String uid, String notificationId) async {
    await _col(uid).doc(notificationId).update({
      'isRead': true,
      'readAt': FieldValue.serverTimestamp(),
    });
  }

  /// Marca tutte le non lette come lette, in batch (max 500 per commit).
  Future<void> segnaTutteLette(String uid) async {
    const dimensioneLotto = 500;
    final query = _col(
      uid,
    ).where('isRead', isEqualTo: false).limit(dimensioneLotto);
    while (true) {
      final pagina = await query.get(const GetOptions(source: Source.server));
      if (pagina.docs.isEmpty) return;
      final batch = _firestore.batch();
      for (final doc in pagina.docs) {
        batch.update(doc.reference, {
          'isRead': true,
          'readAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
      if (pagina.docs.length < dimensioneLotto) return;
    }
  }
}
