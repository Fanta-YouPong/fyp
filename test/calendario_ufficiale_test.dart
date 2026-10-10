import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/constants/calendario_fyp_2026_27.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/schieramento_window.dart';
import 'package:fyp/core/utils/date_format_it.dart';

/// Mezzanotte di Roma del giorno dato, come la scrive l'importer del
/// calendario: 22:00 UTC del giorno prima con l'ora legale, 23:00 con la
/// solare.
DateTime _mezzanotteRoma(int anno, int mese, int giorno) {
  final legale =
      mese > 3 && mese < 10 ||
      (mese == 10 && giorno < 25) ||
      (mese == 3 && giorno > 28);
  return DateTime.utc(
    anno,
    mese,
    giorno,
  ).subtract(Duration(hours: legale ? 2 : 1));
}

void main() {
  group('calendario ufficiale 2026/27', () {
    test('ha venti giornate, numerate da 1 a 20 senza buchi', () {
      expect(kCalendarioFyp202627, hasLength(20));
      expect(
        kCalendarioFyp202627.map((v) => v.numero),
        List.generate(20, (i) => i + 1),
      );
    });

    test('ogni voce si ritrova dal giorno italiano d\'inizio', () {
      for (final v in kCalendarioFyp202627) {
        final inizio = _mezzanotteRoma(v.anno, v.mese, v.giorno);
        expect(
          voceCalendarioUfficiale(v.numero, inizio),
          same(v),
          reason: 'giornata ${v.numero}',
        );
      }
    });

    test('numero giusto ma giorno diverso: nessuna descrizione', () {
      // Una giornata spostata non deve raccontare l'evento previsto.
      expect(voceCalendarioUfficiale(1, _mezzanotteRoma(2026, 10, 17)), isNull);
      expect(voceCalendarioUfficiale(1, null), isNull);
      expect(
        voceCalendarioUfficiale(21, _mezzanotteRoma(2026, 10, 10)),
        isNull,
      );
    });

    test('i testi del calendario pubblicato', () {
      String? evento(int n) => kCalendarioFyp202627[n - 1].evento;
      String? nota(int n) => kCalendarioFyp202627[n - 1].nota;

      expect(evento(1), 'Campionati a squadre');
      expect(nota(1), isNull);
      expect(nota(3), contains('V giornata di Serie A1 M'));
      expect(nota(3), contains('IV di Serie A1 F'));
      expect(nota(4), 'Inclusa la III giornata di Serie A2 F');
      expect(evento(6), 'Tornei nazionali di categoria');
      expect(
        nota(8),
        'Incluse la VII giornata di Serie A1 M, la VII di Serie A1 F e la V di Serie A2 F',
      );
      expect(evento(13), 'Torneo assoluto');
      expect(evento(15), contains('U21 e U19'));
      expect(nota(12), 'Inclusa la II giornata di ritorno di Serie A2 F');
      expect(nota(16), 'Inclusa la IV giornata di ritorno di Serie A2 F');
    });
  });

  group('FantagiornataModel: evento e nota', () {
    final inizioG3 = _mezzanotteRoma(2026, 11, 2);

    test('senza campi propri ripiega sul calendario pubblicato', () {
      final g = FantagiornataModel(id: 'g03', numero: 3, dataInizio: inizioG3);
      expect(g.titoloEvento, 'Campionati a squadre');
      expect(g.notaEvento, contains('Serie A1 M'));
    });

    test('i campi del documento vincono, e non ereditano la nota', () {
      final g = FantagiornataModel(
        id: 'g03',
        numero: 3,
        dataInizio: inizioG3,
        evento: 'Evento rinviato',
      );
      expect(g.titoloEvento, 'Evento rinviato');
      expect(g.notaEvento, isNull);
    });

    test('giornata fuori calendario: nessun testo inventato', () {
      final g = FantagiornataModel(
        id: 'g03',
        numero: 3,
        dataInizio: DateTime.utc(2025, 1, 1),
      );
      expect(g.titoloEvento, isNull);
      expect(g.notaEvento, isNull);
    });
  });

  group('etichettaScadenza', () {
    test(
      'formazioni per le giornate di campionato, pronostici per i tornei',
      () {
        expect(
          etichettaScadenza(TipoGiornata.campionato),
          'Scadenza formazioni',
        );
        expect(
          etichettaScadenza(TipoGiornata.giovanile),
          'Scadenza formazioni',
        );
        expect(etichettaScadenza(TipoGiornata.torneo), 'Scadenza pronostici');
        expect(etichettaScadenza(TipoGiornata.ci), 'Scadenza pronostici');
      },
    );
  });

  group('formattazione delle date del calendario', () {
    test('data e ora con il giorno della settimana', () {
      expect(
        formatDataOraIt(DateTime(2026, 10, 10, 12)),
        'Sab 10/10/26 · ore 12:00',
      );
      expect(
        formatDataOraIt(DateTime(2026, 12, 3, 23, 59)),
        'Gio 03/12/26 · ore 23:59',
      );
    });

    test('periodo con l\'articolo eliso davanti a 1, 8 e 11', () {
      expect(
        formatPeriodoIt(DateTime(2026, 10, 10), DateTime(2026, 10, 11, 23, 59)),
        "Dal 10/10/26 all'11/10/26",
      );
      expect(
        formatPeriodoIt(DateTime(2026, 11, 2), DateTime(2026, 11, 8, 23, 59)),
        "Dal 02/11/26 all'08/11/26",
      );
      expect(
        formatPeriodoIt(DateTime(2027, 1, 1), DateTime(2027, 1, 5)),
        "Dall'01/01/27 al 05/01/27",
      );
      expect(
        formatPeriodoIt(DateTime(2027, 5, 17), DateTime(2027, 5, 30, 23, 59)),
        'Dal 17/05/27 al 30/05/27',
      );
    });

    test('inizio e fine nello stesso giorno', () {
      expect(
        formatPeriodoIt(DateTime(2026, 10, 10), DateTime(2026, 10, 10, 23)),
        'Il 10/10/26',
      );
    });

    test('mese e anno', () {
      expect(formatMeseAnnoIt(DateTime(2026, 10, 10)), 'Ottobre 2026');
    });

    test('quanto manca, con l\'accordo di numero anche a 1', () {
      expect(formatTraIt(const Duration(days: 3, hours: 2)), 'tra 3 giorni');
      expect(formatTraIt(const Duration(days: 1)), 'tra 1 giorno');
      expect(formatTraIt(const Duration(hours: 1, minutes: 5)), 'tra 1 ora');
      expect(formatTraIt(const Duration(minutes: 12)), 'tra 12 minuti');
      expect(formatTraIt(const Duration(seconds: 20)), 'tra meno di un minuto');
      expect(formatTraIt(const Duration(minutes: -5)), 'tra meno di un minuto');
    });
  });
}
