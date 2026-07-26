import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/account_status/account_status.dart';
import 'package:fyp/core/app_mode/app_mode_errors.dart';
import 'package:fyp/core/services/market_service.dart';

void main() {
  group('isAppModeBlockDetails', () {
    test('riconosce il codice di blocco nei details', () {
      expect(
        isAppModeBlockDetails(const {'codice': kAppModeBlockCode}),
        isTrue,
      );
    });

    test('ignora details senza il codice giusto', () {
      expect(isAppModeBlockDetails(const {'codice': 'ALTRO'}), isFalse);
      expect(isAppModeBlockDetails(const {'foo': 'bar'}), isFalse);
      expect(isAppModeBlockDetails(const <String, dynamic>{}), isFalse);
    });

    test('è robusto a details non-mappa o nulli', () {
      expect(isAppModeBlockDetails(null), isFalse);
      expect(isAppModeBlockDetails('APP_MODE_BLOCK'), isFalse);
      expect(isAppModeBlockDetails(42), isFalse);
    });
  });

  group('rosterSaveErrorMessage', () {
    test('un account bloccato ha la precedenza assoluta', () {
      expect(
        rosterSaveErrorMessage(
          'failed-precondition',
          'Mercato chiuso.',
          const {'codice': kUserBlockedCode},
        ),
        kUserBlockedMessage,
      );
    });

    test('la sospensione da modalità operativa ha la precedenza', () {
      expect(
        rosterSaveErrorMessage(
          'failed-precondition',
          'Mercato chiuso.',
          const {'codice': kAppModeBlockCode},
        ),
        kAppModeBlockMessage,
      );
    });

    test('mantiene il fallback di rete', () {
      expect(
        rosterSaveErrorMessage('unavailable', 'technical transport error'),
        'Server non raggiungibile. Controlla la connessione e riprova.',
      );
    });

    test('mostra il motivo del validatore su failed-precondition', () {
      expect(
        rosterSaveErrorMessage('failed-precondition', 'Budget superato.'),
        'Budget superato.',
      );
    });

    test('fallback generico senza messaggio', () {
      expect(
        rosterSaveErrorMessage('internal', null),
        'Salvataggio della rosa non riuscito. Riprova.',
      );
    });
  });
}
