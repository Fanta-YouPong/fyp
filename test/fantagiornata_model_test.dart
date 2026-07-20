import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';

void main() {
  group('FantagiornataModel.tipoFromString', () {
    test('riconosce i valori validi', () {
      expect(
        FantagiornataModel.tipoFromString('campionato'),
        TipoGiornata.campionato,
      );
      expect(FantagiornataModel.tipoFromString('torneo'), TipoGiornata.torneo);
      expect(FantagiornataModel.tipoFromString('ci'), TipoGiornata.ci);
      expect(
        FantagiornataModel.tipoFromString('giovanile'),
        TipoGiornata.giovanile,
      );
    });

    test('valore sconosciuto o null ⇒ campionato (default)', () {
      expect(FantagiornataModel.tipoFromString('boh'), TipoGiornata.campionato);
      expect(FantagiornataModel.tipoFromString(null), TipoGiornata.campionato);
    });
  });

  group('FantagiornataModel.statoFromString', () {
    test('riconosce i valori validi', () {
      expect(
        FantagiornataModel.statoFromString('aperta'),
        StatoGiornata.aperta,
      );
      expect(
        FantagiornataModel.statoFromString('chiusa'),
        StatoGiornata.chiusa,
      );
      expect(
        FantagiornataModel.statoFromString('calcolata'),
        StatoGiornata.calcolata,
      );
    });

    test('valore sconosciuto o null ⇒ programmata (default)', () {
      expect(
        FantagiornataModel.statoFromString('xxx'),
        StatoGiornata.programmata,
      );
      expect(
        FantagiornataModel.statoFromString(null),
        StatoGiornata.programmata,
      );
    });
  });

  group('FantagiornataModel.isSchierabile', () {
    test('vero solo se aperta', () {
      const base = FantagiornataModel(id: 'g1', numero: 1);
      expect(base.isSchierabile, isFalse); // default programmata
      expect(
        FantagiornataModel(
          id: 'g1',
          numero: 1,
          stato: StatoGiornata.aperta,
        ).isSchierabile,
        isTrue,
      );
      expect(
        FantagiornataModel(
          id: 'g1',
          numero: 1,
          stato: StatoGiornata.chiusa,
        ).isSchierabile,
        isFalse,
      );
    });
  });
}
