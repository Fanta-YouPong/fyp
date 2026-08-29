// SCONTRI DIRETTI: il modello, e la sola cosa che il client proietta.
//
// Quello che si prova qui non è che il girone sia giusto — lo prova gestfyp,
// che lo produce — ma che il client lo LEGGA senza perdere niente e non lo
// RIFACCIA. Sono due difetti diversi e il secondo è il pericoloso: un client
// che ricalcolasse un accoppiamento sarebbe un secondo regolamento accanto a
// quello vero, e finché i due coincidono nessuno se ne accorge.
//
// I payload qui sotto hanno la forma esatta dei documenti descritti nel
// contratto `leghe-private-contratto-client.md` §4: chiavi in italiano,
// `risultati` come lista di mappe, soli uid e nessun nome.

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/league_h2h.dart';
import 'package:fyp/core/models/league_model.dart';

/// `leagues/{id}/h2h/calendario` di una lega da quattro, come lo scrive il
/// backend: 3 turni, ogni coppia una volta, agganciato a una fantagiornata
/// REALE (`g07`) e non a un secondo calendario di stagione.
const Map<String, dynamic> kCalendarioRegistrato = {
  'leagueId': 'lega-h2h',
  'seasonId': '2026-27',
  'membri': ['u1', 'u2', 'u3', 'u4'],
  'turniPerCiclo': 3,
  'turni': [
    {
      'turno': 1,
      'incontri': [
        {'casa': 'u1', 'trasferta': 'u4'},
        {'casa': 'u2', 'trasferta': 'u3'},
      ],
    },
    {
      'turno': 2,
      'incontri': [
        {'casa': 'u1', 'trasferta': 'u3'},
        {'casa': 'u4', 'trasferta': 'u2'},
      ],
    },
    {
      'turno': 3,
      'incontri': [
        {'casa': 'u1', 'trasferta': 'u2'},
        {'casa': 'u3', 'trasferta': 'u4'},
      ],
    },
  ],
  'giornataInizialeId': 'g07',
  'numeroIniziale': 7,
};

/// `leagues/{id}/h2hGiornate/g07`: la PRIMA giornata della lega, che è la
/// settima della stagione.
const Map<String, dynamic> kGiornataRegistrata = {
  'leagueId': 'lega-h2h',
  'giornataId': 'g07',
  'numero': 7,
  'indice': 1,
  'ciclo': 1,
  'turno': 1,
  'risultati': [
    {
      'casa': 'u1',
      'trasferta': 'u4',
      'puntiCasa': 84.5,
      'puntiTrasferta': 71,
      'casaSenzaPunteggio': false,
      'trasfertaSenzaPunteggio': false,
      'esito': 'casa',
      'puntiH2HCasa': 3,
      'puntiH2HTrasferta': 0,
    },
    {
      'casa': 'u2',
      'trasferta': 'u3',
      'puntiCasa': 66,
      'puntiTrasferta': 66,
      'casaSenzaPunteggio': false,
      'trasfertaSenzaPunteggio': false,
      'esito': 'pareggio',
      'puntiH2HCasa': 1,
      'puntiH2HTrasferta': 1,
    },
  ],
};

/// `leagues/{id}/h2h/classifica` dopo due giornate, con una PARITÀ: due voci
/// allo stesso rank, che è ciò che significa dense rank.
const Map<String, dynamic> kClassificaRegistrata = {
  'leagueId': 'lega-h2h',
  'voci': [
    {
      'rank': 1,
      'uid': 'u1',
      'punti': 6,
      'giocate': 2,
      'vittorie': 2,
      'pareggi': 0,
      'sconfitte': 0,
      'fantasyFatti': 168.5,
      'fantasySubiti': 130,
    },
    {
      'rank': 2,
      'uid': 'u2',
      'punti': 1,
      'giocate': 2,
      'vittorie': 0,
      'pareggi': 1,
      'sconfitte': 1,
      'fantasyFatti': 120,
      'fantasySubiti': 150,
    },
    {
      'rank': 2,
      'uid': 'u3',
      'punti': 1,
      'giocate': 2,
      'vittorie': 0,
      'pareggi': 1,
      'sconfitte': 1,
      'fantasyFatti': 118,
      'fantasySubiti': 152,
    },
    {
      'rank': 3,
      'uid': 'u4',
      'punti': 0,
      'giocate': 2,
      'vittorie': 0,
      'pareggi': 0,
      'sconfitte': 2,
      'fantasyFatti': 110,
      'fantasySubiti': 170,
    },
  ],
  'giornateCalcolate': 2,
  'turniPerCiclo': 3,
  'ultimaGiornataId': 'g08',
  'ultimoTurno': 2,
  'ultimoCiclo': 1,
};

