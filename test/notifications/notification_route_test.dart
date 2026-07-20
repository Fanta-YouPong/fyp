import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/features/notifications/models/notification_type.dart';
import 'package:fyp/features/notifications/services/notification_route.dart';

void main() {
  group('NotificationRoute.perTipo', () {
    test('mercato e rosa incompleta → /market', () {
      expect(
        NotificationRoute.perTipo(NotificationType.mercatoAperto, null),
        '/market',
      );
      expect(
        NotificationRoute.perTipo(NotificationType.rosaIncompleta, null),
        '/market',
      );
    });

    test('formazione → /team', () {
      expect(
        NotificationRoute.perTipo(NotificationType.formazioneScadenza, null),
        '/team',
      );
    });

    test('punteggi con matchday → dettaglio giornata, senza → calendario', () {
      expect(
        NotificationRoute.perTipo(NotificationType.punteggiPubblicati, 'g05'),
        '/team?giornata=g05',
      );
      expect(
        NotificationRoute.perTipo(NotificationType.giornataCalcolata, null),
        '/calendar',
      );
    });

    test('classifica → /leaderboard', () {
      expect(
        NotificationRoute.perTipo(NotificationType.classificaAggiornata, null),
        '/leaderboard',
      );
    });

    test('admin/promemoria/generico → /home (nessun dettaglio dedicato)', () {
      expect(
        NotificationRoute.perTipo(NotificationType.comunicazioneAdmin, null),
        '/home',
      );
      expect(
        NotificationRoute.perTipo(NotificationType.generico, null),
        '/home',
      );
    });
  });

  group('NotificationRoute.daData', () {
    test('type sconosciuto → /home, mai null (resta apribile)', () {
      expect(NotificationRoute.daData({'type': 'ignoto'}), '/home');
    });

    test('targetRoute esplicito consentito vince', () {
      expect(
        NotificationRoute.daData({
          'type': 'market_open',
          'targetRoute': '/leaderboard',
        }),
        '/leaderboard',
      );
    });

    test('targetRoute arbitrario NON consentito viene ignorato', () {
      // Un percorso non nell'allowlist non deve dirottare la navigazione.
      final dest = NotificationRoute.daData({
        'type': 'market_open',
        'targetRoute': '/percorso/arbitrario',
      });
      expect(dest, '/market'); // ricade sul tipo
    });

    test('consentita accetta le rotte reali e rifiuta le altre', () {
      expect(NotificationRoute.consentita('/team'), isTrue);
      expect(NotificationRoute.consentita('/team?giornata=g1'), isTrue);
      expect(NotificationRoute.consentita('/notifications'), isTrue);
      expect(NotificationRoute.consentita('/inesistente'), isFalse);
    });
  });
}
