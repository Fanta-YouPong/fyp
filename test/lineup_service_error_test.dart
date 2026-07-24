import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/account_status/account_status.dart';
import 'package:fyp/core/app_mode/app_mode_errors.dart';
import 'package:fyp/core/models/schieramento_window.dart';
import 'package:fyp/features/team/services/lineup_service.dart';

void main() {
  group('lineupSaveErrorMessage', () {
    test('un account bloccato ha la precedenza assoluta', () {
      expect(
        lineupSaveErrorMessage(
          'failed-precondition',
          'Il tuo account è sospeso o bloccato.',
          const {'codice': kUserBlockedCode},
        ),
        kUserBlockedMessage,
      );
    });

    test('la sospensione da modalità operativa ha la precedenza', () {
      expect(
        lineupSaveErrorMessage(
          'failed-precondition',
          "L'app è temporaneamente in sola lettura o manutenzione.",
          const {'codice': kAppModeBlockCode},
        ),
        kAppModeBlockMessage,
      );
    });

    test('modalità operativa vince anche su un messaggio da finestra chiusa',
        () {
      // details ha la precedenza: non deve essere scambiato per attesa calcolo.
      expect(
        lineupSaveErrorMessage(
          'failed-precondition',
          'La giornata target non è aperta (stato: programmata).',
          const {'codice': kAppModeBlockCode},
        ),
        kAppModeBlockMessage,
      );
    });

    test('traduce il rifiuto tecnico per finestra chiusa', () {
      // Con la nuova regola una giornata `programmata` non e' un motivo di
      // rifiuto: se il server rifiuta e' perche' la deadline e' passata.
      expect(
        lineupSaveErrorMessage(
          'failed-precondition',
          'La giornata target non è aperta (stato: programmata).',
        ),
        kLineupWaitingCalcMessage,
      );
    });

    test('traduce il rifiuto tecnico di finestra bloccata', () {
      expect(
        lineupSaveErrorMessage(
          'failed-precondition',
          'Lineup blocked: target window is closed.',
        ),
        kLineupWaitingCalcMessage,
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
