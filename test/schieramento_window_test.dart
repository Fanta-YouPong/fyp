import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/schieramento_window.dart';

FantagiornataModel _g(int numero, {DateTime? inizio, DateTime? fine}) =>
    FantagiornataModel(
      id: 'g$numero',
      numero: numero,
      dataInizio: inizio,
      dataFine: fine,
    );

void main() {
  // Calendario di prova: g1 sabato 14:00-20:00, g2 sabato successivo.
  final g1Inizio = DateTime(2026, 7, 11, 14, 0);
  final g1Fine = DateTime(2026, 7, 11, 20, 0);
  final g2Inizio = DateTime(2026, 7, 18, 14, 0);
  final g1 = _g(1, inizio: g1Inizio, fine: g1Fine);
  final g2 = _g(2, inizio: g2Inizio, fine: DateTime(2026, 7, 18, 20, 0));

  group('finestraSchieramento', () {
    test('senza calendario: fail-open (aperta, nessun target)', () {
      final f = finestraSchieramento(const [], DateTime(2026, 7, 6));
      expect(f.aperta, isTrue);
      expect(f.giornataTarget, isNull);
      expect(f.termine, isNull);
    });

    test('tutte le giornate concluse: fail-open', () {
      final f = finestraSchieramento([g1, g2], DateTime(2026, 8, 1));
      expect(f.aperta, isTrue);
      expect(f.giornataTarget, isNull);
    });

    test('ben prima della giornata: aperta con termine a inizio-15min', () {
      final f = finestraSchieramento([g1, g2], DateTime(2026, 7, 10, 12, 0));
      expect(f.aperta, isTrue);
      expect(f.giornataTarget, g1);
      expect(f.termine, g1Inizio.subtract(const Duration(minutes: 15)));
      expect(f.prossimaApertura, isNull);
    });

    test('esattamente al termine (inizio-15min): chiusa', () {
      final f = finestraSchieramento([
        g1,
        g2,
      ], g1Inizio.subtract(const Duration(minutes: 15)));
      expect(f.aperta, isFalse);
      expect(f.giornataTarget, g1);
      expect(f.prossimaApertura, g1Fine);
    });

    test('durante la giornata: chiusa, riapre a fine giornata', () {
      final f = finestraSchieramento([g1, g2], DateTime(2026, 7, 11, 16, 0));
      expect(f.aperta, isFalse);
      expect(f.prossimaApertura, g1Fine);
    });

    test('dopo la fine di g1: target g2, di nuovo aperta', () {
      final f = finestraSchieramento([g1, g2], DateTime(2026, 7, 12, 10, 0));
      expect(f.aperta, isTrue);
      expect(f.giornataTarget, g2);
      expect(f.termine, g2Inizio.subtract(const Duration(minutes: 15)));
    });

    test(
      'ordine di input irrilevante (sceglie la piu vicina non conclusa)',
      () {
        final f = finestraSchieramento([g2, g1], DateTime(2026, 7, 10, 12, 0));
        expect(f.giornataTarget, g1);
      },
    );

    test('giornata senza dataFine: fine efficace = dataInizio', () {
      final senzaFine = _g(3, inizio: g1Inizio);
      // Subito dopo l'inizio la giornata è considerata conclusa: fail-open.
      final f = finestraSchieramento([
        senzaFine,
      ], g1Inizio.add(const Duration(minutes: 1)));
      expect(f.aperta, isTrue);
      expect(f.giornataTarget, isNull);
    });

    test('giornate senza dataInizio ignorate', () {
      final senzaDate = _g(4);
      final f = finestraSchieramento([senzaDate], DateTime(2026, 7, 6));
      expect(f.aperta, isTrue);
      expect(f.giornataTarget, isNull);
    });
  });
}
