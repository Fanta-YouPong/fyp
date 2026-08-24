import '../models/app_notification.dart';
import '../models/notification_type.dart';

/// Logica PURA che mappa una notifica alla location go_router di destinazione.
/// Isolata (niente router/auth/Firebase) per essere testabile in unità e per
/// avere un solo punto di verità condiviso da push e centro notifiche.
class NotificationRoute {
  const NotificationRoute._();

  /// Sole location autorizzate come destinazione: mai un percorso arbitrario
  /// ricevuto nel payload.
  /// Le cinque destinazioni della barra in fondo: si raggiungono con `go`,
  /// perché sono rami della shell e sostituirsi a vicenda è il loro modo di
  /// funzionare.
  static const tabRoutes = {
    '/home',
    '/team',
    '/market',
    '/leaderboard',
    '/leghe',
  };

  /// Le pagine a schermo intero FUORI dalla shell: vanno aperte con `push`.
  ///
  /// `/profile` è passato di qui quando ha lasciato la barra. La distinzione
  /// non è cosmetica: `go` su una rotta fuori shell **smonta la shell**, e con
  /// lei la barra, il `PopScope` e il dialogo d'uscita — una notifica
  /// lascerebbe l'utente in una pagina senza navigazione e senza ritorno.
  static const rootRoutes = {
    '/top-players',
    '/calendar',
    '/notifications',
    '/profile',
  };

  static bool consentita(String location) {
    final path = Uri.tryParse(location)?.path ?? location;
    return tabRoutes.contains(path) || rootRoutes.contains(path);
  }

  /// `true` se questa destinazione va aperta SOPRA la shell invece che
  /// sostituendone il ramo. Chi naviga deve chiederlo: le due liste esistono
  /// per essere distinte, non solo per essere unite in un `consentita()`.
  static bool daImpilare(String location) {
    final path = Uri.tryParse(location)?.path ?? location;
    return rootRoutes.contains(path);
  }

  /// Destinazione dai `data` grezzi di un messaggio FCM. `null` se non mappabile.
  static String? daData(Map<String, dynamic> data) {
    final esplicita = data['targetRoute']?.toString();
    if (esplicita != null && consentita(esplicita)) return esplicita;
    final type = NotificationType.fromId(data['type']?.toString());
    return perTipo(type, data['matchdayId']?.toString());
  }

  /// Destinazione da una notifica tipizzata (centro notifiche).
  static String? daNotifica(AppNotification n) {
    if (n.targetRoute != null && consentita(n.targetRoute!)) {
      return n.targetRoute;
    }
    return perTipo(n.type, n.matchdayId);
  }

  static String perTipo(NotificationType type, String? matchdayId) {
    switch (type) {
      case NotificationType.mercatoAperto:
      case NotificationType.mercatoInChiusura:
      case NotificationType.mercatoChiuso:
      case NotificationType.rosaIncompleta:
        return '/market';
      case NotificationType.formazioneAperta:
      case NotificationType.formazioneMancante:
      case NotificationType.formazioneScadenza:
      case NotificationType.formazioneSalvata:
      case NotificationType.formazioneChiusa:
        return '/team';
      case NotificationType.punteggiPubblicati:
      case NotificationType.giornataCalcolata:
        // Dettaglio della giornata: la vista squadra accetta ?giornata=. Senza
        // id, il calendario è la destinazione reale più vicina.
        return (matchdayId != null && matchdayId.isNotEmpty)
            ? '/team?giornata=$matchdayId'
            : '/calendar';
      case NotificationType.classificaAggiornata:
        return '/leaderboard';
      case NotificationType.comunicazioneAdmin:
      case NotificationType.promemoria:
      case NotificationType.generico:
        // Nessuna schermata di dettaglio dedicata: l'apertura dell'app basta.
        return '/home';
    }
  }
}
