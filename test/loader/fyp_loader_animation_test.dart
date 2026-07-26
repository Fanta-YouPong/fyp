import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/animations/fyp_loader/fyp_loader_animation.dart';
import 'package:fyp/core/animations/fyp_loader/fyp_loader_spec.dart';

/// Monta il loader con il precaching disattivato: nel binding di test la
/// decodifica delle immagini richiede `runAsync` e renderebbe non
/// deterministico l'avanzamento del controller.
Future<void> pumpLoader(
  WidgetTester tester, {
  required bool ready,
  bool reduceMotion = false,
  VoidCallback? onExit,
}) {
  return tester.pumpWidget(
    MaterialApp(
      home: FypLoaderAnimation(
        ready: ready,
        reduceMotion: reduceMotion,
        precacheAssets: false,
        onExitPointReached: onExit ?? () {},
      ),
    ),
  );
}

void main() {
  group('composizione della scena', () {
    testWidgets('all\'inizio è visibile solo il fronte rosso', (tester) async {
      await pumpLoader(tester, ready: false);
      await tester.pump();

      expect(find.byKey(FypLoaderAnimation.frontKey), findsOneWidget);
      expect(find.byKey(FypLoaderAnimation.edgeKey), findsNothing);
      expect(find.byKey(FypLoaderAnimation.backKey), findsNothing);
      expect(find.byKey(FypLoaderAnimation.ballKey), findsOneWidget);
      expect(find.byKey(FypLoaderAnimation.logoKey), findsNothing);
    });

    testWidgets('vicino ai 90° è visibile il bordo', (tester) async {
      await pumpLoader(tester, ready: false);
      await tester.pump(const Duration(milliseconds: 810));

      expect(find.byKey(FypLoaderAnimation.edgeKey), findsOneWidget);
      // Il vincolo del pacchetto: fronte e retro mai insieme.
      final front = find.byKey(FypLoaderAnimation.frontKey).evaluate().length;
      final back = find.byKey(FypLoaderAnimation.backKey).evaluate().length;
      expect(front * back, 0);
    });

    testWidgets('alla fine è visibile solo il retro nero', (tester) async {
      await pumpLoader(tester, ready: false);
      await tester.pump(const Duration(milliseconds: 1400));

      expect(find.byKey(FypLoaderAnimation.backKey), findsOneWidget);
      expect(find.byKey(FypLoaderAnimation.frontKey), findsNothing);
      expect(find.byKey(FypLoaderAnimation.edgeKey), findsNothing);
    });

    testWidgets('le linee d\'impatto lampeggiano e spariscono', (tester) async {
      await pumpLoader(tester, ready: false);

      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(FypLoaderAnimation.impactKey), findsNothing);

      await tester.pump(const Duration(milliseconds: 72)); // 472 ms
      expect(find.byKey(FypLoaderAnimation.impactKey), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 128)); // 600 ms
      expect(find.byKey(FypLoaderAnimation.impactKey), findsNothing);
    });

    testWidgets('il logo compare solo nella parte finale', (tester) async {
      await pumpLoader(tester, ready: false);

      await tester.pump(const Duration(milliseconds: 800));
      expect(find.byKey(FypLoaderAnimation.logoKey), findsNothing);

      await tester.pump(const Duration(milliseconds: 400)); // 1200 ms
      expect(find.byKey(FypLoaderAnimation.logoKey), findsOneWidget);
    });

    testWidgets('fronte e retro non coesistono in nessun frame', (
      tester,
    ) async {
      await pumpLoader(tester, ready: false);
      for (var t = 0; t <= 1400; t += 20) {
        await tester.pump(const Duration(milliseconds: 20));
        final front = find.byKey(FypLoaderAnimation.frontKey).evaluate().length;
        final back = find.byKey(FypLoaderAnimation.backKey).evaluate().length;
        expect(front * back, 0, reason: 'a $t ms si vedono entrambe le facce');
      }
    });
  });

  group('movimento ridotto', () {
    testWidgets('mostra il fallback statico e nessun livello animato', (
      tester,
    ) async {
      await pumpLoader(tester, ready: false, reduceMotion: true);
      await tester.pump();

      expect(find.byKey(FypLoaderAnimation.fallbackKey), findsOneWidget);
      expect(find.byKey(FypLoaderAnimation.frontKey), findsNothing);
      expect(find.byKey(FypLoaderAnimation.ballKey), findsNothing);
      expect(find.byKey(FypLoaderAnimation.logoKey), findsNothing);
    });

    testWidgets('non lascia animazioni in corso', (tester) async {
      await pumpLoader(tester, ready: false, reduceMotion: true);
      await tester.pump(const Duration(milliseconds: 200));
      // pumpAndSettle scade se qualcosa continua ad animare all'infinito.
      await tester.pumpAndSettle();
    });

    testWidgets('esce dopo la durata minima', (tester) async {
      var exits = 0;
      await pumpLoader(
        tester,
        ready: true,
        reduceMotion: true,
        onExit: () => exits++,
      );

      await tester.pump(const Duration(milliseconds: 100));
      expect(exits, 0);

      await tester.pump(FypLoaderSpec.reduceMotionMinimum);
      expect(exits, 1);
    });
  });

  group('politica temporale', () {
    /// Avanza a passi di 16 ms finché il loader non annuncia l'uscita e
    /// restituisce il tempo reale trascorso.
    Future<int> wallTimeToExit(
      WidgetTester tester,
      bool Function() exited, {
      int limit = 4000,
    }) async {
      var elapsed = 0;
      while (elapsed < limit) {
        if (exited()) return elapsed;
        await tester.pump(const Duration(milliseconds: 16));
        elapsed += 16;
      }
      fail('il loader non è mai uscito entro $limit ms');
    }

    testWidgets('bootstrap rapido: scena intera, ma in meno tempo reale', (
      tester,
    ) async {
      var exits = 0;
      await pumpLoader(tester, ready: true, onExit: () => exits++);

      final wall = await wallTimeToExit(tester, () => exits > 0);

      // Con l'accelerazione la coreografia resta intera ma finisce prima dei
      // 1.400 ms nominali: è il compromesso fra velocità percepita e brand.
      expect(wall, lessThan(1200));
      expect(wall, greaterThan(700), reason: 'non deve tagliare la scena');
    });

    testWidgets('bootstrap rapido: il logo si vede prima di uscire', (
      tester,
    ) async {
      var exits = 0;
      var logoSeen = false;
      await pumpLoader(tester, ready: true, onExit: () => exits++);

      var elapsed = 0;
      while (elapsed < 2000 && exits == 0) {
        await tester.pump(const Duration(milliseconds: 16));
        elapsed += 16;
        if (find.byKey(FypLoaderAnimation.logoKey).evaluate().isNotEmpty) {
          logoSeen = true;
        }
      }

      expect(exits, 1);
      expect(logoSeen, isTrue, reason: 'accelerare non deve saltare il logo');
    });

    testWidgets('bootstrap oltre la scadenza: nessuna accelerazione', (
      tester,
    ) async {
      var exits = 0;
      await pumpLoader(tester, ready: false, onExit: () => exits++);

      // Pronto a 700 ms, cioè a ribaltamento già iniziato.
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpWidget(
        MaterialApp(
          home: FypLoaderAnimation(
            ready: true,
            precacheAssets: false,
            onExitPointReached: () => exits++,
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 600)); // 1300 ms
      expect(exits, 0, reason: 'non deve uscire a metà ribaltamento');

      await tester.pump(const Duration(milliseconds: 150)); // 1450 ms
      expect(exits, 1);
    });

    testWidgets('bootstrap lento: attende e poi esce subito', (tester) async {
      var exits = 0;
      await pumpLoader(tester, ready: false, onExit: () => exits++);

      await tester.pump(const Duration(milliseconds: 2000));
      expect(exits, 0);

      await tester.pumpWidget(
        MaterialApp(
          home: FypLoaderAnimation(
            ready: true,
            precacheAssets: false,
            onExitPointReached: () => exits++,
          ),
        ),
      );
      await tester.pump();
      expect(exits, 1);
    });

    testWidgets('non notifica mai due volte', (tester) async {
      var exits = 0;
      await pumpLoader(tester, ready: true, onExit: () => exits++);

      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(exits, 1);
    });
  });

  group('ciclo di vita', () {
    testWidgets('smontato durante il caricamento non notifica né esplode', (
      tester,
    ) async {
      var exits = 0;
      await pumpLoader(tester, ready: false, onExit: () => exits++);
      await tester.pump(const Duration(milliseconds: 300));

      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await tester.pump(const Duration(milliseconds: 2000));

      expect(exits, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('dispone il controller allo smontaggio', (tester) async {
      await pumpLoader(tester, ready: false);
      await tester.pump(const Duration(milliseconds: 300));

      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      // Un controller non disposto lascerebbe un ticker attivo: il binding di
      // test lo segnala al termine del test.
      expect(tester.takeException(), isNull);
    });
  });
}
