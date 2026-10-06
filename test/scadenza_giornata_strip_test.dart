import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/schieramento_window.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/features/calendar/widgets/scadenza_giornata_strip.dart';

final _g1 = FantagiornataModel(
  id: 'g01',
  numero: 1,
  stato: StatoGiornata.aperta,
  dataInizio: DateTime(2026, 10, 10),
  dataFine: DateTime(2026, 10, 11, 23, 59),
  deadline: DateTime(2026, 10, 10, 12),
);

Future<void> _mostra(
  WidgetTester tester,
  FinestraSchieramento finestra, {
  required DateTime now,
  VoidCallback? onTap,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(
        body: ScadenzaGiornataStrip(
          finestra: finestra,
          now: () => now,
          onTap: onTap,
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('finestra aperta: scadenza con la data, evento e conto', (
    tester,
  ) async {
    var toccata = false;
    await _mostra(
      tester,
      FinestraSchieramento(
        aperta: true,
        giornataTarget: _g1,
        termine: _g1.deadline,
      ),
      now: DateTime(2026, 10, 7, 10),
      onTap: () => toccata = true,
    );

    expect(find.text('SCADENZA FORMAZIONI'), findsOneWidget);
    expect(find.text('Sab 10/10/26 · ore 12:00'), findsOneWidget);
    expect(find.text('1ª giornata · Campionati a squadre'), findsOneWidget);
    expect(find.text('3g 2h'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('scadenza-giornata-strip')));
    expect(toccata, isTrue);
  });

  testWidgets('sotto le 24 ore la fascia diventa urgente', (tester) async {
    await _mostra(
      tester,
      FinestraSchieramento(
        aperta: true,
        giornataTarget: _g1,
        termine: _g1.deadline,
      ),
      now: DateTime(2026, 10, 10, 9),
    );

    expect(find.byIcon(Icons.alarm_rounded), findsOneWidget);
    expect(find.text('3h 00m'), findsOneWidget);
  });

  testWidgets('non ancora aperta: dice quando si apre', (tester) async {
    await _mostra(
      tester,
      FinestraSchieramento(
        aperta: false,
        motivo: MotivoFinestraSchieramento.nonAncoraAperta,
        giornataTarget: _g1,
        termine: _g1.deadline,
        apertura: DateTime(2026, 10, 3),
      ),
      now: DateTime(2026, 10, 1),
    );

    expect(find.text('apre tra 2 giorni'), findsOneWidget);
  });

  testWidgets('senza giornata a calendario non mostra nulla', (tester) async {
    await _mostra(
      tester,
      const FinestraSchieramento(
        aperta: false,
        motivo: MotivoFinestraSchieramento.indisponibile,
      ),
      now: DateTime(2026, 10, 1),
    );

    expect(find.byKey(const ValueKey('scadenza-giornata-strip')), findsNothing);
  });
}
