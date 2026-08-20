import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/core/widgets/metric_card.dart';

import 'test_helpers.dart';

/// Ruoli tipografici della card metrica.
///
/// La card porta i due numeri piu' visibili della Home (posizione e punteggio)
/// e il redesign le assegna tre ruoli distinti che prima erano uno solo: la
/// CIFRA in Archivo, l'UNITA' come micro-dato di sistema, l'ETICHETTA nello
/// slot maiuscoletto. Erano tutti e tre `textTheme` di Manrope, con l'unita'
/// saldata dentro la stringa del numero.
void main() {
  Widget host({String? unit, VoidCallback? onTap}) => testApp(
    MetricCard(
      icon: Icons.star_rounded,
      value: '1.204,5',
      unit: unit,
      label: 'Punteggio',
      onTap: onTap,
    ),
    theme: buildAppTheme(),
  );

  testWidgets('la cifra e in Archivo, non nel textTheme', (tester) async {
    await tester.pumpWidget(host());

    final cifra = tester.widget<Text>(find.text('1.204,5'));
    expect(cifra.style?.fontFamily, 'Archivo');
    expect(cifra.style?.fontWeight, FontWeight.w800);
    expect(
      cifra.style?.fontFeatures,
      contains(const FontFeature.tabularFigures()),
      reason: 'senza cifre tabulari due card affiancate ballano',
    );
  });

  testWidgets('l unita e un micro-dato, non parte del numero', (tester) async {
    await tester.pumpWidget(host(unit: 'PT'));

    // Deve esistere come Text SUO, separato dalla cifra: se tornasse dentro
    // la stringa del valore, find.text('PT') non troverebbe nulla e
    // find.text('1.204,5') sparirebbe a sua volta.
    expect(find.text('1.204,5'), findsOneWidget);
    final unita = tester.widget<Text>(find.text('PT'));
    expect(unita.style?.fontSize, AppTypography.technical.fontSize);
    expect(unita.style?.letterSpacing, AppTypography.technical.letterSpacing);
  });

  testWidgets('senza unita non compare alcun testo in piu', (tester) async {
    await tester.pumpWidget(host());

    expect(find.text('PT'), findsNothing);
    expect(find.text('1.204,5'), findsOneWidget);
  });

  testWidgets('l etichetta e MAIUSCOLA per funzione, non per caso', (
    tester,
  ) async {
    // Lo slot `label` del design system e' maiuscoletto per funzione. Lo
    // applica il widget, cosi' la regola non dipende da come ogni chiamante
    // scrive la stringa: il chiamante passa 'Punteggio' in sentence case.
    await tester.pumpWidget(host());

    expect(find.text('PUNTEGGIO'), findsOneWidget);
    expect(find.text('Punteggio'), findsNothing);
  });

  testWidgets('una cifra lunga non sfonda la card, la tronca', (tester) async {
    // Due card affiancate in una Row hanno meta' schermo ciascuna: il valore
    // deve poter cedere invece di mandare la riga in overflow.
    await tester.pumpWidget(
      testApp(
        const SizedBox(
          width: 160,
          child: MetricCard(
            icon: Icons.star_rounded,
            value: '1.234.567,5',
            unit: 'PT',
            label: 'Punteggio',
          ),
        ),
        theme: buildAppTheme(),
      ),
    );

    final cifra = tester.widget<Text>(find.text('1.234.567,5'));
    expect(cifra.overflow, TextOverflow.ellipsis);
    expect(cifra.maxLines, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('resta azionabile quando ha onTap', (tester) async {
    var toccata = 0;
    await tester.pumpWidget(host(onTap: () => toccata++));

    await tester.tap(find.byType(MetricCard));
    await tester.pump();
    expect(toccata, 1);
  });
}
