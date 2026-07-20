import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

import 'notification_type.dart';

/// Notifica interna, tipizzata e tollerante ai payload incompleti.
///
/// Serializzazione e deserializzazione sono centralizzate qui: nessun'altra
/// parte dell'app legge i campi grezzi del documento. `fromFirestore` non
/// lancia mai su un payload malformato — un documento scritto da una versione
/// futura del backend (campi mancanti o `type` sconosciuto) resta mostrabile
/// invece di rompere l'intero centro notifiche.
///
/// Il documento è SCRITTO solo dal backend (Admin SDK). Il client può
/// modificare esclusivamente `isRead`/`readAt` (vedi Firestore rules).
class AppNotification extends Equatable {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.isRead,
    this.readAt,
    this.priority = NotificationPriority.normal,
    this.targetRoute,
    this.targetEntityId,
    this.matchdayId,
    this.marketId,
    this.formationId,
    this.metadata = const {},
  });

  final String id;
  final NotificationType type;
  final String title;
  final String body;
  final DateTime createdAt;

  /// Campo booleano dedicato (non derivato da `readAt`) perché è quello su cui
  /// il badge fa la query di conteggio: Firestore non filtra bene sull'assenza
  /// di un campo, quindi il backend crea sempre `isRead: false`.
  final bool isRead;
  final DateTime? readAt;
  final NotificationPriority priority;

  /// Rotta esplicita suggerita dal backend. Opzionale: se assente, la
  /// navigazione deriva la destinazione dal [type] (vedi NotificationNavigationService).
  final String? targetRoute;
  final String? targetEntityId;
  final String? matchdayId;
  final String? marketId;
  final String? formationId;
  final Map<String, dynamic> metadata;

  AppNotification copyWith({bool? isRead, DateTime? readAt}) {
    return AppNotification(
      id: id,
      type: type,
      title: title,
      body: body,
      createdAt: createdAt,
      isRead: isRead ?? this.isRead,
      readAt: readAt ?? this.readAt,
      priority: priority,
      targetRoute: targetRoute,
      targetEntityId: targetEntityId,
      matchdayId: matchdayId,
      marketId: marketId,
      formationId: formationId,
      metadata: metadata,
    );
  }

  /// Costruisce dal documento Firestore. Mai lancia: ogni campo ha un fallback.
  factory AppNotification.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? const {};
    return AppNotification.fromMap(doc.id, data);
  }

  /// Costruisce dai dati grezzi (usato anche per i payload FCM `data`).
  factory AppNotification.fromMap(String id, Map<String, dynamic> data) {
    return AppNotification(
      id: id,
      type: NotificationType.fromId(data['type']?.toString()),
      title: data['title']?.toString() ?? '',
      body: data['body']?.toString() ?? '',
      // createdAt mancante ⇒ epoch 0: il documento resta leggibile ma ordina
      // in fondo, senza inquinare la timeline con un "adesso" fittizio.
      createdAt:
          _toDate(data['createdAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      // isRead esplicito, con fallback sulla presenza di readAt per robustezza.
      isRead: data['isRead'] == true || data['readAt'] != null,
      readAt: _toDate(data['readAt']),
      priority: NotificationPriority.fromId(data['priority']?.toString()),
      targetRoute: _str(data['targetRoute']),
      targetEntityId: _str(data['targetEntityId']),
      matchdayId: _str(data['matchdayId']),
      marketId: _str(data['marketId']),
      formationId: _str(data['formationId']),
      metadata: data['metadata'] is Map
          ? Map<String, dynamic>.from(data['metadata'] as Map)
          : const {},
    );
  }

  static String? _str(dynamic v) {
    if (v == null) return null;
    final s = v.toString();
    return s.isEmpty ? null : s;
  }

  /// Accetta sia `Timestamp` (Firestore) sia millisecondi in stringa/int (dai
  /// payload FCM, dove i dati sono sempre stringhe).
  static DateTime? _toDate(dynamic v) {
    if (v == null) return null;
    if (v is Timestamp) return v.toDate();
    if (v is DateTime) return v;
    if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
    if (v is String) {
      final ms = int.tryParse(v);
      if (ms != null) return DateTime.fromMillisecondsSinceEpoch(ms);
      return DateTime.tryParse(v);
    }
    return null;
  }

  @override
  List<Object?> get props => [id, type, title, body, createdAt, isRead, readAt];
}
