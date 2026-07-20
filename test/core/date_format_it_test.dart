import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/utils/date_format_it.dart';

void main() {
  test('countdown giorni/ore/minuti', () {
    expect(
      formatCountdown(const Duration(days: 2, hours: 14, minutes: 30)),
      '2g 14h 30m',
    );
  });

  test('countdown sotto il giorno', () {
    expect(formatCountdown(const Duration(hours: 3, minutes: 5)), '0g 3h 5m');
  });

  test('countdown negativo → zero', () {
    expect(formatCountdown(const Duration(seconds: -10)), '0g 0h 0m');
  });

  test('scadenza in italiano', () {
    // 2026-09-19 è un sabato.
    expect(formatScadenzaIt(DateTime(2026, 9, 19, 15, 0)), 'Sabato, ore 15:00');
  });

  test('scadenza con minuti a due cifre', () {
    expect(formatScadenzaIt(DateTime(2026, 9, 14, 9, 5)), 'Lunedì, ore 09:05');
  });
}
