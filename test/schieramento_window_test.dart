import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/schieramento_window.dart';
import 'package:fyp/core/models/stato_beta.dart';

/// Gemello di `gestfyp/functions/test/lineup_window.test.js`: gli stessi casi
/// devono dare lo stesso esito sui due lati, altrimenti la UI mostra un
/// pulsante che il server rifiuta (o lo nasconde quando invece si potrebbe
/// salvare).
FantagiornataModel _g(
  int numero, {
  required StatoGiornata stato,
  DateTime? inizio,
  DateTime? deadline,
  DateTime? aperturaAt,
  String? id,
}) => FantagiornataModel(
  id: id ?? 'g$numero',
  numero: numero,
  stato: stato,
  dataInizio: inizio,
  deadline: deadline,
  aperturaAt: aperturaAt,
);

void main() {
  final now = DateTime(2026, 7, 20, 15);
  final prima = DateTime(2026, 7, 20, 14);
  final dopo = DateTime(2026, 7, 20, 16);
  final moltoDopo = DateTime(2026, 7, 27, 18);

  group('Caso A — la giornata futura e schierabile', () {
    test('programmata con deadline futura: APERTA', () {
      // Era il difetto principale: una giornata regolarmente a calendario,
      // con la deadline lontana giorni, teneva la formazione chiusa in attesa
      // che un amministratore commutasse lo stato.
      final f = finestraSchieramento([
        _g(1, stato: StatoGiornata.programmata, inizio: dopo, deadline: dopo),
      ], now);

      expect(f.aperta, isTrue);
      expect(f.motivo, MotivoFinestraSchieramento.disponibile);
      expect(f.giornataTarget?.id, 'g1');
    });

    test('programmata lontanissima: APERTA (la distanza non conta)', () {
      final f = finestraSchieramento([
        _g(
          3,
          stato: StatoGiornata.programmata,
          inizio: moltoDopo,
          deadline: moltoDopo,
        ),
      ], now);

      expect(f.aperta, isTrue);
    });

    test('aperta con deadline futura: APERTA', () {
      final f = finestraSchieramento([
        _g(1, stato: StatoGiornata.aperta, inizio: dopo, deadline: dopo),
      ], now);

      expect(f.aperta, isTrue);
      expect(f.termine, dopo);
    });

    test('deadline assente: si usa dataInizio - 15 minuti', () {
      final inizio = now.add(const Duration(minutes: 10));
      final f = finestraSchieramento([
        _g(1, stato: StatoGiornata.programmata, inizio: inizio),
      ], now);

      // termine = inizio-15min, gia' passato.
      expect(f.aperta, isFalse);
      expect(f.motivo, MotivoFinestraSchieramento.attesaCalcolo);
      expect(f.termine, inizio.subtract(kAnticipoBlocco));
    });
  });

  group('Caso B — dopo la deadline si chiude e NON si avanza', () {
    test('deadline appena trascorsa: CHIUSA, in attesa del calcolo', () {
      final deadline = DateTime(2026, 7, 20, 14, 45);
      final f = finestraSchieramento([
        _g(3, stato: StatoGiornata.aperta, inizio: now, deadline: deadline),
      ], DateTime(2026, 7, 20, 14, 50));

      expect(f.aperta, isFalse);
      expect(f.motivo, MotivoFinestraSchieramento.attesaCalcolo);
      expect(f.messaggio, kLineupWaitingCalcMessage);
    });

    test('giornata scaduta e non calcolata: la successiva resta chiusa', () {
      // Scelta deliberata: finche' la n non e' calcolata non si accettano
      // formazioni per la n+1, perche' lo snapshot della n potrebbe non
      // essere ancora stato congelato.
      final f = finestraSchieramento([
        _g(1, stato: StatoGiornata.chiusa, inizio: prima, deadline: prima),
        _g(
          2,
          stato: StatoGiornata.programmata,
          inizio: moltoDopo,
          deadline: moltoDopo,
        ),
      ], now);

      expect(f.aperta, isFalse);
      expect(f.motivo, MotivoFinestraSchieramento.attesaCalcolo);
      expect(f.giornataTarget?.id, 'g1', reason: 'il target NON avanza');
    });

    test('il confine e inclusivo: a T la finestra e gia chiusa', () {
      final t = DateTime(2026, 7, 20, 14, 45);
      final g = _g(1, stato: StatoGiornata.aperta, inizio: now, deadline: t);

      expect(
        finestraSchieramento([
          g,
        ], t.subtract(const Duration(seconds: 1))).aperta,
        isTrue,
      );
      expect(finestraSchieramento([g], t).aperta, isFalse);
      expect(
        finestraSchieramento([g], t.add(const Duration(seconds: 1))).aperta,
        isFalse,
      );
    });

    test('pagina lasciata aperta: lo stesso target cambia esito', () {
      final deadline = DateTime(2026, 7, 20, 15, 30);
      final g = _g(
        1,
        stato: StatoGiornata.programmata,
        inizio: dopo,
        deadline: deadline,
      );

      expect(finestraSchieramento([g], now).aperta, isTrue);
      expect(
        finestraSchieramento([g], DateTime(2026, 7, 20, 15, 31)).aperta,
        isFalse,
      );
    });
  });

  group('Caso C — calcolata la giornata, si apre la successiva', () {
    test('calcolata: il target passa alla programmata successiva', () {
      final f = finestraSchieramento([
        _g(1, stato: StatoGiornata.calcolata, inizio: prima, deadline: prima),
        _g(
          2,
          stato: StatoGiornata.programmata,
          inizio: moltoDopo,
          deadline: moltoDopo,
        ),
      ], now);

      expect(f.aperta, isTrue, reason: 'anche se mancano giorni');
      expect(f.giornataTarget?.id, 'g2');
    });

    test('target = PRIMA giornata utile per dataInizio', () {
      final f = finestraSchieramento([
        _g(3, stato: StatoGiornata.programmata, inizio: DateTime(2026, 7, 25)),
        _g(1, stato: StatoGiornata.calcolata, inizio: DateTime(2026, 7, 13)),
        _g(2, stato: StatoGiornata.programmata, inizio: dopo, deadline: dopo),
      ], now);

      expect(f.aperta, isTrue);
      expect(f.giornataTarget?.id, 'g2');
    });
  });

  group('Assenza di calendario', () {
    test('nessuna giornata: CHIUSA con stato esplicito, non un errore', () {
      final f = finestraSchieramento(const [], now);

      expect(f.aperta, isFalse);
      expect(f.motivo, MotivoFinestraSchieramento.indisponibile);
      expect(f.giornataTarget, isNull);
      expect(f.messaggio, kLineupNoMatchdayMessage);
    });

    test('tutte calcolate: CHIUSA', () {
      final f = finestraSchieramento([
        _g(1, stato: StatoGiornata.calcolata, inizio: prima),
      ], now);

      expect(f.aperta, isFalse);
      expect(f.motivo, MotivoFinestraSchieramento.indisponibile);
    });
  });

  group('Override amministrativo', () {
    test('chiusura forzata: CHIUSA anche pre-deadline', () {
      final g = _g(
        1,
        stato: StatoGiornata.programmata,
        inizio: dopo,
        deadline: dopo,
      );
      final f = finestraSchieramento([g], now, mode: BetaMode.forcedClosed);

      expect(f.aperta, isFalse);
      expect(f.motivo, MotivoFinestraSchieramento.chiusaDaAdmin);
      expect(f.messaggio, kLineupClosedByAdminMessage);
    });

    test('override rimosso: torna APERTA senza altri interventi', () {
      final g = _g(
        1,
        stato: StatoGiornata.programmata,
        inizio: dopo,
        deadline: dopo,
      );

      expect(
        finestraSchieramento([g], now, mode: BetaMode.forcedClosed).aperta,
        isFalse,
      );
      expect(finestraSchieramento([g], now).aperta, isTrue);
    });

    test('override non riapre una giornata gia scaduta', () {
      final g = _g(
        1,
        stato: StatoGiornata.aperta,
        inizio: prima,
        deadline: prima,
      );

      expect(
        finestraSchieramento([g], now, mode: BetaMode.automatic).aperta,
        isFalse,
      );
    });
  });

  group('Casi limite dei dati', () {
    test('date sovrapposte: ordine deterministico sull id', () {
      final a = _g(
        1,
        id: 'gb',
        stato: StatoGiornata.programmata,
        inizio: dopo,
        deadline: dopo,
      );
      final b = _g(
        2,
        id: 'ga',
        stato: StatoGiornata.programmata,
        inizio: dopo,
        deadline: dopo,
      );

      expect(finestraSchieramento([a, b], now).giornataTarget?.id, 'ga');
      expect(
        finestraSchieramento([b, a], now).giornataTarget?.id,
        'ga',
        reason: "l'ordine di lettura da Firestore non deve contare",
      );
    });

    test('giornata senza date: ignorata, non fa da tappo', () {
      final f = finestraSchieramento([
        _g(9, id: 'g0', stato: StatoGiornata.programmata),
        _g(1, stato: StatoGiornata.programmata, inizio: dopo, deadline: dopo),
      ], now);

      expect(f.aperta, isTrue);
      expect(f.giornataTarget?.id, 'g1');
    });

    test('unica giornata senza date: CHIUSA', () {
      final f = finestraSchieramento([
        _g(9, id: 'g0', stato: StatoGiornata.programmata),
      ], now);

      expect(f.aperta, isFalse);
      expect(f.motivo, MotivoFinestraSchieramento.indisponibile);
    });
  });

  group("Caso F — l'apertura è l'altro estremo della finestra", () {
    // Beta del 25/07/2026: pubblicata la giornata 1 alle 21:03, la giornata 2
    // — che il calendario apriva alle 23:00 — è diventata subito schierabile,
    // mentre la stessa app la mostrava ancora "In programma".
    test('prima di aperturaAt: CHIUSA, con la data di apertura', () {
      final f = finestraSchieramento([
        _g(
          2,
          stato: StatoGiornata.programmata,
          aperturaAt: dopo,
          inizio: moltoDopo,
          deadline: moltoDopo,
        ),
      ], now);

      expect(f.aperta, isFalse);
      expect(f.motivo, MotivoFinestraSchieramento.nonAncoraAperta);
      expect(f.giornataTarget?.id, 'g2');
      expect(f.apertura, dopo);
      expect(f.termine, moltoDopo);
      expect(f.messaggio, contains('si aprono'));
    });

    test('esattamente ad aperturaAt: APERTA (estremo incluso)', () {
      final f = finestraSchieramento([
        _g(
          2,
          stato: StatoGiornata.programmata,
          aperturaAt: now,
          inizio: moltoDopo,
          deadline: moltoDopo,
        ),
      ], now);

      expect(f.aperta, isTrue);
      expect(f.motivo, MotivoFinestraSchieramento.disponibile);
    });

    test('senza aperturaAt il comportamento è quello di prima: APERTA', () {
      final f = finestraSchieramento([
        _g(2, stato: StatoGiornata.programmata, inizio: dopo, deadline: dopo),
      ], now);

      expect(f.aperta, isTrue);
      expect(f.apertura, isNull);
    });

    test('deadline scaduta batte apertura futura (dato incoerente)', () {
      final f = finestraSchieramento([
        _g(
          2,
          stato: StatoGiornata.programmata,
          aperturaAt: moltoDopo,
          inizio: prima,
          deadline: prima,
        ),
      ], now);

      expect(f.aperta, isFalse);
      expect(f.motivo, MotivoFinestraSchieramento.attesaCalcolo);
    });

    test("l'apertura forzata dall'admin scavalca anche aperturaAt", () {
      final f = finestraSchieramento(
        [
          _g(
            2,
            stato: StatoGiornata.programmata,
            aperturaAt: moltoDopo,
            inizio: moltoDopo,
            deadline: moltoDopo,
          ),
        ],
        now,
        mode: BetaMode.forcedOpen,
        giornataForzataId: 'g2',
      );

      expect(f.aperta, isTrue);
      expect(f.motivo, MotivoFinestraSchieramento.apertaDaAdmin);
    });

    test('la chiusura forzata resta prioritaria e dice quale giornata', () {
      final f = finestraSchieramento(
        [
          _g(
            2,
            stato: StatoGiornata.programmata,
            aperturaAt: dopo,
            inizio: moltoDopo,
            deadline: moltoDopo,
          ),
        ],
        now,
        mode: BetaMode.forcedClosed,
      );

      expect(f.aperta, isFalse);
      expect(f.motivo, MotivoFinestraSchieramento.chiusaDaAdmin);
      expect(f.giornataTarget?.id, 'g2');
    });
  });

  group('Orologio', () {
    test("l'esito dipende solo dal now in ingresso", () {
      // La funzione non legge alcun orologio: un telefono con l'ora
      // manomessa non puo' influenzarla dall'interno, e il salvataggio e'
      // comunque riverificato dal server.
      final g = _g(
        1,
        stato: StatoGiornata.programmata,
        inizio: dopo,
        deadline: dopo,
      );

      expect(finestraSchieramento([g], prima).aperta, isTrue);
      expect(finestraSchieramento([g], moltoDopo).aperta, isFalse);
    });
  });
}
