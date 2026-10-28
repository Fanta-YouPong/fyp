import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/schieramento_window.dart';

void main() {
  final end = DateTime.parse('2026-10-18T21:59:00Z');
  final next = FantagiornataModel(
    id: 'g03',
    numero: 3,
    dataInizio: DateTime.utc(2026, 11, 2, 16, 15),
    aperturaAt: end,
    deadline: DateTime.utc(2026, 11, 2, 16),
  );
  FantagiornataModel previous(DateTime? fine) => FantagiornataModel(
    id: 'g02',
    numero: 2,
    stato: StatoGiornata.chiusa,
    dataInizio: DateTime.utc(2026, 10, 17, 12),
    dataFine: fine,
    deadline: DateTime.utc(2026, 10, 17, 11, 45),
  );
  test('pending previous advances strictly after its coherent sport end', () {
    for (final offset in [-1, 0]) {
      final f = finestraSchieramento([
        next,
        previous(end),
      ], end.add(Duration(milliseconds: offset)));
      expect(f.aperta, isFalse);
      expect(f.giornataTarget?.id, 'g02');
    }
    final f = finestraSchieramento([
      next,
      previous(end),
    ], end.add(const Duration(milliseconds: 1)));
    expect(f.aperta, isTrue);
    expect(f.giornataTarget?.id, 'g03');
  });
  test('missing or incoherent end fails closed until calculated', () {
    for (final fine in [null, DateTime.utc(2026, 10, 16)]) {
      expect(
        finestraSchieramento([
          previous(fine),
          next,
        ], end.add(const Duration(milliseconds: 1))).aperta,
        isFalse,
      );
    }
  });
  test(
    'premature calculation cannot open next during coherent sporting period',
    () {
      final calculated = FantagiornataModel(
        id: 'g02',
        numero: 2,
        stato: StatoGiornata.calcolata,
        dataInizio: DateTime.utc(2026, 10, 17, 12),
        deadline: DateTime.utc(2026, 10, 17, 11, 45),
        dataFine: end,
      );
      final f = finestraSchieramento([calculated, next], end);
      expect(f.aperta, isFalse);
      expect(f.giornataTarget?.id, 'g02');
    },
  );
}
