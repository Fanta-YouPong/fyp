@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/core/widgets/vote_badge.dart';

import '../widgets/test_helpers.dart';

/// Regressione visiva della pastiglia del voto.
///
/// Congela le SOLE configurazioni presenti nel design approvato (26 istanze,
/// 5 geometrie): quattro varianti di contesto, il voto politico neutro e il
/// S.V. di riga. Il totale di giornata del calendario NON e' qui: ha una
/// mappatura colore diversa da scoreColor() e non e' una pastiglia di voto.
///
/// Sul font, per la DECISIONE 1 di docs/golden-test-plan.md: la suite non
/// carica font reali, quindi queste immagini congelano GEOMETRIA, colore e
/// struttura, non la forma delle cifre. Il testo e' verificato dai test di
/// comportamento in test/widgets/vote_badge_test.dart.
void main() {
  /// Surface fissa e dichiarata: un golden a dimensione variabile e' un golden
  /// che cambia da solo.
  void surface(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  group('VoteBadge golden', () {
    testWidgets('pagella, voto normale', (tester) async {
      surface(tester, const Size(160, 90));
      await tester.pumpWidget(
        testApp(
          const Center(
            child: VoteBadge(value: 9.5, variant: VoteBadgeVariant.pagella),
          ),
          theme: buildAppTheme(),
        ),
      );
      await expectLater(
        find.byType(VoteBadge),
        matchesGoldenFile('images/vote_badge__pagella.png'),
      );
    });

    testWidgets('pagella, voto politico: neutro nonostante il valore', (
      tester,
    ) async {
      surface(tester, const Size(160, 90));
      await tester.pumpWidget(
        testApp(
          const Center(
            child: VoteBadge(
              value: 4,
              votoPolitico: true,
              variant: VoteBadgeVariant.pagella,
            ),
          ),
          theme: buildAppTheme(),
        ),
      );
      await expectLater(
        find.byType(VoteBadge),
        matchesGoldenFile('images/vote_badge__pagella_politico.png'),
      );
    });

    testWidgets('riga, voto normale', (tester) async {
      surface(tester, const Size(160, 90));
      await tester.pumpWidget(
        testApp(
          const Center(
            child: VoteBadge(value: 8.3, variant: VoteBadgeVariant.riga),
          ),
          theme: buildAppTheme(),
        ),
      );
      await expectLater(
        find.byType(VoteBadge),
        matchesGoldenFile('images/vote_badge__riga.png'),
      );
    });

    testWidgets('riga, S.V. — unica combinazione S.V. approvata', (
      tester,
    ) async {
      surface(tester, const Size(160, 90));
      await tester.pumpWidget(
        testApp(
          const Center(
            child: VoteBadge(value: null, variant: VoteBadgeVariant.riga),
          ),
          theme: buildAppTheme(),
        ),
      );
      await expectLater(
        find.byType(VoteBadge),
        matchesGoldenFile('images/vote_badge__riga_sv.png'),
      );
    });

    testWidgets('verdetto', (tester) async {
      surface(tester, const Size(160, 90));
      await tester.pumpWidget(
        testApp(
          const Center(
            child: VoteBadge(value: 9.5, variant: VoteBadgeVariant.verdetto),
          ),
          theme: buildAppTheme(),
        ),
      );
      await expectLater(
        find.byType(VoteBadge),
        matchesGoldenFile('images/vote_badge__verdetto.png'),
      );
    });

    testWidgets('dettaglio', (tester) async {
      surface(tester, const Size(160, 90));
      await tester.pumpWidget(
        testApp(
          const Center(
            child: VoteBadge(value: 9.5, variant: VoteBadgeVariant.dettaglio),
          ),
          theme: buildAppTheme(),
        ),
      );
      await expectLater(
        find.byType(VoteBadge),
        matchesGoldenFile('images/vote_badge__dettaglio.png'),
      );
    });

    testWidgets('le sei bande della scala voti', (tester) async {
      // Un valore per fascia, scelto DENTRO la fascia e non sul confine: i
      // confini hanno un test logico proprio, qui si guarda il colore.
      surface(tester, const Size(460, 90));
      await tester.pumpWidget(
        testApp(
          const Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                VoteBadge(value: null, variant: VoteBadgeVariant.pagella),
                VoteBadge(value: 3, variant: VoteBadgeVariant.pagella),
                VoteBadge(value: 5, variant: VoteBadgeVariant.pagella),
                VoteBadge(value: 7, variant: VoteBadgeVariant.pagella),
                VoteBadge(value: 9, variant: VoteBadgeVariant.pagella),
                VoteBadge(value: 11, variant: VoteBadgeVariant.pagella),
              ],
            ),
          ),
          theme: buildAppTheme(),
        ),
      );
      await expectLater(
        find.byType(Row),
        matchesGoldenFile('images/vote_badge__bande.png'),
      );
    });
  });
}
