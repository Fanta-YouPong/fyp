import 'package:equatable/equatable.dart';

import 'notification_type.dart';

/// Preferenze notifiche dell'utente, salvate su `users/{uid}`.
///
/// - [enabled] è la preferenza generale controllata dal toggle nel Profilo.
/// - [categories] è la struttura estensibile per una futura schermata avanzata:
///   già persistita e con default, ma non esposta come lista di switch nel
///   Profilo (scelta di prodotto).
///
/// La disattivazione generale NON azzera le categorie: restano in memoria così
/// da poter essere ripristinate quando l'utente riattiva le notifiche.
class NotificationPreferences extends Equatable {
  const NotificationPreferences({
    required this.enabled,
    required this.categories,
  });

  final bool enabled;
  final Map<NotificationCategory, bool> categories;

  /// Default: generale spento (nessuna notifica finché l'utente non attiva col
  /// consenso), tutte le categorie attive per quando lo farà.
  factory NotificationPreferences.defaults() => NotificationPreferences(
    enabled: false,
    categories: {for (final c in NotificationCategory.values) c: true},
  );

  bool isCategoryEnabled(NotificationCategory c) => categories[c] ?? true;

  NotificationPreferences copyWith({
    bool? enabled,
    Map<NotificationCategory, bool>? categories,
  }) {
    return NotificationPreferences(
      enabled: enabled ?? this.enabled,
      categories: categories ?? this.categories,
    );
  }

  /// Legge dai campi del documento utente. Tollerante: campi mancanti ⇒ default.
  factory NotificationPreferences.fromUserMap(Map<String, dynamic> user) {
    final rawCats = user['notificationPrefs'];
    final cats = <NotificationCategory, bool>{
      for (final c in NotificationCategory.values) c: true,
    };
    if (rawCats is Map) {
      for (final entry in rawCats.entries) {
        final cat = NotificationCategory.fromId(entry.key.toString());
        if (cat != null && entry.value is bool) {
          cats[cat] = entry.value as bool;
        }
      }
    }
    return NotificationPreferences(
      enabled: user['notificationsEnabled'] == true,
      categories: cats,
    );
  }

  /// Solo i campi delle preferenze, per una scrittura `merge` mirata che non
  /// tocca il resto del documento utente.
  Map<String, dynamic> toUserMergeMap() => {
    'notificationsEnabled': enabled,
    'notificationPrefs': {
      for (final entry in categories.entries) entry.key.id: entry.value,
    },
  };

  @override
  List<Object?> get props => [enabled, categories];
}
