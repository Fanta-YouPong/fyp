import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/services/season_service.dart';

FantagiornataModel g({
  required int numero,
  required StatoGiornata stato,
  DateTime? deadline,
  DateTime? dataInizio,
}) =>
    FantagiornataModel(
      id: 'g$numero',
      numero: numero,
      stato: stato,
      dataInizio: dataInizio,
      deadline: deadline,
    );

void main() {
  final now = DateTime(2026, 9, 10, 12, 0);

  test('lista vuota → null', () {
    expect(prossimaGiornata(const [], now), isNull);
  });

  test('tutte passate → null', () {
    final list = [
      g(numero: 1, stato: StatoGiornata.programmata, deadline: DateTime(2026, 9, 1)),
    ];
    expect(prossimaGiornata(list, now), isNull);
  });

  test('una aperta ha priorità sulle programmate future', () {
    final list = [
      g(numero: 1, stato: StatoGiornata.aperta, deadline: DateTime(2026, 9, 20)),
      g(numero: 2, stato: StatoGiornata.programmata, deadline: DateTime(2026, 9, 12)),
    ];
    expect(prossimaGiornata(list, now)!.numero, 1);
  });

  test('sceglie la programmata futura con scadenza più vicina', () {
    final list = [
      g(numero: 3, stato: StatoGiornata.programmata, deadline: DateTime(2026, 9, 25)),
      g(numero: 2, stato: StatoGiornata.programmata, deadline: DateTime(2026, 9, 14)),
    ];
    expect(prossimaGiornata(list, now)!.numero, 2);
  });

  test('deadline null → usa dataInizio come scadenza', () {
    final list = [
      g(numero: 1, stato: StatoGiornata.programmata, dataInizio: DateTime(2026, 9, 15)),
    ];
    expect(prossimaGiornata(list, now)!.numero, 1);
  });
}
