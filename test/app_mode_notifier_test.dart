import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/app_mode/app_mode_notifier.dart';

/// Lascia scorrere gli eventi degli stream prima di leggere lo stato.
Future<void> _scorri() => Future<void>.delayed(Duration.zero);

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

  group('AppModeNotifier: ascolto agganciato all\'autenticazione', () {
    late StreamController<bool> auth;
    late List<StreamController<Map<String, dynamic>?>> config;
    late AppModeNotifier notifier;

    setUp(() {
      auth = StreamController<bool>();
      config = [];
      notifier = AppModeNotifier(
        autenticato: auth.stream,
        sorgenteConfig: () {
          final c = StreamController<Map<String, dynamic>?>();
          config.add(c);
          return c.stream;
        },
      );
    });

    tearDown(() async {
      notifier.dispose();
      await auth.close();
      for (final c in config) {
        if (!c.isClosed) await c.close();
      }
    });

    test('da sloggati non apre alcun ascolto e resta normal', () async {
      auth.add(false);
      await _scorri();
      expect(config, isEmpty);
      expect(notifier.mode, 'normal');
    });

    test(
      'REGRESSIONE: il login DOPO l\'avvio riceve la manutenzione. '
      'Prima l\'ascolto partiva una volta sola nel costruttore, prendeva '
      'permission-denied da sloggati e lo stream moriva per sempre.',
      () async {
        auth.add(false);
        await _scorri();
        auth.add(true);
        await _scorri();
        expect(config, hasLength(1));

        config.last.add({'mode': 'maintenance', 'titolo': 'Lavori'});
        await _scorri();
        expect(notifier.mode, 'maintenance');
        expect(inManutenzione(notifier.mode), isTrue);
        expect(notifier.titolo, 'Lavori');
      },
    );

    test('notifica i listener al cambio di modalità', () async {
      var avvisi = 0;
      notifier.addListener(() => avvisi++);
      auth.add(true);
      await _scorri();
      config.last.add({'mode': 'maintenance'});
      await _scorri();
      expect(avvisi, 1);

      // Lo stesso valore non deve far ripartire il redirect del router.
      config.last.add({'mode': 'maintenance'});
      await _scorri();
      expect(avvisi, 1);
    });

    test('il logout chiude l\'ascolto e torna al fail-safe normal', () async {
      auth.add(true);
      await _scorri();
      config.last.add({'mode': 'emergencyLock'});
      await _scorri();
      expect(notifier.mode, 'emergencyLock');

      auth.add(false);
      await _scorri();
      expect(notifier.mode, 'normal');
      expect(config.last.hasListener, isFalse);
    });

    test('un nuovo login riapre un ascolto nuovo', () async {
      auth.add(true);
      await _scorri();
      auth.add(false);
      await _scorri();
      auth.add(true);
      await _scorri();
      expect(config, hasLength(2));

      config.last.add({'mode': 'readOnly'});
      await _scorri();
      expect(appInSolaLettura(notifier.mode), isTrue);
    });

    test('errore di lettura ⇒ normal, senza uccidere il notifier', () async {
      auth.add(true);
      await _scorri();
      config.last.add({'mode': 'maintenance'});
      await _scorri();
      config.last.addError(Exception('permission-denied'));
      await _scorri();
      expect(notifier.mode, 'normal');

      // Un accesso successivo deve tornare a funzionare.
      auth.add(false);
      await _scorri();
      auth.add(true);
      await _scorri();
      config.last.add({'mode': 'maintenance'});
      await _scorri();
      expect(notifier.mode, 'maintenance');
    });

    test('modalità sconosciuta e documento assente valgono normal', () async {
      auth.add(true);
      await _scorri();
      config.last.add({'mode': 'qualcosa-di-ignoto'});
      await _scorri();
      expect(notifier.mode, 'normal');

      config.last.add(null);
      await _scorri();
      expect(notifier.mode, 'normal');
    });

    test('legge adminBypass dal documento', () async {
      auth.add(true);
      await _scorri();
      config.last.add({'mode': 'maintenance', 'adminBypass': true});
      await _scorri();
      expect(notifier.adminBypass, isTrue);
      expect(
        modoConBypassAdmin(
          notifier.mode,
          adminBypass: notifier.adminBypass,
          isAdmin: true,
        ),
        'normal',
      );
    });
  });
}
