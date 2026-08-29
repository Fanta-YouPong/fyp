import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Categoria di notifica: raggruppa i tipi e corrisponde a una preferenza
/// dell'utente ([NotificationPreferences]). L'`id` è la chiave stabile salvata
/// in `notificationPrefs` su Firestore — non cambiarlo senza migrazione.
enum NotificationCategory {
  market('market'),
  formation('formation'),
  results('results'),
  ranking('ranking'),
  admin('admin'),
  reminder('reminder');

  const NotificationCategory(this.id);
  final String id;

  static NotificationCategory? fromId(String? id) {
    for (final c in values) {
      if (c.id == id) return c;
    }
    return null;
  }
}

/// Priorità della notifica. `high` può ricevere un trattamento più evidente in
/// foreground, ma non blocca mai l'app.
enum NotificationPriority {
  normal('normal'),
  high('high');

  const NotificationPriority(this.id);
  final String id;

  static NotificationPriority fromId(String? id) => values.firstWhere(
    (p) => p.id == id,
    orElse: () => NotificationPriority.normal,
  );
}

/// Tipo di notifica, con identificatore stabile e tipizzato.
///
/// La logica NON si basa su stringhe sparse: ogni tipo ha un `id` immutabile
/// (il valore salvato nel campo `type` del documento), una [category] e
/// un'icona coerente. Un `type` sconosciuto in arrivo diventa [generico]
/// invece di far crashare la deserializzazione — così una versione futura del
/// backend che introduce nuovi tipi non rompe un client vecchio.
enum NotificationType {
  mercatoAperto('market_open', NotificationCategory.market),
  mercatoInChiusura('market_closing', NotificationCategory.market),
  mercatoChiuso('market_closed', NotificationCategory.market),
  rosaIncompleta('roster_incomplete', NotificationCategory.market),
  formazioneAperta('formation_open', NotificationCategory.formation),
  formazioneMancante('formation_missing', NotificationCategory.formation),
  formazioneScadenza('formation_deadline', NotificationCategory.formation),
  formazioneSalvata('formation_saved', NotificationCategory.formation),
  formazioneChiusa('formation_closed', NotificationCategory.formation),
  punteggiPubblicati('scores_published', NotificationCategory.results),
  giornataCalcolata('matchday_calculated', NotificationCategory.results),
  classificaAggiornata('ranking_updated', NotificationCategory.ranking),
  comunicazioneAdmin('admin_message', NotificationCategory.admin),
  promemoria('reminder', NotificationCategory.reminder),

  /// Fallback per `type` non riconosciuti (payload di una versione futura o
  /// malformato). Mostrabile, ma senza destinazione tipizzata.
  generico('generic', NotificationCategory.admin);

  const NotificationType(this.id, this.category);

  final String id;
  final NotificationCategory category;

  static NotificationType fromId(String? id) {
    for (final t in values) {
      if (t.id == id) return t;
    }
    return NotificationType.generico;
  }

  /// Icona coerente col design system, usata nel centro notifiche.
  IconData get icon {
    switch (category) {
      case NotificationCategory.market:
        return Icons.storefront_rounded;
      case NotificationCategory.formation:
        return Icons.groups_rounded;
      case NotificationCategory.results:
        return Icons.scoreboard_rounded;
      case NotificationCategory.ranking:
        return Icons.leaderboard_rounded;
      case NotificationCategory.admin:
        return Icons.campaign_rounded;
      case NotificationCategory.reminder:
        return Icons.alarm_rounded;
    }
  }

  Color get color {
    switch (category) {
      case NotificationCategory.market:
        return AppColors.brandBlue;
      case NotificationCategory.formation:
        return AppColors.brandBlue;
      case NotificationCategory.results:
        return AppColors.successInk;
      case NotificationCategory.ranking:
        return AppColors.warning;
      case NotificationCategory.admin:
        return AppColors.brandDark;
      case NotificationCategory.reminder:
        return AppColors.warning;
    }
  }

  String get categoryLabel {
    switch (category) {
      case NotificationCategory.market:
        return 'Mercato';
      case NotificationCategory.formation:
        return 'Formazione';
      case NotificationCategory.results:
        return 'Punteggi';
      case NotificationCategory.ranking:
        return 'Classifica';
      case NotificationCategory.admin:
        return 'Comunicazioni';
      case NotificationCategory.reminder:
        return 'Promemoria';
    }
  }
}
