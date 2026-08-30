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

/// Archivio in memoria: stessa semantica di quello su disco, senza il canale
/// di piattaforma.
class ArchivioFinto implements ArchivioRequisito {
  ArchivioFinto([this.contenuto]);

  UpdateRequirement? contenuto;
  int scritture = 0;
  bool esplode = false;

  @override
  Future<UpdateRequirement?> leggi() async {
    if (esplode) throw StateError('disco non disponibile');
    return contenuto;
  }

  @override
  Future<void> scrivi(UpdateRequirement? requisito) async {
    scritture++;
    contenuto = requisito;
  }
}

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

({
  AppModeNotifier appMode,
  StreamController<bool> autenticato,
  StreamController<Map<String, dynamic>?> config,
})
montaAppMode() {
  final autenticato = StreamController<bool>.broadcast();
  final config = StreamController<Map<String, dynamic>?>.broadcast();
  final appMode = AppModeNotifier(
    autenticato: autenticato.stream,
    sorgenteConfig: () => config.stream,
  );
  return (appMode: appMode, autenticato: autenticato, config: config);
}

void main() {
  group('UpdateGateNotifier', () {
    test('senza requisito non blocca nulla', () async {
      final m = montaAppMode();
      final gate = UpdateGateNotifier(
        appMode: m.appMode,
        leggiPacchetto: () async => pacchetto(),
        archivio: ArchivioFinto(),
      );

      await gate.avvia();

      expect(gate.initialized, isTrue);
      expect(gate.deveAggiornare, isFalse);

      gate.dispose();
      m.appMode.dispose();
      await m.autenticato.close();
      await m.config.close();
    });

    test(
      'la copia su disco blocca già prima di qualunque lettura remota',
      () async {
        // È il caso che giustifica la copia: da sloggati `config/{docId}` non è
        // leggibile, quindi senza memoria locale il muro non comparirebbe.
        final m = montaAppMode();
        final gate = UpdateGateNotifier(
          appMode: m.appMode,
          leggiPacchetto: () async => pacchetto(versione: '1.0.0', build: '3'),
          archivio: ArchivioFinto(const UpdateRequirement(minVersion: '2.0.0')),
        );

        await gate.avvia();

        expect(gate.deveAggiornare, isTrue);
        expect(gate.indirizzo, isNotNull, reason: 'prod ha una scheda su Play');
        expect(gate.versioneInstallata, '1.0.0+3');

        gate.dispose();
        m.appMode.dispose();
        await m.autenticato.close();
        await m.config.close();
      },
    );

    test('il documento arriva e blocca, e viene ricordato su disco', () async {
      final m = montaAppMode();
      final archivio = ArchivioFinto();
      final gate = UpdateGateNotifier(
        appMode: m.appMode,
        leggiPacchetto: () async => pacchetto(build: '3'),
        archivio: archivio,
      );
      await gate.avvia();
      expect(gate.deveAggiornare, isFalse);

      m.autenticato.add(true);
      await Future<void>.delayed(Duration.zero);
      m.config.add({'mode': 'normal', 'minBuild': 9});
      await Future<void>.delayed(Duration.zero);

      expect(gate.deveAggiornare, isTrue);
      expect(archivio.contenuto?.minBuild, 9);

      gate.dispose();
      m.appMode.dispose();
      await m.autenticato.close();
      await m.config.close();
    });

    test(
      'l\'admin ritira la soglia: il blocco si TOGLIE e il disco si pulisce',
      () async {
        final m = montaAppMode();
        final archivio = ArchivioFinto(const UpdateRequirement(minBuild: 9));
        final gate = UpdateGateNotifier(
          appMode: m.appMode,
          leggiPacchetto: () async => pacchetto(build: '3'),
          archivio: archivio,
        );
        await gate.avvia();
        expect(gate.deveAggiornare, isTrue);

        m.autenticato.add(true);
        await Future<void>.delayed(Duration.zero);
        m.config.add({'mode': 'normal'});
        await Future<void>.delayed(Duration.zero);

        expect(gate.deveAggiornare, isFalse, reason: 'documento letto e vuoto');
        expect(archivio.contenuto, isNull, reason: 'anche la copia va tolta');

        gate.dispose();
        m.appMode.dispose();
        await m.autenticato.close();
        await m.config.close();
      },
    );

    test('il logout NON cancella il requisito ricordato', () async {
      // Al logout `AppModeNotifier` torna al fail-safe e dichiara di non aver
      // letto nulla: adottare quel vuoto cancellerebbe proprio la memoria che
      // serve da sloggati.
      final m = montaAppMode();
      final archivio = ArchivioFinto();
      final gate = UpdateGateNotifier(
        appMode: m.appMode,
        leggiPacchetto: () async => pacchetto(build: '3'),
        archivio: archivio,
      );
      await gate.avvia();

      m.autenticato.add(true);
      await Future<void>.delayed(Duration.zero);
      m.config.add({'mode': 'normal', 'minBuild': 9});
      await Future<void>.delayed(Duration.zero);
      expect(gate.deveAggiornare, isTrue);

      m.autenticato.add(false);
      await Future<void>.delayed(Duration.zero);

      expect(gate.deveAggiornare, isTrue, reason: 'il muro resta');
      expect(archivio.contenuto?.minBuild, 9);

      gate.dispose();
      m.appMode.dispose();
      await m.autenticato.close();
      await m.config.close();
    });

    test('disco irraggiungibile: si parte comunque, e non si blocca', () async {
      final m = montaAppMode();
      final gate = UpdateGateNotifier(
        appMode: m.appMode,
        leggiPacchetto: () async => pacchetto(),
        archivio: ArchivioFinto()..esplode = true,
      );

      await gate.avvia();

      expect(gate.initialized, isTrue, reason: 'l\'avvio non resta appeso');
      expect(gate.deveAggiornare, isFalse, reason: 'fail open');

      gate.dispose();
      m.appMode.dispose();
      await m.autenticato.close();
      await m.config.close();
    });

    test(
      'lettura che non risponde: il budget sblocca comunque l\'avvio',
      () async {
        final m = montaAppMode();
        final gate = UpdateGateNotifier(
          appMode: m.appMode,
          leggiPacchetto: () => Completer<DatiPacchetto>().future,
          archivio: ArchivioFinto(),
          budget: const Duration(milliseconds: 40),
        );

        await gate.avvia();

        expect(gate.initialized, isTrue);
        expect(gate.deveAggiornare, isFalse);

        gate.dispose();
        m.appMode.dispose();
        await m.autenticato.close();
        await m.config.close();
      },
    );

    test(
      'su beta non si offre il link di prod, che porterebbe altrove',
      () async {
        final m = montaAppMode();
        final gate = UpdateGateNotifier(
          appMode: m.appMode,
          leggiPacchetto: () async => pacchetto(
            packageName: '$kAndroidPackageProd$kBetaPackageSuffix',
            build: '3',
          ),
          archivio: ArchivioFinto(const UpdateRequirement(minBuild: 9)),
        );

        await gate.avvia();

        expect(gate.deveAggiornare, isTrue);
        expect(gate.indirizzo, isNull);

        gate.dispose();
        m.appMode.dispose();
        await m.autenticato.close();
        await m.config.close();
      },
    );

    test("durante la lettura non blocca, nemmeno con la soglia gia nota", () async {
      // Il guardiano sotto esame e' il `_pronto &&` di `deveAggiornare`: senza,
      // il muro comparirebbe per un istante sopra l'app gia' scoperta. Per
      // metterlo alla prova la lettura va tenuta APERTA — un test che si limita
      // a costruire il notifier legge i valori iniziali dei campi, non lo stato
      // in volo, e passerebbe anche togliendo la guardia.
      final m = montaAppMode();
      final apri = Completer<DatiPacchetto>();
      final gate = UpdateGateNotifier(
        appMode: m.appMode,
        leggiPacchetto: () => apri.future,
        archivio: ArchivioFinto(const UpdateRequirement(minVersion: '9.9.9')),
        budget: const Duration(seconds: 30),
      );

      final avvio = gate.avvia();
      // Anche il documento remoto arriva, e chiede una versione irraggiungibile.
      m.autenticato.add(true);
      await Future<void>.delayed(Duration.zero);
      m.config.add({'mode': 'normal', 'minVersion': '9.9.9'});
      await Future<void>.delayed(Duration.zero);

      expect(gate.initialized, isFalse, reason: "la lettura e ancora aperta");
      expect(
        gate.deveAggiornare,
        isFalse,
        reason: "niente muro finche non si sa che versione si ha",
      );

      // Ora la lettura si chiude: il muro puo' comparire.
      apri.complete(pacchetto(versione: '1.0.0'));
      await avvio;
      expect(gate.deveAggiornare, isTrue);

      gate.dispose();
      m.appMode.dispose();
      await m.autenticato.close();
      await m.config.close();
    });

    test("su web non blocca mai: non c'e alcuno store dove mandare", () async {
      final m = montaAppMode();
      final gate = UpdateGateNotifier(
        appMode: m.appMode,
        leggiPacchetto: () async =>
            pacchetto(versione: '0.1.0', piattaforma: PiattaformaStore.altra),
        archivio: ArchivioFinto(const UpdateRequirement(minVersion: '9.9.9')),
      );

      await gate.avvia();

      expect(gate.deveAggiornare, isFalse);
      expect(gate.indirizzo, isNull);

      gate.dispose();
      m.appMode.dispose();
      await m.autenticato.close();
      await m.config.close();
    });
  });

  group('UpdateGate', () {
    Future<void> monta(WidgetTester tester, UpdateGateNotifier gate) {
      return tester.pumpWidget(
        MaterialApp(
          home: UpdateGate(
            notifier: gate,
            child: const Scaffold(body: Center(child: Text('APP'))),
          ),
        ),
      );
    }

    testWidgets('versione buona: l\'app resta intatta', (tester) async {
      final m = montaAppMode();
      final gate = UpdateGateNotifier(
        appMode: m.appMode,
        leggiPacchetto: () async => pacchetto(),
        archivio: ArchivioFinto(),
      );
      await gate.avvia();
      await monta(tester, gate);

      expect(find.text('APP'), findsOneWidget);
      expect(find.byType(UpdateRequiredPage), findsNothing);

      gate.dispose();
      m.appMode.dispose();
      await m.autenticato.close();
      await m.config.close();
    });

    testWidgets('versione vecchia: il muro copre tutto', (tester) async {
      final m = montaAppMode();
      final gate = UpdateGateNotifier(
        appMode: m.appMode,
        leggiPacchetto: () async => pacchetto(versione: '0.9.0'),
        archivio: ArchivioFinto(const UpdateRequirement(minVersion: '1.0.0')),
      );
      await gate.avvia();
      await monta(tester, gate);

      expect(find.byType(UpdateRequiredPage), findsOneWidget);
      expect(find.text('Aggiorna l\'app'), findsOneWidget);
      // L'app resta montata sotto, ma coperta: nessuno stato viene perso.
      expect(find.text('APP'), findsOneWidget);

      gate.dispose();
      m.appMode.dispose();
      await m.autenticato.close();
      await m.config.close();
    });
  });

  group('UpdateRequiredPage', () {
    Future<void> monta(
      WidgetTester tester, {
      String? indirizzo,
      required ApriIndirizzo apri,
    }) {
      return tester.pumpWidget(
        MaterialApp(
          home: UpdateRequiredPage(
            indirizzoStore: indirizzo,
            versioneInstallata: '1.0.0+3',
            apri: apri,
          ),
        ),
      );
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

    testWidgets("nessun tocco arriva all'app coperta", (tester) async {
      // Il test precedente cercava etichette ("Chiudi", "Piu' tardi") e un
      // BackButton che questa pagina non puo' comunque disegnare — non ha
      // AppBar — quindi non poteva fallire. La proprieta' vera e' un'altra:
      // sotto il muro NON si tocca nulla.
      final m = montaAppMode();
      final gate = UpdateGateNotifier(
        appMode: m.appMode,
        leggiPacchetto: () async => pacchetto(versione: '0.9.0'),
        archivio: ArchivioFinto(const UpdateRequirement(minVersion: '1.0.0')),
      );
      await gate.avvia();

      var tocchi = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: UpdateGate(
            notifier: gate,
            child: Scaffold(
              body: GestureDetector(
                key: const Key('sotto'),
                behavior: HitTestBehavior.opaque,
                onTap: () => tocchi++,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      );

      expect(gate.deveAggiornare, isTrue);
      // Un angolo lontano dalla colonna centrata del muro: se qualcosa passa,
      // passa proprio di qui.
      await tester.tapAt(const Offset(10, 10));
      await tester.pump();

      expect(tocchi, 0, reason: "il muro non e' un velo");

      gate.dispose();
      m.appMode.dispose();
      await m.autenticato.close();
      await m.config.close();
    });

    testWidgets("l'app coperta sparisce anche per i lettori di schermo", (
      tester,
    ) async {
      final m = montaAppMode();
      final gate = UpdateGateNotifier(
        appMode: m.appMode,
        leggiPacchetto: () async => pacchetto(versione: '0.9.0'),
        archivio: ArchivioFinto(const UpdateRequirement(minVersion: '1.0.0')),
      );
      await gate.avvia();

      await tester.pumpWidget(
        MaterialApp(
          home: UpdateGate(
            notifier: gate,
            child: const Scaffold(body: Text('contenuto sotto')),
          ),
        ),
      );

      // Il testo resta montato — sotto non si smonta nulla — ma non deve
      // esistere per l'accessibilita': altrimenti TalkBack continuerebbe a
      // leggere e ad attivare cio' che per tutti gli altri e' coperto.
      expect(find.text('contenuto sotto'), findsOneWidget);
      expect(
        find.bySemanticsLabel('contenuto sotto'),
        findsNothing,
        reason: 'ExcludeSemantics deve togliere il sottoalbero',
      );

      gate.dispose();
      m.appMode.dispose();
      await m.autenticato.close();
      await m.config.close();
    });
  });
}
