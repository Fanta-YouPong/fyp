import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/layout/responsive.dart';

/// Regressione: `ContentWidth` usa un [Align], che in un contesto ad altezza
/// LOOSE (bottomNavigationBar di Scaffold, Column non vincolata) si espande
/// fino alla massima altezza disponibile. Nel Mercato questo faceva mangiare
/// al footer l'intero schermo: body vuoto e bottone di conferma renderizzato
/// in cima alla pagina.
void main() {
  group('ContentWidth in contesti ad altezza loose', () {
    testWidgets('nel bottomNavigationBar avvolge il contenuto, non lo schermo', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: const Center(child: Text('corpo')),
            bottomNavigationBar: ContentWidth(
              child: Container(
                key: const Key('footer'),
                height: 60,
                color: const Color(0xFF000000),
              ),
            ),
          ),
        ),
      );

      // Il footer deve occupare la sua altezza naturale, non tutto lo schermo.
      final footerBox = tester.getSize(find.byType(ContentWidth));
      expect(footerBox.height, 60);

      // E deve stare in fondo, non in cima.
      final footerTop = tester.getTopLeft(find.byKey(const Key('footer'))).dy;
      expect(footerTop, 800 - 60);

      // Il corpo resta visibile.
      expect(find.text('corpo'), findsOneWidget);
    });

    testWidgets('come figlio non-Expanded di una Column avvolge il contenuto', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                ContentWidth(
                  child: Container(
                    key: const Key('header'),
                    height: 50,
                    color: const Color(0xFF000000),
                  ),
                ),
                const Expanded(child: Center(child: Text('lista'))),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(ContentWidth)).height, 50);
      expect(find.text('lista'), findsOneWidget);
    });

    testWidgets(
      'scheletro della pagina Mercato: lista visibile, footer in fondo',
      (tester) async {
        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        // Stessa struttura di MarketPage: header compatto + PageView nel body,
        // barra di conferma come bottomNavigationBar.
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              appBar: AppBar(title: const Text('Mercato')),
              body: Column(
                children: [
                  ContentWidth(
                    child: Container(
                      height: 56,
                      color: const Color(0xFFEEEEEE),
                    ),
                  ),
                  Expanded(
                    child: ContentWidth(
                      child: PageView.builder(
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: 4,
                        itemBuilder: (_, __) => ListView(
                          children: const [Text('giocatore in rosa')],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              bottomNavigationBar: SafeArea(
                child: ContentWidth(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: FilledButton(
                      onPressed: null,
                      child: const Text('Mancano 3 giocatori'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        // Il contenuto del body è davvero visibile (era una pagina bianca).
        expect(find.text('giocatore in rosa'), findsOneWidget);
        // Il bottone di conferma sta in basso, non sopra la status bar.
        final buttonTop = tester
            .getTopLeft(find.text('Mancano 3 giocatori'))
            .dy;
        expect(buttonTop, greaterThan(600));
      },
    );

    testWidgets('dentro Expanded continua a riempire lo spazio disponibile', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const SizedBox(height: 100),
                Expanded(
                  child: ContentWidth(
                    child: ListView(children: const [Text('riga')]),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      expect(tester.getSize(find.byType(ContentWidth)).height, 700);
    });
  });
}
