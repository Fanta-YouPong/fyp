import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/theme/app_colors.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/core/theme/score_colors.dart';
import 'package:fyp/core/widgets/vote_badge.dart';

import 'test_helpers.dart';

/// Comportamento della pastiglia del voto.
///
/// I golden congelano l'aspetto; qui si verifica quello che un'immagine
/// renderizzata col font di test NON puo' mostrare: testo, colori e geometria
/// misurata.
void main() {
  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    TextScaler? scaler,
  }) async {
    await tester.pumpWidget(
      testApp(
        Center(
          child: scaler == null
              ? child
              : MediaQuery(
                  data: MediaQueryData(textScaler: scaler),
                  child: child,
                ),
        ),
        theme: buildAppTheme(),
      ),
    );
  }

  BoxDecoration decorazione(WidgetTester tester) {
    final box = tester.widget<Container>(
      find.descendant(
        of: find.byType(VoteBadge),
        matching: find.byType(Container),
      ),
    );
    return box.decoration! as BoxDecoration;
  }

  Color bordo(WidgetTester tester) =>
      (decorazione(tester).border! as Border).top.color;

  TextStyle stile(WidgetTester tester) => tester
      .widget<Text>(
        find.descendant(
          of: find.byType(VoteBadge),
          matching: find.byType(Text),
        ),
      )
      .style!;

  group('colore', () {
    testWidgets('un voto normale usa scoreColor()', (tester) async {
      for (final (valore, atteso) in <(double, Color)>[
        (3, AppColors.voteRed),
        (5, AppColors.voteOrange),
        (7, AppColors.voteYellow),
        (9, AppColors.voteGreen),
        (11, AppColors.voteDarkGreen),
      ]) {
        await pump(
          tester,
          VoteBadge(value: valore, variant: VoteBadgeVariant.pagella),
        );
        expect(
          bordo(tester),
          scoreColor(valore),
          reason: 'il bordo deve essere la tinta di scoreColor($valore)',
        );
        expect(bordo(tester), atteso);
        expect(decorazione(tester).color, AppColors.votePill(atteso).fondo);
      }
    });

    testWidgets('votoPolitico e neutro qualunque sia il valore', (
      tester,
    ) async {
      // Il punto del test: 9,5 sarebbe verde per scoreColor. Se diventasse
      // verde vorrebbe dire che qualcuno ha legato il caso al numero.
      for (final valore in <double>[4, 9.5, 0, 44]) {
        await pump(
          tester,
          VoteBadge(
            value: valore,
            votoPolitico: true,
            variant: VoteBadgeVariant.pagella,
          ),
        );
        expect(bordo(tester), AppColors.voteGrey, reason: 'valore $valore');
        expect(decorazione(tester).color, AppColors.voteGreySoft);
        expect(stile(tester).color, AppColors.inkNeutro);
      }
    });

    testWidgets('44 non e speciale: senza votoPolitico segue la scala', (
      tester,
    ) async {
      // Guardia contro un `value == 44` cablato: 44 e' un totale di GIORNATA,
      // non un voto di slot, e qui deve comportarsi come qualsiasi numero.
      await pump(
        tester,
        const VoteBadge(value: 44, variant: VoteBadgeVariant.pagella),
      );
      expect(bordo(tester), AppColors.voteDarkGreen);
      expect(find.text('44,0'), findsOneWidget);
    });
  });

  group('testo', () {
    testWidgets('null si scrive S.V. coi punti', (tester) async {
      await pump(
        tester,
        const VoteBadge(value: null, variant: VoteBadgeVariant.riga),
      );
      expect(find.text('S.V.'), findsOneWidget);
      expect(find.text('SV'), findsNothing);
      expect(find.text('0,0'), findsNothing);
    });

    testWidgets('il separatore decimale e la virgola', (tester) async {
      await pump(
        tester,
        const VoteBadge(value: 8.4, variant: VoteBadgeVariant.riga),
      );
      expect(find.text('8,4'), findsOneWidget);
      expect(find.text('8.4'), findsNothing);
    });

    testWidgets('le cifre sono tabulari, S.V. di riga no', (tester) async {
      await pump(
        tester,
        const VoteBadge(value: 8.4, variant: VoteBadgeVariant.riga),
      );
      expect(
        stile(tester).fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );

      // Su "S.V." non c'e' niente da allineare: il design toglie tnum.
      await pump(
        tester,
        const VoteBadge(value: null, variant: VoteBadgeVariant.riga),
      );
      expect(stile(tester).fontFeatures, isEmpty);
    });

    testWidgets('S.V. di riga usa corpo 14, non 16', (tester) async {
      await pump(
        tester,
        const VoteBadge(value: null, variant: VoteBadgeVariant.riga),
      );
      expect(stile(tester).fontSize, 14);

      await pump(
        tester,
        const VoteBadge(value: 8.3, variant: VoteBadgeVariant.riga),
      );
      expect(stile(tester).fontSize, 16);
    });

    testWidgets('nessuna didascalia: il design approvato non ne ha', (
      tester,
    ) async {
      await pump(
        tester,
        const VoteBadge(value: 8.4, variant: VoteBadgeVariant.riga),
      );
      // Un solo Text dentro il componente: la cifra. Nessuna etichetta sotto.
      expect(
        find.descendant(
          of: find.byType(VoteBadge),
          matching: find.byType(Text),
        ),
        findsOneWidget,
      );
    });
  });

  group('geometria renderizzata', () {
    // Le misure sono la dimensione ESTERNA del design (CSS content-box + 2px di
    // bordo). Si misura il widget renderizzato, non le costanti.
    const attese = <VoteBadgeVariant, ({double w, double h, double r})>{
      VoteBadgeVariant.pagella: (w: 46, h: 34, r: 8),
      VoteBadgeVariant.riga: (w: 48, h: 36, r: 9),
      VoteBadgeVariant.verdetto: (w: 52, h: 40, r: 9),
      VoteBadgeVariant.dettaglio: (w: 62, h: 42, r: 10),
    };

    testWidgets('altezza esatta, raggio e bordo per ogni variante', (
      tester,
    ) async {
      for (final e in attese.entries) {
        await pump(tester, VoteBadge(value: 9.5, variant: e.key));
        expect(
          tester.getSize(find.byType(VoteBadge)).height,
          e.value.h,
          reason: '${e.key} altezza',
        );
        final r = decorazione(tester).borderRadius! as BorderRadius;
        expect(r.topLeft.x, e.value.r, reason: '${e.key} raggio');
        expect(
          (decorazione(tester).border! as Border).top.width,
          1.0,
          reason: '${e.key} bordo',
        );
      }
    });

    testWidgets('la larghezza minima e rispettata', (tester) async {
      // Il font dei test disegna ogni glifo come un quadrato di 1em, quindi
      // "9,5" e' piu' largo del minimo e la misura direbbe soltanto quanto e'
      // largo il font. Rimpicciolendo il testo il contenuto sta dentro il
      // minimo e si misura davvero la larghezza minima della pastiglia.
      for (final e in attese.entries) {
        await pump(
          tester,
          VoteBadge(value: 9.5, variant: e.key),
          scaler: const TextScaler.linear(0.15),
        );
        expect(
          tester.getSize(find.byType(VoteBadge)).width,
          e.value.w,
          reason: '${e.key} larghezza minima',
        );
      }
    });

    testWidgets('un contenuto largo allarga il riquadro, non lo taglia', (
      tester,
    ) async {
      await pump(
        tester,
        const VoteBadge(value: 10, variant: VoteBadgeVariant.pagella),
      );
      expect(
        tester.getSize(find.byType(VoteBadge)).width,
        greaterThanOrEqualTo(46),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('regressioni', () {
    testWidgets('in un Column la pastiglia non si stira', (tester) async {
      // Container + alignment + minWidth si espandeva a tutta la larghezza
      // disponibile: in un Row non si vedeva, in un Column la pastiglia
      // diventava larga quanto lo schermo (776 px misurati).
      await tester.pumpWidget(
        testApp(
          const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              VoteBadge(value: 9.5, variant: VoteBadgeVariant.riga),
              VoteBadge(value: 10, variant: VoteBadgeVariant.riga),
              VoteBadge(value: null, variant: VoteBadgeVariant.riga),
            ],
          ),
          theme: buildAppTheme(),
        ),
      );
      for (var i = 0; i < 3; i++) {
        final size = tester.getSize(find.byType(VoteBadge).at(i));
        expect(size.height, 36);
        expect(
          size.width,
          lessThan(200),
          reason: 'la pastiglia $i si sta stirando a tutta la larghezza',
        );
      }
    });
  });
}
