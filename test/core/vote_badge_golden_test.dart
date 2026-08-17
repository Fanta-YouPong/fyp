@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/theme/app_colors.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/core/widgets/vote_badge.dart';

/// Regressione visiva della pastiglia del voto.
///
/// Serve perche' la pastiglia porta una REGOLA DI GIOCO: sei fasce, ognuna con
/// la sua tinta, il suo fondo tenue e il suo inchiostro. Un test testuale
/// verifica che ci sia scritto "8,4"; solo un golden vede che il fondo e' quello
/// giusto, che il bordo c'e', e che il contrasto non e' collassato.
///
/// I riferimenti si rigenerano SOLO per un cambio di aspetto voluto:
///   flutter test --update-goldens --tags golden
///
/// Nota sul font: Archivo non e' ancora nel bundle (arriva con i font in
/// pubspec.yaml) e il font di test rende ogni glifo come un quadrato di 1em.
/// Queste immagini fissano quindi GEOMETRIA e COLORE, non la forma delle cifre
/// ne' le larghezze reali. Quando Archivo entra, vanno rigenerate: e' atteso.
void main() {
  /// Delimita l'area catturata dal golden. Senza chiave servirebbe un
  /// `find.byType`, che qui e' ambiguo: `VoteBadge` contiene a sua volta un
  /// `Column`, quindi `find.byType(Column)` ne trova quattro.
  const soggetto = Key('soggetto');

  /// Cornice minima e deterministica: tema reale dell'app, fondo neutro, niente
  /// Scaffold (aggiungerebbe AppBar e padding che non c'entrano con la
  /// pastiglia).
  Widget cornice(Widget child) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildAppTheme(),
    home: ColoredBox(
      color: AppColors.background,
      child: Center(
        child: RepaintBoundary(
          key: soggetto,
          child: Padding(padding: const EdgeInsets.all(12), child: child),
        ),
      ),
    ),
  );

  testWidgets(
    'le sei fasce della scala hanno fondo, bordo e inchiostro propri',
    (tester) async {
      // Un valore per fascia, scelto DENTRO la fascia e non sul confine: i
      // confini hanno un test logico proprio, qui si guarda il colore.
      // null = S.V., 3 = rosso, 5 = arancio, 7 = giallo, 9 = verde,
      // 11 = verde scuro (i bonus possono superare il 10).
      await tester.pumpWidget(
        cornice(
          const Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              VoteBadge(value: null),
              VoteBadge(value: 3),
              VoteBadge(value: 5),
              VoteBadge(value: 7),
              VoteBadge(value: 9),
              VoteBadge(value: 11),
            ],
          ),
        ),
      );

      await expectLater(
        find.byKey(soggetto),
        matchesGoldenFile('goldens/vote_badge_fasce.png'),
      );
    },
  );

  testWidgets('le tre taglie crescono in altezza, larghezza e corpo', (
    tester,
  ) async {
    await tester.pumpWidget(
      cornice(
        const Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 8,
          children: [
            VoteBadge(value: 8.4, size: VoteBadgeSize.sm),
            VoteBadge(value: 8.4, size: VoteBadgeSize.md),
            VoteBadge(value: 8.4, size: VoteBadgeSize.lg),
          ],
        ),
      ),
    );

    // Le altezze sono fissate dalla taglia e non dipendono dal font: si possono
    // asseggnare anche senza il font definitivo.
    double altezza(int i) => tester
        .getSize(
          find
              .descendant(
                of: find.byType(VoteBadge),
                matching: find.byType(Container),
              )
              .at(i),
        )
        .height;
    expect(altezza(0), 30, reason: 'sm');
    expect(altezza(1), 34, reason: 'md');
    expect(altezza(2), 40, reason: 'lg');

    await expectLater(
      find.byKey(soggetto),
      matchesGoldenFile('goldens/vote_badge_taglie.png'),
    );
  });

  testWidgets('S.V. e la didascalia stanno sotto la pastiglia, non dentro', (
    tester,
  ) async {
    // Il voto assente si scrive con i punti, e la didascalia e' FUORI dal
    // riquadro: due cose che un cambio di layout puo' rompere in silenzio.
    await tester.pumpWidget(
      cornice(
        const Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            VoteBadge(value: null, caption: 'Media'),
            VoteBadge(value: 6, caption: 'Media'),
            VoteBadge(value: 10.5, caption: 'Giornata'),
          ],
        ),
      ),
    );

    expect(find.text('S.V.'), findsOneWidget);
    expect(find.text('SV'), findsNothing);
    // Virgola, non punto: in italiano il separatore decimale e' la virgola.
    expect(find.text('6,0'), findsOneWidget);
    expect(find.text('10,5'), findsOneWidget);

    await expectLater(
      find.byKey(soggetto),
      matchesGoldenFile('goldens/vote_badge_didascalia.png'),
    );
  });

  testWidgets(
    'in colonna la pastiglia non si stira e rispetta la misura minima',
    (tester) async {
      // Regressione: `Container.alignment` avvolge il figlio in un `Align`, che
      // si espande a TUTTA la larghezza disponibile. In un `Row` non si vedeva
      // (i figli ricevono vincoli illimitati sull'asse principale); in un
      // `Column` la pastiglia diventava larga quanto lo schermo — 776 px
      // misurati. Questo test tiene chiuso quel buco.
      await tester.pumpWidget(
        cornice(
          const Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              VoteBadge(value: 9.5),
              VoteBadge(value: 10),
              VoteBadge(value: null),
            ],
          ),
        ),
      );

      final pastiglie = find.descendant(
        of: find.byType(VoteBadge),
        matching: find.byType(Container),
      );

      for (var i = 0; i < 3; i++) {
        final size = tester.getSize(pastiglie.at(i));
        expect(size.height, 34, reason: 'altezza fissata dalla taglia md');
        expect(
          size.width,
          greaterThanOrEqualTo(46),
          reason: 'mai sotto la misura minima della taglia',
        );
        expect(
          size.width,
          lessThan(200),
          reason: 'la pastiglia si sta stirando a tutta la larghezza',
        );
      }

      // NON si verifica che le tre pastiglie abbiano la STESSA larghezza: con il
      // font di test ogni glifo occupa un quadrato di 1em, quindi "9,5" misura
      // 69 px e "10,0" 86, mentre con Archivo la differenza sarebbe di pochi
      // pixel. Un'uguaglianza misurata su queste metriche non direbbe nulla sul
      // comportamento reale. Vedi docs/design-export-inventory.md §5.3.
      await expectLater(
        find.byKey(soggetto),
        matchesGoldenFile('goldens/vote_badge_colonna.png'),
      );
    },
  );
}
