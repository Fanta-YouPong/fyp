import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/features/team/services/lineup_service.dart';

void main() {
  const notOpenMessage =
      'Le formazioni non sono ancora aperte. Potrai schierare la tua squadra '
      'quando verrà aperta la prossima giornata.';

  group('lineupSaveErrorMessage', () {
    test('traduce il rifiuto tecnico per target programmata', () {
      expect(
        lineupSaveErrorMessage(
          'failed-precondition',
          'La giornata target non è aperta (stato: programmata).',
        ),
        notOpenMessage,
      );
    });

    test('traduce il rifiuto tecnico di finestra bloccata', () {
      expect(
        lineupSaveErrorMessage(
          'failed-precondition',
          'Lineup blocked: target window is closed.',
        ),
        notOpenMessage,
      );
    });

    test('non nasconde altre validazioni failed-precondition', () {
      expect(
        lineupSaveErrorMessage(
          'failed-precondition',
          'La formazione deve avere 11 titolari.',
        ),
        'La formazione deve avere 11 titolari.',
      );
    });

    test('mantiene il fallback di rete', () {
      expect(
        lineupSaveErrorMessage('unavailable', 'technical transport error'),
        'Server non raggiungibile. Controlla la connessione e riprova.',
      );
    });

    test('mantiene il fallback generico senza messaggio', () {
      expect(
        lineupSaveErrorMessage('internal', null),
        'Salvataggio della formazione non riuscito. Riprova.',
      );
    });
  });
}
