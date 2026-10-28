import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/features/calendar/calendar_presentation.dart';

void main() {
  test('domenica 25 ottobre termina: mercoledì 28 ottobre', () {
    expect(
      mercolediRisultati(DateTime.utc(2026, 10, 25, 22, 59)),
      DateTime.utc(2026, 10, 28),
    );
  });

  test('mercoledì di conclusione: il primo successivo è dopo sette giorni', () {
    expect(
      mercolediRisultati(DateTime.utc(2026, 10, 28, 12)),
      DateTime.utc(2026, 11, 4),
    );
  });

  test(
    'date civili di Roma prima e dopo le transizioni di marzo e ottobre',
    () {
      final casi = {
        DateTime.utc(2026, 3, 24, 22, 30): DateTime.utc(2026, 3, 25),
        DateTime.utc(2026, 3, 31, 22, 30): DateTime.utc(2026, 4, 8),
        DateTime.utc(2026, 10, 20, 22, 30): DateTime.utc(2026, 10, 28),
        DateTime.utc(2026, 10, 27, 22, 30): DateTime.utc(2026, 10, 28),
        DateTime.utc(2026, 12, 31, 23, 30): DateTime.utc(2027, 1, 6),
      };
      for (final caso in casi.entries) {
        expect(mercolediRisultati(caso.key), caso.value, reason: '${caso.key}');
        expect(mercolediRisultati(caso.key.toLocal()), caso.value);
      }
    },
  );

  test('avviso solo oltre dataFine inclusiva, fino alla pubblicazione', () {
    final fine = DateTime.utc(2026, 10, 25, 22, 59);
    final g = FantagiornataModel(id: 'g02', numero: 2, dataFine: fine);
    expect(
      avvisoRisultati(g, fine.subtract(const Duration(seconds: 1))),
      isNull,
    );
    expect(avvisoRisultati(g, fine), isNull);
    expect(
      avvisoRisultati(g, fine.add(const Duration(seconds: 1))),
      'Risultati disponibili entro mercoledì 28 ottobre 2026',
    );
    expect(
      avvisoRisultati(
        FantagiornataModel(
          id: 'g02',
          numero: 2,
          dataFine: fine,
          stato: StatoGiornata.calcolata,
        ),
        fine.add(const Duration(days: 1)),
      ),
      isNull,
    );
    expect(
      avvisoRisultati(const FantagiornataModel(id: 'g02', numero: 2), fine),
      isNull,
    );
  });
}
