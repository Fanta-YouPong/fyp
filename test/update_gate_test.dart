import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/app_mode/app_mode_notifier.dart';
import 'package:fyp/core/app_mode/update_gate_notifier.dart';
import 'package:fyp/core/app_mode/update_requirement.dart';
import 'package:fyp/core/constants/environment.dart';
import 'package:fyp/core/constants/store_links.dart';
import 'package:fyp/features/update/update_gate.dart';
import 'package:fyp/features/update/update_required_page.dart';

DatiPacchetto pacchetto({
  String versione = '1.0.0',
  String build = '3',
  String packageName = kAndroidPackageProd,
  PiattaformaStore piattaforma = PiattaformaStore.android,
}) => (
  versione: versione,
  build: build,
  packageName: packageName,
  piattaforma: piattaforma,
);

/// Banco di prova: un [AppModeNotifier] pilotato a mano, con gli stessi stream
/// che in produzione arrivano da Firebase.
class Banco {
  Banco()
    : autenticato = StreamController<bool>.broadcast(),
      config = StreamController<Map<String, dynamic>?>.broadcast() {
    appMode = AppModeNotifier(
      autenticato: autenticato.stream,
      sorgenteConfig: () => config.stream,
    );
  }

  final StreamController<bool> autenticato;
  final StreamController<Map<String, dynamic>?> config;
  late final AppModeNotifier appMode;

  /// Lettura RIUSCITA del documento remoto.
  ///
  /// Si attendono MICROTASK, non `Future.delayed`: quest'ultimo passa da un
  /// Timer, e sotto l'orologio finto di `testWidgets` un timer scatta solo se
  /// qualcuno pompa un frame — cosa che qui non succede, e il test resterebbe
  /// appeso. La consegna degli eventi di uno stream e' invece un microtask.
  Future<void> documento(Map<String, dynamic>? dati) async {
    autenticato.add(true);
    await _giro();
    config.add(dati);
    await _giro();
  }

  /// Il documento non arriva mai: politica non validabile.
  Future<void> nessunaLettura() => _giro();

  Future<void> _giro() async {
    for (var i = 0; i < 4; i++) {
      await Future<void>.microtask(() {});
    }
  }

  Future<void> chiudi() async {
    appMode.dispose();
    await autenticato.close();
    await config.close();
  }
}

Future<UpdateGateNotifier> gateCon(
  Banco banco, {
  DatiPacchetto? installato,
  Duration budget = const Duration(seconds: 2),
  Future<DatiPacchetto> Function()? lettura,
}) async {
  final gate = UpdateGateNotifier(
    appMode: banco.appMode,
    leggiPacchetto: lettura ?? () async => installato ?? pacchetto(),
    budget: budget,
  );
  await gate.avvia();
  return gate;
}

