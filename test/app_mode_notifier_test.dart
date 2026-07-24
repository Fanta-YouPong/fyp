import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/app_mode/app_mode_notifier.dart';

void main() {
  group('inManutenzione', () {
    test('maintenance ed emergencyLock chiudono l\'app', () {
      expect(inManutenzione('maintenance'), isTrue);
      expect(inManutenzione('emergencyLock'), isTrue);
    });

    test('normal e readOnly NON chiudono l\'app', () {
      expect(inManutenzione('normal'), isFalse);
      expect(inManutenzione('readOnly'), isFalse);
    });

    test('una modalità sconosciuta non chiude l\'app (fail-safe)', () {
      // Il notifier normalizza già gli sconosciuti a `normal`, ma la funzione
      // pura deve comunque restare permissiva se le arriva qualcosa di ignoto.
      expect(inManutenzione('qualcosa-di-ignoto'), isFalse);
      expect(inManutenzione(''), isFalse);
    });
  });

  group('appInSolaLettura', () {
    test('solo readOnly è sola lettura', () {
      expect(appInSolaLettura('readOnly'), isTrue);
    });

    test('gli altri stati non lo sono', () {
      expect(appInSolaLettura('normal'), isFalse);
      expect(appInSolaLettura('maintenance'), isFalse);
      expect(appInSolaLettura('emergencyLock'), isFalse);
      expect(appInSolaLettura('ignoto'), isFalse);
    });
  });

  group('modoConBypassAdmin', () {
    test('admin con bypass "vede" normal in manutenzione ed emergenza', () {
      expect(
        modoConBypassAdmin('maintenance', adminBypass: true, isAdmin: true),
        'normal',
      );
      expect(
        modoConBypassAdmin('emergencyLock', adminBypass: true, isAdmin: true),
        'normal',
      );
    });

    test('senza bypass o senza admin resta in manutenzione', () {
      expect(
        modoConBypassAdmin('maintenance', adminBypass: false, isAdmin: true),
        'maintenance',
      );
      expect(
        modoConBypassAdmin('maintenance', adminBypass: true, isAdmin: false),
        'maintenance',
      );
    });

    test('non tocca normal/readOnly', () {
      expect(
        modoConBypassAdmin('normal', adminBypass: true, isAdmin: true),
        'normal',
      );
      expect(
        modoConBypassAdmin('readOnly', adminBypass: true, isAdmin: true),
        'readOnly',
      );
    });
  });
}
