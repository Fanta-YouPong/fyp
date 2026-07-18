import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/schieramento_window.dart';
import 'package:fyp/features/team/widgets/lineup_lock_badge.dart';

void main() {
  testWidgets('giornata programmata spiega che le formazioni apriranno', (
    tester,
  ) async {
    const message =
        'Le formazioni non sono ancora aperte. Potrai schierare la tua squadra '
        'quando verrà aperta la prossima giornata.';
    final giornata = FantagiornataModel(
      id: 'g1',
      numero: 1,
      stato: StatoGiornata.programmata,
      dataInizio: DateTime(2026, 7, 25, 14),
    );
    final finestra = FinestraSchieramento(
      aperta: false,
      motivo: MotivoFinestraSchieramento.nonAncoraAperta,
      giornataTarget: giornata,
      termine: DateTime(2026, 7, 25, 13, 45),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: LineupLockBadge(finestra: finestra)),
      ),
    );

    expect(find.text(message), findsOneWidget);
    expect(find.textContaining('target'), findsNothing);
    expect(find.textContaining('programmata'), findsNothing);
    expect(find.byIcon(Icons.edit), findsNothing);
    expect(find.byIcon(Icons.save), findsNothing);
  });

  testWidgets('giornata bloccata non promette una riapertura a dataFine', (
    tester,
  ) async {
    final giornata = FantagiornataModel(
      id: 'g1',
      numero: 1,
      stato: StatoGiornata.chiusa,
      dataInizio: DateTime(2026, 7, 25, 14),
      dataFine: DateTime(2026, 7, 25, 20),
    );
    final finestra = FinestraSchieramento(
      aperta: false,
      motivo: MotivoFinestraSchieramento.bloccata,
      giornataTarget: giornata,
      termine: DateTime(2026, 7, 25, 13, 45),
      prossimaApertura: null,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: LineupLockBadge(finestra: finestra)),
      ),
    );

    expect(
      find.text(
        'La formazione è bloccata per la giornata in corso. Potrai modificarla '
        'quando si aprirà la prossima finestra di schieramento.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Riapre'), findsNothing);
  });
}
