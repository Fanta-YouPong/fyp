import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/schieramento_window.dart';

FantagiornataModel _g(
  int numero, {
  required StatoGiornata stato,
  DateTime? inizio,
  DateTime? fine,
  DateTime? deadline,
}) => FantagiornataModel(
  id: 'g$numero',
  numero: numero,
  stato: stato,
  dataInizio: inizio,
  dataFine: fine,
  deadline: deadline,
);

void main() {
  final g1Inizio = DateTime(2026, 7, 11, 14);
  final g1Fine = DateTime(2026, 7, 11, 20);
  final g2Inizio = DateTime(2026, 7, 18, 14);

  group('finestraSchieramento', () {
    test('senza calendario resta fail-open', () {
      final f = finestraSchieramento(const [], DateTime(2026, 7, 6));

      expect(f.aperta, isTrue);
      expect(f.motivo, MotivoFinestraSchieramento.disponibile);
      expect(f.giornataTarget, isNull);
      expect(f.termine, isNull);
    });

    test('senza target non calcolati resta fail-open', () {
      final calcolata = _g(
        1,
        stato: StatoGiornata.calcolata,
        inizio: g1Inizio,
        fine: g1Fine,
      );

      final f = finestraSchieramento([calcolata], DateTime(2026, 7, 6));

      expect(f.aperta, isTrue);
      expect(f.giornataTarget, isNull);
    });

    test('programmata e datata è chiusa perché non ancora aperta', () {
      final programmata = _g(
        1,
        stato: StatoGiornata.programmata,
        inizio: g1Inizio,
      );

      final f = finestraSchieramento([programmata], DateTime(2026, 7, 6));

      expect(f.aperta, isFalse);
      expect(f.motivo, MotivoFinestraSchieramento.nonAncoraAperta);
      expect(f.giornataTarget, programmata);
    });

    test('aperta prima della deadline salvata è modificabile', () {
      final deadline = DateTime(2026, 7, 11, 12);
      final aperta = _g(
        1,
        stato: StatoGiornata.aperta,
        inizio: g1Inizio,
        deadline: deadline,
      );

      final f = finestraSchieramento([
        aperta,
      ], deadline.subtract(const Duration(seconds: 1)));

      expect(f.aperta, isTrue);
      expect(f.motivo, MotivoFinestraSchieramento.disponibile);
      expect(f.termine, deadline);
    });

    test('esattamente alla deadline salvata è bloccata', () {
      final deadline = DateTime(2026, 7, 11, 12);
      final aperta = _g(
        1,
        stato: StatoGiornata.aperta,
        inizio: g1Inizio,
        fine: g1Fine,
        deadline: deadline,
      );

      final f = finestraSchieramento([aperta], deadline);

      expect(f.aperta, isFalse);
      expect(f.motivo, MotivoFinestraSchieramento.bloccata);
      expect(f.termine, deadline);
      expect(f.prossimaApertura, isNull);
    });

    test('senza deadline usa dataInizio meno 15 minuti', () {
      final aperta = _g(1, stato: StatoGiornata.aperta, inizio: g1Inizio);

      final f = finestraSchieramento([aperta], DateTime(2026, 7, 10));

      expect(f.aperta, isTrue);
      expect(f.termine, g1Inizio.subtract(const Duration(minutes: 15)));
    });

    test('stato chiuso blocca anche prima della deadline', () {
      final chiusa = _g(
        1,
        stato: StatoGiornata.chiusa,
        inizio: g1Inizio,
        deadline: DateTime(2026, 7, 11, 12),
      );

      final f = finestraSchieramento([chiusa], DateTime(2026, 7, 10));

      expect(f.aperta, isFalse);
      expect(f.motivo, MotivoFinestraSchieramento.bloccata);
    });

    test('sceglie il primo target datato non calcolato', () {
      final calcolata = _g(1, stato: StatoGiornata.calcolata, inizio: g1Inizio);
      final successiva = _g(2, stato: StatoGiornata.aperta, inizio: g2Inizio);

      final f = finestraSchieramento([
        successiva,
        calcolata,
      ], DateTime(2026, 7, 10));

      expect(f.giornataTarget, successiva);
    });

    test('giornate senza dataInizio sono ignorate', () {
      final senzaData = _g(1, stato: StatoGiornata.programmata);

      final f = finestraSchieramento([senzaData], DateTime(2026, 7, 6));

      expect(f.aperta, isTrue);
      expect(f.giornataTarget, isNull);
    });
  });
}