void main() {
  // ------------------------------------------------------------------
  // La tabella delle decisioni, caso per caso.
  //
  // Requisito: l'impossibilità di validare la politica di versione minima NON
  // deve creare un blocco. Da qui la regola unica — si blocca solo su una
  // soglia letta IN QUESTA SESSIONE.
  // ------------------------------------------------------------------
  group('tabella delle decisioni', () {
    test('1 · lettura riuscita, versione sotto il minimo ⇒ BLOCCA', () async {
      final b = Banco();
      final gate = await gateCon(b, installato: pacchetto(versione: '1.0.0'));
      await b.documento({'mode': 'normal', 'minVersion': '2.0.0'});

      expect(gate.deveAggiornare, isTrue);

      gate.dispose();
      await b.chiudi();
    });

    test('2 · lettura riuscita, versione uguale al minimo ⇒ passa', () async {
      final b = Banco();
      final gate = await gateCon(b, installato: pacchetto(versione: '2.0.0'));
      await b.documento({'mode': 'normal', 'minVersion': '2.0.0'});

      expect(gate.deveAggiornare, isFalse);

      gate.dispose();
      await b.chiudi();
    });

    test('3 · lettura riuscita, versione superiore ⇒ passa', () async {
      final b = Banco();
      final gate = await gateCon(b, installato: pacchetto(versione: '3.1.0'));
      await b.documento({'mode': 'normal', 'minVersion': '2.0.0'});

      expect(gate.deveAggiornare, isFalse);

      gate.dispose();
      await b.chiudi();
    });

    test('4 · documento mai letto ⇒ passa (fail open)', () async {
      final b = Banco();
      final gate = await gateCon(b, installato: pacchetto(versione: '0.0.1'));
      await b.nessunaLettura();

      expect(gate.requisito, isNull, reason: 'nessuna soglia conosciuta');
      expect(gate.deveAggiornare, isFalse);

      gate.dispose();
      await b.chiudi();
    });

    test('5 · lettura riuscita che NON chiede nulla ⇒ passa', () async {
      final b = Banco();
      final gate = await gateCon(b, installato: pacchetto(versione: '0.0.1'));
      await b.documento({'mode': 'normal'});

      expect(gate.deveAggiornare, isFalse);

      gate.dispose();
      await b.chiudi();
    });

    test(
      '6 · una soglia già vista, ma non più validabile, NON blocca',
      () async {
        // È il cuore del fail open stretto, ed è il caso che prima falliva.
        // Una soglia vista una volta non autorizza a bloccare per sempre: al
        // logout il documento torna illeggibile — `config/{docId}` richiede
        // `isSignedIn()` — e da quel momento la politica corrente non è più
        // validabile.
        //
        // Bloccare lo stesso significherebbe che chi perde la sessione resta
        // fuori senza poter mai ricevere il ritiro della soglia, perché anche
        // il ritiro passa da quella stessa lettura.
        final b = Banco();
        final gate = await gateCon(b, installato: pacchetto(versione: '1.0.0'));

        await b.documento({'mode': 'normal', 'minVersion': '2.0.0'});
        expect(gate.deveAggiornare, isTrue, reason: 'soglia validata adesso');

        b.autenticato.add(false);
        await b.nessunaLettura();

        expect(
          gate.requisito,
          isNull,
          reason: 'senza lettura non si conosce alcuna politica',
        );
        expect(
          gate.deveAggiornare,
          isFalse,
          reason: 'non si blocca su una politica non validabile',
        );

        gate.dispose();
        await b.chiudi();
      },
    );

    test('7 · l\'admin ritira la soglia ⇒ il blocco si toglie', () async {
      final b = Banco();
      final gate = await gateCon(b, installato: pacchetto(versione: '1.0.0'));

      await b.documento({'mode': 'normal', 'minVersion': '2.0.0'});
      expect(gate.deveAggiornare, isTrue);

      await b.documento({'mode': 'normal'});
      expect(gate.deveAggiornare, isFalse);

      gate.dispose();
      await b.chiudi();
    });

    test('8 · configurazione malformata ⇒ passa', () async {
      final b = Banco();
      final gate = await gateCon(b, installato: pacchetto(versione: '0.0.1'));
      await b.documento({
        'mode': 'normal',
        'minVersion': 'prossimamente',
        'minBuild': 'presto',
      });

      expect(gate.requisito, isNull);
      expect(gate.deveAggiornare, isFalse);

      gate.dispose();
      await b.chiudi();
    });

    test('9 · documento senza campi di versione ⇒ passa', () async {
      final b = Banco();
      final gate = await gateCon(b, installato: pacchetto(versione: '0.0.1'));
      await b.documento({'mode': 'normal', 'titolo': 'Manutenzione'});

      expect(gate.deveAggiornare, isFalse);

      gate.dispose();
      await b.chiudi();
    });

    test('10 · nessun indirizzo di store: blocca, ma senza pulsante', () async {
      // Su beta l'indirizzo di prod porterebbe a un'app diversa, quindi non se
      // ne offre nessuno. Il blocco resta: manca la via, non il motivo.
      final b = Banco();
      final gate = await gateCon(
        b,
        installato: pacchetto(
          versione: '1.0.0',
          packageName: '$kAndroidPackageProd$kBetaPackageSuffix',
        ),
      );
      await b.documento({'mode': 'normal', 'minBuild': 99});

      expect(gate.deveAggiornare, isTrue);
      expect(gate.indirizzo, isNull);

      gate.dispose();
      await b.chiudi();
    });

    test(
      '11 · su web non blocca mai: non c\'è uno store dove mandare',
      () async {
        final b = Banco();
        final gate = await gateCon(
          b,
          installato: pacchetto(
            versione: '0.1.0',
            piattaforma: PiattaformaStore.altra,
          ),
        );
        await b.documento({'mode': 'normal', 'minVersion': '9.9.9'});

        expect(gate.deveAggiornare, isFalse);

        gate.dispose();
        await b.chiudi();
      },
    );
  });

  group('lettura del pacchetto', () {
    test('finché non si sa che versione si ha, non si blocca', () async {
      // Il guardiano è il `_pronto &&`: senza, il muro comparirebbe per un
      // istante sopra l'app già scoperta.
      final b = Banco();
      final apri = Completer<DatiPacchetto>();
      final gate = UpdateGateNotifier(
        appMode: b.appMode,
        leggiPacchetto: () => apri.future,
        budget: const Duration(seconds: 30),
      );

      final avvio = gate.avvia();
      await b.documento({'mode': 'normal', 'minVersion': '9.9.9'});

      expect(gate.initialized, isFalse);
      expect(gate.deveAggiornare, isFalse);

      apri.complete(pacchetto(versione: '1.0.0'));
      await avvio;
      expect(gate.deveAggiornare, isTrue);

      gate.dispose();
      await b.chiudi();
    });

    test('una lettura che non risponde sblocca comunque l\'avvio', () async {
      final b = Banco();
      final gate = await gateCon(
        b,
        lettura: () => Completer<DatiPacchetto>().future,
        budget: const Duration(milliseconds: 40),
      );
      await b.documento({'mode': 'normal', 'minVersion': '9.9.9'});

      expect(gate.initialized, isTrue, reason: 'l\'avvio non resta appeso');
      expect(gate.deveAggiornare, isFalse, reason: 'versione ignota, passa');

      gate.dispose();
      await b.chiudi();
    });

    test('la beta non è bloccata dal proprio suffisso', () async {
      final b = Banco();
      final gate = await gateCon(
        b,
        installato: pacchetto(versione: '2.0.0-beta', build: '10'),
      );
      await b.documento({'mode': 'normal', 'minVersion': '2.0.0'});

      expect(gate.deveAggiornare, isFalse);

      gate.dispose();
      await b.chiudi();
    });

    test('la soglia di build decide anche a versione buona', () async {
      // `minBuild` è versionCode su Android e CFBundleVersion su iOS: entrambi
      // derivano dallo stesso `+N` di pubspec.yaml.
      final b = Banco();
      final gate = await gateCon(
        b,
        installato: pacchetto(versione: '2.0.0', build: '9'),
      );
      await b.documento({
        'mode': 'normal',
        'minVersion': '2.0.0',
        'minBuild': 10,
      });

      expect(gate.deveAggiornare, isTrue);

      gate.dispose();
      await b.chiudi();
    });
  });

  group('UpdateGate', () {
    testWidgets('versione buona: l\'app resta intatta', (tester) async {
      final b = Banco();
      final gate = await gateCon(b);
      await b.documento({'mode': 'normal'});

      await tester.pumpWidget(
        MaterialApp(
          home: UpdateGate(
            notifier: gate,
            child: const Scaffold(body: Center(child: Text('APP'))),
          ),
        ),
      );

      expect(find.text('APP'), findsOneWidget);
      expect(find.byType(UpdateRequiredPage), findsNothing);

      gate.dispose();
      await b.chiudi();
    });

    testWidgets('versione vecchia: il muro copre tutto', (tester) async {
      final b = Banco();
      final gate = await gateCon(b, installato: pacchetto(versione: '0.9.0'));
      await b.documento({'mode': 'normal', 'minVersion': '1.0.0'});

      await tester.pumpWidget(
        MaterialApp(
          home: UpdateGate(
            notifier: gate,
            child: const Scaffold(body: Center(child: Text('APP'))),
          ),
        ),
      );

      expect(find.byType(UpdateRequiredPage), findsOneWidget);
      expect(find.text('Aggiorna ora'), findsOneWidget);
      // L'app resta montata sotto: nessuno stato viene perso.
      expect(find.text('APP'), findsOneWidget);

      gate.dispose();
      await b.chiudi();
    });

    testWidgets('nessun tocco arriva all\'app coperta', (tester) async {
      final b = Banco();
      final gate = await gateCon(b, installato: pacchetto(versione: '0.9.0'));
      await b.documento({'mode': 'normal', 'minVersion': '1.0.0'});

      var tocchi = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: UpdateGate(
            notifier: gate,
            child: Scaffold(
              body: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => tocchi++,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      );

      expect(gate.deveAggiornare, isTrue);
      await tester.tapAt(const Offset(10, 10));
      await tester.pump();

      expect(tocchi, 0, reason: 'il muro non è un velo');

      gate.dispose();
      await b.chiudi();
    });

    testWidgets('l\'app coperta sparisce anche per i lettori di schermo', (
      tester,
    ) async {
      final b = Banco();
      final gate = await gateCon(b, installato: pacchetto(versione: '0.9.0'));
      await b.documento({'mode': 'normal', 'minVersion': '1.0.0'});

      await tester.pumpWidget(
        MaterialApp(
          home: UpdateGate(
            notifier: gate,
            child: const Scaffold(body: Text('contenuto sotto')),
          ),
        ),
      );

      // Resta montato — sotto non si smonta nulla — ma non deve esistere per
      // l'accessibilità, altrimenti un lettore di schermo continuerebbe a
      // leggere e ad attivare ciò che per tutti gli altri è coperto.
      expect(find.text('contenuto sotto'), findsOneWidget);
      expect(find.bySemanticsLabel('contenuto sotto'), findsNothing);

      gate.dispose();
      await b.chiudi();
    });
  });

  group('UpdateRequiredPage', () {
    Future<void> monta(
      WidgetTester tester, {
      String? indirizzo,
      required ApriIndirizzo apri,
    }) async {
      // Un telefono vero: nella vista di prova 800×600 il pulsante finirebbe
      // sotto la piega.
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: UpdateRequiredPage(
            indirizzoStore: indirizzo,
            versioneInstallata: '1.0.0+3',
            apri: apri,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('la CTA apre lo store', (tester) async {
      final aperti = <String>[];
      await monta(
        tester,
        indirizzo: 'https://play.google.com/x',
        apri: (u) async {
          aperti.add(u);
          return true;
        },
      );

      await tester.tap(find.byKey(UpdateRequiredPage.ctaKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(aperti, ['https://play.google.com/x']);
    });

    testWidgets('se lo store non si apre, l\'indirizzo finisce negli appunti', (
      tester,
    ) async {
      String? copiato;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copiato = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );

      await monta(
        tester,
        indirizzo: 'https://play.google.com/x',
        apri: (_) async => false,
      );

      await tester.tap(find.byKey(UpdateRequiredPage.ctaKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(copiato, 'https://play.google.com/x');

      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });

    testWidgets('senza indirizzo non c\'è alcun pulsante morto', (
      tester,
    ) async {
      await monta(tester, apri: (_) async => true);

      expect(find.byKey(UpdateRequiredPage.ctaKey), findsNothing);
      expect(find.byKey(UpdateRequiredPage.copiaKey), findsNothing);
      expect(find.textContaining('Apri lo store'), findsOneWidget);
      // La versione installata resta scritta: serve al supporto.
      expect(find.textContaining('1.0.0+3'), findsOneWidget);
    });

    testWidgets('testi predefiniti e riquadro novità solo se ci sono', (
      tester,
    ) async {
      await monta(tester, apri: (_) async => true);
      await tester.pumpAndSettle();
      expect(find.text(UpdateRequiredPage.titoloPredefinito), findsOneWidget);
      expect(find.byKey(UpdateRequiredPage.novitaKey), findsNothing);

      await tester.pumpWidget(
        const MaterialApp(
          home: UpdateRequiredPage(
            titolo: 'Arriva la 2.1',
            novita: ['Fasce colorate', 'Regolamento interattivo'],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Arriva la 2.1'), findsOneWidget);
      expect(find.byKey(UpdateRequiredPage.novitaKey), findsOneWidget);
      expect(find.text('Regolamento interattivo'), findsOneWidget);
    });

    testWidgets('sta in un telefono piccolo senza traboccare', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: UpdateRequiredPage(
            indirizzoStore: 'https://play.google.com/x',
            versioneInstallata: '2.0.0+1',
            novita: List.generate(6, (i) => 'Novità numero ${i + 1}'),
            apri: (_) async => true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.byKey(UpdateRequiredPage.ctaKey),
        100,
      );
      expect(find.byKey(UpdateRequiredPage.ctaKey), findsOneWidget);
    });
  });
}
