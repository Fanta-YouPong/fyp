import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/widgets/avviso_chiudibile.dart';
import 'package:fyp/core/widgets/global_strip.dart';
import 'package:fyp/core/widgets/status_banner.dart';

// Regola del titolare (14/10/2026): ogni avviso ha una X per chiuderlo.

Widget _app(Widget child) => MaterialApp(
  home: Scaffold(body: Column(children: [child])),
);

final _x = find.byTooltip('Chiudi avviso');

void main() {
  group('StatusBanner', () {
    testWidgets('ha la X di norma, e la X lo chiude', (tester) async {
      await tester.pumpWidget(
        _app(const StatusBanner(kind: StatusKind.warning, message: 'Attento')),
      );
      expect(_x, findsOneWidget);

      await tester.tap(_x);
      await tester.pump();
      expect(find.text('Attento'), findsNothing);
    });

    testWidgets('la X ha un\'area di presa da 48 dp', (tester) async {
      await tester.pumpWidget(
        _app(const StatusBanner(kind: StatusKind.info, message: 'Nota')),
      );
      final area = tester.getSize(find.byType(ChiudiAvvisoButton));
      expect(area.width, greaterThanOrEqualTo(48));
      expect(area.height, greaterThanOrEqualTo(48));
    });

    testWidgets('chiuso resta chiuso ai ridisegni con lo stesso testo', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const StatusBanner(kind: StatusKind.error, message: 'Errore A')),
      );
      await tester.tap(_x);
      await tester.pump();

      await tester.pumpWidget(
        _app(const StatusBanner(kind: StatusKind.error, message: 'Errore A')),
      );
      expect(find.text('Errore A'), findsNothing);
    });

    testWidgets('un testo nuovo è un avviso nuovo: ricompare', (tester) async {
      await tester.pumpWidget(
        _app(const StatusBanner(kind: StatusKind.error, message: 'Errore A')),
      );
      await tester.tap(_x);
      await tester.pump();

      await tester.pumpWidget(
        _app(const StatusBanner(kind: StatusKind.error, message: 'Errore B')),
      );
      expect(find.text('Errore B'), findsOneWidget);
      expect(_x, findsOneWidget);
    });

    testWidgets('con onClose lo stato lo tiene chi lo monta', (tester) async {
      var chiuso = 0;
      await tester.pumpWidget(
        _app(
          StatusBanner(
            kind: StatusKind.warning,
            message: 'Esterno',
            onClose: () => chiuso++,
          ),
        ),
      );
      await tester.tap(_x);
      await tester.pump();
      expect(chiuso, 1);
      // Non si nasconde da solo: decide il chiamante.
      expect(find.text('Esterno'), findsOneWidget);
    });

    testWidgets('chiudibile: false non mostra la X', (tester) async {
      await tester.pumpWidget(
        _app(
          const StatusBanner(
            kind: StatusKind.info,
            message: 'Fisso',
            chiudibile: false,
          ),
        ),
      );
      expect(_x, findsNothing);
    });

    testWidgets('X e link in linea convivono', (tester) async {
      var azione = 0;
      await tester.pumpWidget(
        _app(
          StatusBanner(
            kind: StatusKind.warning,
            message: 'Con azione',
            actionLabel: 'Apri',
            onAction: () => azione++,
          ),
        ),
      );
      await tester.tap(find.text('Apri'));
      expect(azione, 1);
      expect(_x, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('GlobalStrip ha la X e si riapre a messaggio nuovo', (
    tester,
  ) async {
    Widget striscia(String m) => _app(
      GlobalStrip(
        icon: Icons.lock_outline_rounded,
        message: m,
        tone: Colors.orange,
      ),
    );
    await tester.pumpWidget(striscia('Sola lettura'));
    await tester.tap(_x);
    await tester.pump();
    expect(find.text('Sola lettura'), findsNothing);

    await tester.pumpWidget(striscia('Sessione scaduta'));
    expect(find.text('Sessione scaduta'), findsOneWidget);
  });

  testWidgets('AvvisoChiudibile tolto e rimesso ricompare', (tester) async {
    Widget avviso(bool montato) => _app(
      montato
          ? AvvisoChiudibile(
              contenuto: 'x',
              builder: (context, chiudi) => Row(
                children: [
                  const Text('Avviso'),
                  ChiudiAvvisoButton(color: Colors.black, onPressed: chiudi),
                ],
              ),
            )
          : const SizedBox.shrink(),
    );
    await tester.pumpWidget(avviso(true));
    await tester.tap(_x);
    await tester.pump();
    expect(find.text('Avviso'), findsNothing);

    await tester.pumpWidget(avviso(false));
    await tester.pumpWidget(avviso(true));
    expect(find.text('Avviso'), findsOneWidget);
  });
}
