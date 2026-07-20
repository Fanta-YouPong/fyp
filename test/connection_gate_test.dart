import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/services/connectivity_notifier.dart';
import 'package:fyp/core/widgets/connection_gate.dart';

/// `Connectivity` finta: decide quali interfacce risultano attive, senza
/// toccare i platform channel.
class _FakeConnectivity implements Connectivity {
  _FakeConnectivity(this.risultati);

  List<ConnectivityResult> risultati;

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => risultati;

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      const Stream.empty();

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ConnectivityNotifier _notifier({
  required List<ConnectivityResult> interfacce,
  required bool sondaOk,
}) => ConnectivityNotifier(
  connectivity: _FakeConnectivity(interfacce),
  sonda: () async => sondaOk,
  // Nei test non serve la riverifica periodica: lascerebbe timer pendenti.
  intervalloRiverifica: const Duration(days: 1),
);

void main() {
  group('ConnectivityNotifier', () {
    test('nessuna interfaccia => offline, senza nemmeno sondare', () async {
      var sondata = false;
      final n = ConnectivityNotifier(
        connectivity: _FakeConnectivity([ConnectivityResult.none]),
        sonda: () async {
          sondata = true;
          return true;
        },
        intervalloRiverifica: const Duration(days: 1),
      );
      addTearDown(n.dispose);

      await n.verifica();

      expect(n.stato, StatoConnessione.offline);
      // Senza interfaccia la sonda è lavoro sprecato: costa una risoluzione
      // DNS per confermare ciò che si sa già.
      expect(sondata, isFalse);
    });

    test('interfaccia attiva ma Internet irraggiungibile => offline', () async {
      // È il caso che il solo connectivity_plus non vedeva: hotspot senza
      // credito, captive portal, router giù. L'app risultava online.
      final n = _notifier(
        interfacce: [ConnectivityResult.wifi],
        sondaOk: false,
      );
      addTearDown(n.dispose);

      await n.verifica();

      expect(n.stato, StatoConnessione.offline);
      expect(n.deveBloccare, isTrue);
    });

    test('interfaccia attiva e Internet raggiungibile => online', () async {
      final n = _notifier(
        interfacce: [ConnectivityResult.mobile],
        sondaOk: true,
      );
      addTearDown(n.dispose);

      await n.verifica();

      expect(n.stato, StatoConnessione.online);
      expect(n.deveBloccare, isFalse);
    });

    test('prima della verifica non blocca nulla', () async {
      // Altrimenti ogni avvio mostrerebbe un lampo di schermata offline.
      final n = _notifier(interfacce: [ConnectivityResult.wifi], sondaOk: true);
      addTearDown(n.dispose);

      expect(n.stato, StatoConnessione.sconosciuto);
      expect(n.deveBloccare, isFalse);
    });
  });

  group('ConnectionGate', () {
    testWidgets('online: il contenuto resta visibile e usabile', (
      tester,
    ) async {
      final n = _notifier(interfacce: [ConnectivityResult.wifi], sondaOk: true);
      addTearDown(n.dispose);
      await n.verifica();

      await tester.pumpWidget(
        MaterialApp(
          home: ConnectionGate(
            notifier: n,
            child: const Scaffold(body: Text('contenuto')),
          ),
        ),
      );

      expect(find.text('contenuto'), findsOneWidget);
      expect(find.text('Nessuna connessione'), findsNothing);
    });

    testWidgets('offline: blocca con schermata dedicata e Riprova', (
      tester,
    ) async {
      final n = _notifier(
        interfacce: [ConnectivityResult.wifi],
        sondaOk: false,
      );
      await n.verifica();

      await tester.pumpWidget(
        MaterialApp(
          home: ConnectionGate(
            notifier: n,
            child: const Scaffold(body: Text('contenuto')),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Nessuna connessione'), findsOneWidget);
      expect(find.text('Riprova'), findsOneWidget);
      // Il contenuto resta MONTATO sotto - così stato e sessione sopravvivono
      // - ma coperto da una superficie opaca.
      expect(find.text('contenuto'), findsOneWidget);

      // Dentro il corpo del test, non in addTearDown: restando offline la
      // riverifica periodica lascia un timer pendente, e il controllo degli
      // invarianti di flutter_test gira PRIMA dei tearDown.
      n.dispose();
    });

    testWidgets('al ritorno della linea la schermata sparisce da sola', (
      tester,
    ) async {
      final fake = _FakeConnectivity([ConnectivityResult.wifi]);
      var internet = false;
      final n = ConnectivityNotifier(
        connectivity: fake,
        sonda: () async => internet,
        intervalloRiverifica: const Duration(days: 1),
      );
      addTearDown(n.dispose);
      await n.verifica();

      await tester.pumpWidget(
        MaterialApp(
          home: ConnectionGate(
            notifier: n,
            child: const Scaffold(body: Text('contenuto')),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Nessuna connessione'), findsOneWidget);

      // Torna la linea e l'utente tocca "Riprova".
      internet = true;
      await tester.tap(find.text('Riprova'));
      await tester.pumpAndSettle();

      expect(find.text('Nessuna connessione'), findsNothing);
      expect(find.text('contenuto'), findsOneWidget);
    });
  });
}
