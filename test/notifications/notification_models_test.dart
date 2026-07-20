import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/features/notifications/models/app_notification.dart';
import 'package:fyp/features/notifications/models/notification_preferences.dart';
import 'package:fyp/features/notifications/models/notification_type.dart';

void main() {
  group('NotificationType', () {
    test('fromId riconosce gli id stabili', () {
      expect(
        NotificationType.fromId('market_open'),
        NotificationType.mercatoAperto,
      );
      expect(
        NotificationType.fromId('scores_published'),
        NotificationType.punteggiPubblicati,
      );
    });

    test('un id sconosciuto o nullo diventa generico, non lancia', () {
      expect(
        NotificationType.fromId('tipo_del_futuro'),
        NotificationType.generico,
      );
      expect(NotificationType.fromId(null), NotificationType.generico);
    });
  });

  group('AppNotification.fromMap tollerante', () {
    test('payload completo', () {
      final n = AppNotification.fromMap('n1', {
        'type': 'market_open',
        'title': 'Mercato aperto',
        'body': 'Componi la rosa',
        'createdAt': 1000,
        'isRead': false,
        'matchdayId': 'g03',
      });
      expect(n.id, 'n1');
      expect(n.type, NotificationType.mercatoAperto);
      expect(n.title, 'Mercato aperto');
      expect(n.isRead, isFalse);
      expect(n.matchdayId, 'g03');
      expect(n.createdAt, DateTime.fromMillisecondsSinceEpoch(1000));
    });

    test('payload incompleto: niente crash, fallback sensati', () {
      final n = AppNotification.fromMap('n2', {});
      expect(n.type, NotificationType.generico);
      expect(n.title, '');
      expect(n.body, '');
      expect(n.isRead, isFalse);
      // createdAt mancante ⇒ epoch 0 (ordina in fondo, non "adesso").
      expect(n.createdAt, DateTime.fromMillisecondsSinceEpoch(0));
    });

    test('type sconosciuto resta mostrabile come generico', () {
      final n = AppNotification.fromMap('n3', {
        'type': 'roba_nuova',
        'title': 'Novità',
      });
      expect(n.type, NotificationType.generico);
      expect(n.title, 'Novità');
    });

    test('isRead deriva anche da readAt se il flag manca', () {
      final n = AppNotification.fromMap('n4', {'readAt': 5000});
      expect(n.isRead, isTrue);
    });
  });

  group('NotificationPreferences', () {
    test('default: generale spento, categorie tutte attive', () {
      final p = NotificationPreferences.defaults();
      expect(p.enabled, isFalse);
      for (final c in NotificationCategory.values) {
        expect(p.isCategoryEnabled(c), isTrue);
      }
    });

    test('disattivare il generale conserva le categorie', () {
      final p = NotificationPreferences(
        enabled: true,
        categories: {for (final c in NotificationCategory.values) c: true}
          ..[NotificationCategory.ranking] = false,
      );
      final spento = p.copyWith(enabled: false);
      expect(spento.enabled, isFalse);
      // Le categorie restano identiche (ripristinabili).
      expect(spento.isCategoryEnabled(NotificationCategory.ranking), isFalse);
      expect(spento.isCategoryEnabled(NotificationCategory.market), isTrue);
    });

    test('toUserMergeMap scrive solo i campi delle preferenze', () {
      final map = NotificationPreferences.defaults()
          .copyWith(enabled: true)
          .toUserMergeMap();
      expect(map.keys.toSet(), {'notificationsEnabled', 'notificationPrefs'});
      expect(map['notificationsEnabled'], isTrue);
      expect((map['notificationPrefs'] as Map)['market'], isTrue);
    });

    test('fromUserMap tollera campi mancanti', () {
      final p = NotificationPreferences.fromUserMap({});
      expect(p.enabled, isFalse);
      expect(p.isCategoryEnabled(NotificationCategory.formation), isTrue);
    });
  });
}
