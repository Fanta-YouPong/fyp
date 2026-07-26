import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/account_status/account_status.dart';

void main() {
  final ora = DateTime.utc(2026, 7, 24, 12);

  group('isUserBlockedDetails', () {
    test('riconosce il codice USER_BLOCKED nei details', () {
      expect(isUserBlockedDetails(const {'codice': kUserBlockedCode}), isTrue);
    });

    test('ignora details diversi o non-mappa', () {
      expect(isUserBlockedDetails(const {'codice': 'APP_MODE_BLOCK'}), isFalse);
      expect(isUserBlockedDetails(const {}), isFalse);
      expect(isUserBlockedDetails(null), isFalse);
      expect(isUserBlockedDetails('USER_BLOCKED'), isFalse);
    });
  });

  group('statoModerazioneEffettivo', () {
    test('assente o senza stato ⇒ attivo (fail-safe)', () {
      expect(statoModerazioneEffettivo(null, ora), 'attivo');
      expect(statoModerazioneEffettivo(const {}, ora), 'attivo');
    });

    test('bannato resta bannato', () {
      expect(
        statoModerazioneEffettivo(const {'stato': 'bannato'}, ora),
        'bannato',
      );
    });

    test('sospensione futura sospende, scaduta riattiva', () {
      final futura = {
        'stato': 'sospeso',
        'fineAt': Timestamp.fromDate(ora.add(const Duration(days: 1))),
      };
      final scaduta = {
        'stato': 'sospeso',
        'fineAt': Timestamp.fromDate(ora.subtract(const Duration(days: 1))),
      };
      expect(statoModerazioneEffettivo(futura, ora), 'sospeso');
      expect(statoModerazioneEffettivo(scaduta, ora), 'attivo');
      // Indeterminata (nessuna fine): resta sospeso.
      expect(
        statoModerazioneEffettivo(const {'stato': 'sospeso'}, ora),
        'sospeso',
      );
    });
  });

  group('accountBloccato', () {
    test('sospeso e bannato bloccano, attivo no', () {
      expect(accountBloccato('sospeso'), isTrue);
      expect(accountBloccato('bannato'), isTrue);
      expect(accountBloccato('attivo'), isFalse);
    });
  });

  group('ModerazioneUtente.fromMap', () {
    test('estrae motivo e fineAt (Timestamp)', () {
      final fine = ora.add(const Duration(days: 3));
      final m = ModerazioneUtente.fromMap({
        'stato': 'sospeso',
        'motivo': 'flame',
        'fineAt': Timestamp.fromDate(fine),
      });
      expect(m, isNotNull);
      expect(m!.stato, 'sospeso');
      expect(m.motivo, 'flame');
      // Timestamp.toDate() torna in ora locale: confrontiamo l'ISTANTE, non
      // il flag UTC/local.
      expect(m.fineAt!.isAtSameMomentAs(fine), isTrue);
    });

    test('mappa senza stato ⇒ null', () {
      expect(ModerazioneUtente.fromMap(const {'motivo': 'x'}), isNull);
    });
  });
}