void main() {
  group('calendario', () {
    test('legge il documento reale senza perdere campi', () {
      final c = H2HCalendario.fromMap('lega-h2h', kCalendarioRegistrato);

      expect(c.leagueId, 'lega-h2h');
      expect(c.seasonId, '2026-27');
      expect(c.membri, ['u1', 'u2', 'u3', 'u4']);
      // N−1 turni con N pari: ogni coppia si incontra esattamente una volta.
      expect(c.turniPerCiclo, 3);
      expect(c.turni, hasLength(3));
      // La fantagiornata è quella REALE: non esiste un secondo calendario.
      expect(c.giornataInizialeId, 'g07');
      expect(c.numeroIniziale, 7);
    });

    test('nel calendario non ci sono NOMI, solo uid', () {
      final c = H2HCalendario.fromMap('lega-h2h', kCalendarioRegistrato);
      // È il requisito di cancellazione dell'account: username, teamName e
      // foto devono sparire da ogni documento leggibile dagli altri membri, e
      // una copia congelata nel calendario sarebbe una copia in più da
      // inseguire.
      for (final t in c.turni) {
        for (final i in t.incontri) {
          expect(i.casa, matches(RegExp(r'^u\d$')));
          expect(i.trasferta, matches(RegExp(r'^u\d$')));
        }
      }
    });

    test('gli incontri si cercano per NUMERO di turno, non per posizione', () {
      // Il turno 2 è il secondo della lista qui, ma è la sua chiave `turno` a
      // dire quale è: appoggiarsi alla posizione funzionerebbe per
      // coincidenza, e smetterebbe senza che nessuno lo colleghi a questa riga.
      final c = H2HCalendario.fromMap('lega-h2h', {
        ...kCalendarioRegistrato,
        'turni': List.of(
          kCalendarioRegistrato['turni'] as List,
        ).reversed.toList(),
      });
      final t2 = c.incontriDelTurno(2);
      expect(t2, hasLength(2));
      expect(t2.first.casa, 'u1');
      expect(t2.first.trasferta, 'u3');
    });

    test('un turno inesistente non è un errore: è una lista vuota', () {
      final c = H2HCalendario.fromMap('lega-h2h', kCalendarioRegistrato);
      expect(c.incontriDelTurno(9), isEmpty);
      expect(c.incontriDelTurno(0), isEmpty);
    });

    test('un documento monco non si porta via la pagina', () {
      final c = H2HCalendario.fromMap('lega-h2h', const {});
      expect(c.membri, isEmpty);
      expect(c.turni, isEmpty);
      expect(c.turniPerCiclo, 0);
    });
  });

  group('giornata', () {
    test('legge il documento reale, punteggi e 3/1/0 compresi', () {
      final g = H2HGiornata.fromMap('g07', kGiornataRegistrata);

      expect(g.giornataId, 'g07');
      expect(g.numero, 7);
      // La PRIMA giornata della lega è la settima della stagione: `indice` è
      // la posizione nel calendario della lega, `numero` quella nella stagione.
      expect(g.indice, 1);
      expect(g.ciclo, 1);
      expect(g.turno, 1);
      expect(g.risultati, hasLength(2));

      final primo = g.risultati.first;
      expect(primo.puntiCasa, 84.5);
      expect(primo.puntiTrasferta, 71);
      expect(primo.esito, H2HEsito.casa);
      expect(primo.puntiH2HCasa, 3);
      expect(primo.puntiH2HTrasferta, 0);
    });

    test('l\'esito lo LEGGE dal server, non lo deduce dai punti', () {
      // Un documento in cui `esito` contraddice i punti è patologico e non
      // succede: il punto è che se succedesse vincerebbe il server, perché il
      // confronto è suo. Due confronti sono uno di troppo.
      final r = H2HRisultato.fromMap(const {
        'casa': 'u1',
        'trasferta': 'u2',
        'puntiCasa': 10,
        'puntiTrasferta': 90,
        'esito': 'casa',
        'puntiH2HCasa': 3,
        'puntiH2HTrasferta': 0,
      });
      expect(r.esitoDi('u1'), H2HEsitoUtente.vittoria);
      expect(r.esitoDi('u2'), H2HEsitoUtente.sconfitta);
    });

    test('vittoria, pareggio e sconfitta letti dal lato giusto', () {
      final g = H2HGiornata.fromMap('g07', kGiornataRegistrata);

      expect(g.risultatoDi('u1')!.esitoDi('u1'), H2HEsitoUtente.vittoria);
      expect(g.risultatoDi('u4')!.esitoDi('u4'), H2HEsitoUtente.sconfitta);
      expect(g.risultatoDi('u2')!.esitoDi('u2'), H2HEsitoUtente.pareggio);
      expect(g.risultatoDi('u3')!.esitoDi('u3'), H2HEsitoUtente.pareggio);
    });

    test('3 / 1 / 0 arrivano dal server, non da una moltiplicazione', () {
      final g = H2HGiornata.fromMap('g07', kGiornataRegistrata);

      expect(g.risultatoDi('u1')!.puntiH2HDi('u1'), HeadToHeadPoints.win);
      expect(g.risultatoDi('u4')!.puntiH2HDi('u4'), HeadToHeadPoints.loss);
      expect(g.risultatoDi('u2')!.puntiH2HDi('u2'), HeadToHeadPoints.draw);
      expect(g.risultatoDi('u3')!.puntiH2HDi('u3'), HeadToHeadPoints.draw);
    });

    test('avversario e punteggi si leggono dal lato di chi guarda', () {
      final r = H2HGiornata.fromMap(
        'g07',
        kGiornataRegistrata,
      ).risultatoDi('u4')!;
      expect(r.avversarioDi('u4'), 'u1');
      expect(r.puntiDi('u4'), 71);
      expect(r.puntiAvversarioDi('u4'), 84.5);
      // Chi non partecipa non riceve un finto zero: riceve `null`.
      expect(r.puntiDi('u2'), isNull);
      expect(r.esitoDi('u2'), isNull);
    });

    test('«zero punti» e «nessun punteggio» restano due cose diverse', () {
      // È l'unica informazione con cui si risponde a chi contesta una
      // sconfitta senza aver visto una partita.
      final r = H2HRisultato.fromMap(const {
        'casa': 'u1',
        'trasferta': 'u2',
        'puntiCasa': 40,
        'puntiTrasferta': 0,
        'casaSenzaPunteggio': false,
        'trasfertaSenzaPunteggio': true,
        'esito': 'casa',
        'puntiH2HCasa': 3,
        'puntiH2HTrasferta': 0,
      });
      expect(r.puntiDi('u2'), 0);
      expect(r.senzaPunteggio('u2'), isTrue);
      expect(r.senzaPunteggio('u1'), isFalse);
      expect(r.avversarioSenzaPunteggio('u1'), isTrue);
    });

    test('chi non ha uno scontro in giornata non ne riceve uno finto', () {
      final g = H2HGiornata.fromMap('g07', kGiornataRegistrata);
      expect(g.risultatoDi('u9'), isNull);
      expect(g.risultatoDi(''), isNull);
    });
  });

  group('classifica', () {
    test('legge il documento reale con tutti i campi del contratto', () {
      final c = H2HClassifica.fromMap('lega-h2h', kClassificaRegistrata);

      expect(c.voci, hasLength(4));
      expect(c.giornateCalcolate, 2);
      expect(c.turniPerCiclo, 3);
      expect(c.ultimaGiornataId, 'g08');
      expect(c.ultimoTurno, 2);
      expect(c.ultimoCiclo, 1);

      final prima = c.voci.first;
      expect(prima.rank, 1);
      expect(prima.uid, 'u1');
      expect(prima.punti, 6);
      expect(prima.giocate, 2);
      expect(prima.vittorie, 2);
      expect(prima.pareggi, 0);
      expect(prima.sconfitte, 0);
      expect(prima.fantasyFatti, 168.5);
      expect(prima.fantasySubiti, 130);
    });

    test('il rank è DENSE e a pari punti si condivide la posizione', () {
      final c = H2HClassifica.fromMap('lega-h2h', kClassificaRegistrata);
      final ranks = c.voci.map((v) => v.rank).toList();

      // 1, 2, 2, 3: non 1, 2, 3, 4 e non 1, 2, 2, 4. È il dense ranking di
      // tutte le classifiche di FantaYouPong.
      expect(ranks, [1, 2, 2, 3]);
      expect(c.voceDi('u2')!.punti, c.voceDi('u3')!.punti);
      expect(c.quantiAlRank(2), 2);
      expect(c.quantiAlRank(1), 1);
    });

    test('il client NON riordina la classifica del server', () {
      // L'ordine di stampa è `uid` crescente ed è una chiave tecnica stabile,
      // non una graduatoria: due voci con lo stesso rank sono pari comunque
      // siano stampate. Riordinarle per punti fantasy fatti — la cosa più
      // ovvia da fare — significherebbe inventare un tie-break sportivo che
      // il contratto non ha.
      final c = H2HClassifica.fromMap('lega-h2h', kClassificaRegistrata);
      expect(c.voci.map((v) => v.uid), ['u1', 'u2', 'u3', 'u4']);
      // u2 ha più fantasyFatti di u3 e resta comunque dopo di lui se lo dice
      // il server: qui il server li ha messi in ordine di uid.
      expect(
        c.voceDi('u2')!.fantasyFatti,
        greaterThan(c.voceDi('u3')!.fantasyFatti),
      );
      expect(c.voci[1].uid, 'u2');
      expect(c.voci[2].uid, 'u3');
    });

    test('un uid senza voce non diventa una riga a zero', () {
      final c = H2HClassifica.fromMap('lega-h2h', kClassificaRegistrata);
      expect(c.voceDi('u9'), isNull);
    });
  });

  group('proiezione del prossimo turno', () {
    final calendario = H2HCalendario.fromMap('lega-h2h', kCalendarioRegistrato);

    test('è l\'aritmetica del contratto, e prende gli incontri congelati', () {
      // indice = giornateCalcolate + 1
      // turno  = ((indice - 1) mod turniPerCiclo) + 1
      // ciclo  = ((indice - 1) div turniPerCiclo) + 1
      final p = proiettaProssimoTurno(calendario, 2)!;
      expect(p.indice, 3);
      expect(p.turno, 3);
      expect(p.ciclo, 1);
      // Gli incontri NON nascono qui: sono quelli del turno 3 del calendario.
      expect(p.incontri, calendario.incontriDelTurno(3));
    });

    test('prima giornata: nessuna calcolata, si proietta il turno 1', () {
      final p = proiettaProssimoTurno(calendario, 0)!;
      expect(p.indice, 1);
      expect(p.turno, 1);
      expect(p.ciclo, 1);
      expect(p.incontri.first.casa, 'u1');
      expect(p.incontri.first.trasferta, 'u4');
    });

    test('OLTRE IL CICLO si ricomincia identici, non si inverte', () {
      // Il turno i del secondo giro ha gli stessi accoppiamenti — e gli
      // stessi LATI — del turno i del primo. Non è un girone di ritorno,
      // perché casa e trasferta non significano niente.
      final primoGiro = proiettaProssimoTurno(calendario, 0)!;
      final secondoGiro = proiettaProssimoTurno(calendario, 3)!;

      expect(secondoGiro.indice, 4);
      expect(secondoGiro.turno, 1);
      expect(secondoGiro.ciclo, 2);
      expect(secondoGiro.incontri, primoGiro.incontri);
      // Stessi lati: u1 in casa in entrambi i cicli.
      expect(secondoGiro.incontri.first.casa, 'u1');
      expect(secondoGiro.incontri.first.trasferta, 'u4');
    });

    test('il terzo ciclo continua a contare, senza saltare', () {
      final p = proiettaProssimoTurno(calendario, 6)!;
      expect(p.indice, 7);
      expect(p.turno, 1);
      expect(p.ciclo, 3);

      final ultimo = proiettaProssimoTurno(calendario, 8)!;
      expect(ultimo.indice, 9);
      expect(ultimo.turno, 3);
      expect(ultimo.ciclo, 3);
    });

    test('senza calendario non si proietta niente', () {
      // Una lega che non è ancora partita non ha un prossimo turno, e
      // inventarne uno vorrebbe dire disegnare un tabellone che non esiste.
      expect(proiettaProssimoTurno(null, 0), isNull);
      expect(
        proiettaProssimoTurno(const H2HCalendario(leagueId: 'x'), 0),
        isNull,
      );
    });

    test('il proprio avversario esce dal turno proiettato', () {
      final p = proiettaProssimoTurno(calendario, 1)!;
      expect(p.turno, 2);
      expect(p.incontroDi('u1')!.avversarioDi('u1'), 'u3');
      expect(p.incontroDi('u2')!.avversarioDi('u2'), 'u4');
      // Un uid fuori dal girone congelato non ha un incontro.
      expect(p.incontroDi('u9'), isNull);
    });
  });
}
