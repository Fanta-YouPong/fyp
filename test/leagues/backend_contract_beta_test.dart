// CONTRATTO CON IL BACKEND — payload catturati dalla BETA REALE.
//
// Fratello di `backend_contract_test.dart`, con una provenienza diversa e più
// forte: quelli sono catturati sull'emulatore, questi contro
// `fanta-youpong-beta` — cioè contro le function DEPLOYATE — dallo script
// `scripts/e2e-leghe-client-beta.js`, il 2026-08-29, con account sintetici
// `fyp-cli-e2e-*` creati e distrutti dallo script stesso.
//
// PERCHÉ SERVONO. È il difetto più silenzioso di un'integrazione
// client/server: un campo letto con il nome sbagliato non esplode —
// restituisce il valore di default, e la schermata mostra zeri credibili. Un
// test con un fake non lo trova mai, perché il fake è scritto dalla stessa
// mano che ha sbagliato il nome. Qui i valori sono quelli che il server ha
// davvero mandato, e un `0` che compare dove il payload dice `12` è un campo
// letto male.
//
// AGGIORNARLI significa rieseguire lo script, non correggerli a mano perché
// un test è diventato rosso. Lo script rimette la beta come l'ha trovata e
// lo verifica rileggendo dal remoto.
//
// I `Timestamp` NON sono qui. L'admin SDK li serializza come
// `{_seconds, _nanoseconds}`, il client li riceve come `Timestamp`: la forma
// sul filo è diversa e copiarla qui proverebbe la serializzazione di Node,
// non quella di `cloud_firestore`. I campi temporali sono tutti opzionali nei
// modelli, e il loro tipo è già coperto dal test sui documenti Firestore.

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/league_errors.dart';
import 'package:fyp/core/models/league_h2h.dart';
import 'package:fyp/core/models/league_invite.dart';
import 'package:fyp/core/models/league_model.dart';

/// Risposta di `renameLeague` con un nome di ESATTAMENTE 40 caratteri.
///
/// È la prova che il tetto del client non è più più stretto di quello del
/// server: questo nome è stato accettato e salvato dalla beta.
const Map<String, dynamic> kBetaRename40 = {
  'ok': true,
  'name': 'LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL',
};

/// Risposta di `transferLeagueOwnership`.
const Map<String, dynamic> kBetaTrasferimento = {
  'ok': true,
  'leagueId': 'kdLHvmq3ht6MjLiWS1cJ',
  'precedenteProprietario': 'fyp-cli-e2e-p1',
  'nuovoProprietario': 'fyp-cli-e2e-p2',
  'idempotente': false,
};

/// Risposta di `dissolveLeague` su una lega da tre membri con due inviti
/// attivi.
const Map<String, dynamic> kBetaScioglimento = {
  'ok': true,
  'leagueId': 'kdLHvmq3ht6MjLiWS1cJ',
  'status': 'archived',
  'memberCount': 3,
  'postiLiberati': 3,
  'giaSciolta': false,
  'invitiRevocati': 2,
};

/// `leagues/{id}/h2h/calendario`, congelato dalla beta su quattro
/// partecipanti.
///
/// Tre turni, ogni coppia una volta, agganciato alla fantagiornata REALE su
/// cui la competizione è partita — che nella prova aveva numero 9101, fuori
/// scala apposta per non incrociare nessuna giornata vera.
const Map<String, dynamic> kBetaCalendario = {
  'leagueId': '6yQSC70xqfvVVjoU2hxW',
  'seasonId': '2026-27',
  'membri': [
    'fyp-cli-e2e-h1',
    'fyp-cli-e2e-h2',
    'fyp-cli-e2e-h3',
    'fyp-cli-e2e-h4',
  ],
  'turniPerCiclo': 3,
  'turni': [
    {
      'turno': 1,
      'incontri': [
        {'casa': 'fyp-cli-e2e-h1', 'trasferta': 'fyp-cli-e2e-h4'},
        {'casa': 'fyp-cli-e2e-h2', 'trasferta': 'fyp-cli-e2e-h3'},
      ],
    },
    {
      'turno': 2,
      'incontri': [
        {'casa': 'fyp-cli-e2e-h3', 'trasferta': 'fyp-cli-e2e-h1'},
        {'casa': 'fyp-cli-e2e-h2', 'trasferta': 'fyp-cli-e2e-h4'},
      ],
    },
    {
      'turno': 3,
      'incontri': [
        {'casa': 'fyp-cli-e2e-h1', 'trasferta': 'fyp-cli-e2e-h2'},
        {'casa': 'fyp-cli-e2e-h3', 'trasferta': 'fyp-cli-e2e-h4'},
      ],
    },
  ],
  'giornataInizialeId': 'fyp-cli-e2e-g1',
  'numeroIniziale': 9101,
};

/// `leagues/{id}/h2hGiornate/{gid}` della QUARTA giornata: il turno 1 del
/// SECONDO ciclo.
///
/// È la prova che il girone ricomincia identico: gli accoppiamenti — e i lati
/// — sono quelli del turno 1 del calendario qui sopra.
const Map<String, dynamic> kBetaGiornataSecondoCiclo = {
  'leagueId': '6yQSC70xqfvVVjoU2hxW',
  'giornataId': 'fyp-cli-e2e-g4',
  'numero': 9104,
  'indice': 4,
  'ciclo': 2,
  'turno': 1,
  'risultati': [
    {
      'casa': 'fyp-cli-e2e-h1',
      'trasferta': 'fyp-cli-e2e-h4',
      'puntiCasa': 83,
      'puntiTrasferta': 53,
      'casaSenzaPunteggio': false,
      'trasfertaSenzaPunteggio': false,
      'esito': 'casa',
      'puntiH2HCasa': 3,
      'puntiH2HTrasferta': 0,
    },
    {
      'casa': 'fyp-cli-e2e-h2',
      'trasferta': 'fyp-cli-e2e-h3',
      'puntiCasa': 73,
      'puntiTrasferta': 63,
      'casaSenzaPunteggio': false,
      'trasfertaSenzaPunteggio': false,
      'esito': 'casa',
      'puntiH2HCasa': 3,
      'puntiH2HTrasferta': 0,
    },
  ],
};

/// `leagues/{id}/h2h/classifica` dopo quattro giornate.
///
/// L'ordine dei campi è quello del server: `uid` prima di `rank`, che arriva
/// per ultimo. Non è un dettaglio estetico — è la prova che il client legge
/// per NOME e non per posizione.
const Map<String, dynamic> kBetaClassifica = {
  'leagueId': '6yQSC70xqfvVVjoU2hxW',
  'voci': [
    {
      'uid': 'fyp-cli-e2e-h1',
      'punti': 12,
      'giocate': 4,
      'vittorie': 4,
      'pareggi': 0,
      'sconfitte': 0,
      'fantasyFatti': 330.5,
      'fantasySubiti': 257,
      'rank': 1,
    },
    {
      'uid': 'fyp-cli-e2e-h2',
      'punti': 7,
      'giocate': 4,
      'vittorie': 2,
      'pareggi': 1,
      'sconfitte': 1,
      'fantasyFatti': 282,
      'fantasySubiti': 262,
      'rank': 2,
    },
    {
      'uid': 'fyp-cli-e2e-h3',
      'punti': 4,
      'giocate': 4,
      'vittorie': 1,
      'pareggi': 1,
      'sconfitte': 2,
      'fantasyFatti': 252,
      'fantasySubiti': 272,
      'rank': 3,
    },
    {
      'uid': 'fyp-cli-e2e-h4',
      'punti': 0,
      'giocate': 4,
      'vittorie': 0,
      'pareggi': 0,
      'sconfitte': 4,
      'fantasyFatti': 227,
      'fantasySubiti': 300.5,
      'rank': 4,
    },
  ],
  'giornateCalcolate': 4,
  'turniPerCiclo': 3,
  'ultimaGiornataId': 'fyp-cli-e2e-g4',
  'ultimoTurno': 1,
  'ultimoCiclo': 2,
};

/// `resolveLeagueInvite` su una lega la cui competizione è PARTITA.
///
/// Il `viewerState` è `leagueUnavailable` e non un valore nuovo: quel
/// vocabolario è chiuso dal contratto. Si noti `inviteState: "active"` —
/// l'invito è sanissimo, è la lega che non accetta più nessuno.
const Map<String, dynamic> kBetaAnteprimaAvviata = {
  'leagueId': '6yQSC70xqfvVVjoU2hxW',
  'name': 'Sfide client E2E',
  'mode': 'headToHead',
  'status': 'active',
  'logoUrl': null,
  'memberCount': 4,
  'ownerUsername': 'FYP-CLI-E2E-H1',
  'inviterUsername': 'FYP-CLI-E2E-H1',
  'viewerState': 'leagueUnavailable',
  'inviteState': 'active',
};

void main() {
  group('nome della lega: 40 accettati dalla beta', () {
    test('il server ha salvato un nome di 40 caratteri', () {
      final nome = kBetaRename40['name'] as String;
      expect(nome.length, 40);
      // Il client lo avrebbe rifiutato prima di partire, finché il suo tetto
      // era 30. Ora i due numeri coincidono, e questa è la misura.
      expect(validaNomeLega(nome), isNull);
      expect(LeagueRules.nomeMaxCaratteri, 40);
    });

    test('41 resta oltre il confine, da entrambe le parti', () {
      // La beta ha risposto `NAME_INVALID` a 41 caratteri (§1 dello script).
      expect(validaNomeLega('L' * 41), isNotNull);
    });
  });

  group('trasferimento della proprietà', () {
    test('la risposta reale si legge senza perdere campi', () {
      final r = LeagueTransferResult.fromCallable(kBetaTrasferimento);

      expect(r.leagueId, 'kdLHvmq3ht6MjLiWS1cJ');
      expect(r.precedenteProprietario, 'fyp-cli-e2e-p1');
      expect(r.nuovoProprietario, 'fyp-cli-e2e-p2');
      expect(r.idempotente, isFalse);
    });

    test('il ritentativo idempotente si distingue dal primo giro', () {
      // Stessa `clientRequestId`, seconda chiamata: la beta ha risposto con
      // `idempotente: true`. Senza quel campo il client non saprebbe che il
      // trasferimento c'era già, e mostrerebbe due conferme per un'operazione.
      final r = LeagueTransferResult.fromCallable({
        ...kBetaTrasferimento,
        'idempotente': true,
      });
      expect(r.idempotente, isTrue);
      expect(r.nuovoProprietario, 'fyp-cli-e2e-p2');
    });
  });

  group('scioglimento', () {
    test('la risposta reale si legge senza perdere campi', () {
      final r = LeagueDissolveResult.fromCallable(kBetaScioglimento);

      expect(r.leagueId, 'kdLHvmq3ht6MjLiWS1cJ');
      expect(r.status, 'archived');
      expect(r.memberCount, 3);
      // Tre membri, tre posti liberati: il limite di cinque si riapre subito
      // per TUTTI, non solo per chi ha sciolto.
      expect(r.postiLiberati, 3);
      expect(r.giaSciolta, isFalse);
      expect(r.invitiRevocati, 2);
    });

    test('il secondo scioglimento non decrementa una seconda volta', () {
      final r = LeagueDissolveResult.fromCallable({
        ...kBetaScioglimento,
        'giaSciolta': true,
        'postiLiberati': 0,
      });
      expect(r.giaSciolta, isTrue);
      expect(r.postiLiberati, 0);
    });
  });

  group('calendario head-to-head della beta', () {
    final calendario = H2HCalendario.fromMap('x', kBetaCalendario);

    test('si legge per intero, con i quattro partecipanti congelati', () {
      expect(calendario.leagueId, '6yQSC70xqfvVVjoU2hxW');
      expect(calendario.seasonId, '2026-27');
      expect(calendario.membri, hasLength(4));
      expect(calendario.turniPerCiclo, 3);
      expect(calendario.turni, hasLength(3));
      // La fantagiornata è quella REALE su cui la lega è partita.
      expect(calendario.giornataInizialeId, 'fyp-cli-e2e-g1');
      expect(calendario.numeroIniziale, 9101);
    });

    test('nessun turno ha lo stesso partecipante due volte', () {
      for (final t in calendario.turni) {
        final visti = <String>{};
        for (final i in t.incontri) {
          expect(visti.add(i.casa), isTrue, reason: 'turno ${t.turno}');
          expect(visti.add(i.trasferta), isTrue, reason: 'turno ${t.turno}');
        }
        expect(visti, hasLength(4));
      }
    });

    test('ogni coppia si incontra ESATTAMENTE una volta nel ciclo', () {
      final coppie = <String>[];
      for (final t in calendario.turni) {
        for (final i in t.incontri) {
          final c = [i.casa, i.trasferta]..sort();
          coppie.add(c.join('|'));
        }
      }
      // Con quattro partecipanti le coppie possibili sono sei, e sono tutte.
      expect(coppie.toSet(), hasLength(6));
      expect(coppie, hasLength(6));
    });
  });

  group('giornata e classifica della beta', () {
    test('la quarta giornata è il turno 1 del secondo ciclo', () {
      final g = H2HGiornata.fromMap(
        'fyp-cli-e2e-g4',
        kBetaGiornataSecondoCiclo,
      );
      expect(g.indice, 4);
      expect(g.ciclo, 2);
      expect(g.turno, 1);
      // `numero` è quello della stagione, `indice` quello della lega: la
      // giornata 9104 è la quarta della lega.
      expect(g.numero, 9104);
    });

    test('il secondo ciclo rigioca il turno 1, stessi lati', () {
      final calendario = H2HCalendario.fromMap('x', kBetaCalendario);
      final g = H2HGiornata.fromMap(
        'fyp-cli-e2e-g4',
        kBetaGiornataSecondoCiclo,
      );

      final dalCalendario = calendario
          .incontriDelTurno(1)
          .map((i) => '${i.casa}|${i.trasferta}')
          .toList();
      final giocati = g.risultati
          .map((r) => '${r.casa}|${r.trasferta}')
          .toList();
      // NON è un girone di ritorno: casa e trasferta non si invertono, perché
      // non significano niente.
      expect(giocati, dalCalendario);
    });

    test('i punti H2H arrivano dal server, non da una moltiplicazione', () {
      final g = H2HGiornata.fromMap(
        'fyp-cli-e2e-g4',
        kBetaGiornataSecondoCiclo,
      );
      final mio = g.risultatoDi('fyp-cli-e2e-h4')!;

      expect(mio.esitoDi('fyp-cli-e2e-h4'), H2HEsitoUtente.sconfitta);
      expect(mio.puntiH2HDi('fyp-cli-e2e-h4'), 0);
      expect(mio.puntiDi('fyp-cli-e2e-h4'), 53);
      expect(mio.puntiAvversarioDi('fyp-cli-e2e-h4'), 83);
      expect(mio.avversarioDi('fyp-cli-e2e-h4'), 'fyp-cli-e2e-h1');
    });

    test('la classifica si legge per NOME dei campi, non per posizione', () {
      // Nel payload reale `uid` viene prima e `rank` per ultimo: un modello
      // che leggesse per posizione qui prenderebbe l'uid come rank.
      final c = H2HClassifica.fromMap('x', kBetaClassifica);
      final primo = c.voci.first;

      expect(primo.uid, 'fyp-cli-e2e-h1');
      expect(primo.rank, 1);
      expect(primo.punti, 12);
      expect(primo.giocate, 4);
      expect(primo.vittorie, 4);
      expect(primo.pareggi, 0);
      expect(primo.sconfitte, 0);
      expect(primo.fantasyFatti, 330.5);
      expect(primo.fantasySubiti, 257);

      expect(c.giornateCalcolate, 4);
      expect(c.turniPerCiclo, 3);
      expect(c.ultimaGiornataId, 'fyp-cli-e2e-g4');
      expect(c.ultimoTurno, 1);
      expect(c.ultimoCiclo, 2);
    });

    test('4 vittorie fanno 12 punti, e li ha contati il server', () {
      final c = H2HClassifica.fromMap('x', kBetaClassifica);
      // Il client NON moltiplica: se lo facesse, questo test passerebbe
      // comunque. Vale come registrazione del fatto che i due numeri
      // combaciano — e come sveglia se un giorno non combaciassero più.
      expect(c.voceDi('fyp-cli-e2e-h1')!.punti, 12);
      expect(
        c.voceDi('fyp-cli-e2e-h2')!.punti,
        2 * HeadToHeadPoints.win + HeadToHeadPoints.draw,
      );
      expect(c.voceDi('fyp-cli-e2e-h4')!.punti, 0);
    });

    test('la proiezione del client combacia con il calendario della beta', () {
      final calendario = H2HCalendario.fromMap('x', kBetaCalendario);
      final classifica = H2HClassifica.fromMap('x', kBetaClassifica);

      final p = proiettaProssimoTurno(
        calendario,
        classifica.giornateCalcolate,
      )!;
      // Quattro giornate calcolate ⇒ indice 5 ⇒ turno 2 del ciclo 2. È lo
      // stesso numero che lo script ha ricalcolato contro i dati veri.
      expect(p.indice, 5);
      expect(p.turno, 2);
      expect(p.ciclo, 2);
      expect(p.incontri, calendario.incontriDelTurno(2));
      expect(
        p.incontroDi('fyp-cli-e2e-h1')!.avversarioDi('fyp-cli-e2e-h1'),
        'fyp-cli-e2e-h3',
      );
    });
  });

  group('anteprima di una lega avviata', () {
    test('viewerState resta leagueUnavailable, e l\'invito è sano', () {
      final p = LeagueInvitePreview.fromCallable(kBetaAnteprimaAvviata);

      expect(p.viewerState, InviteViewerState.leagueUnavailable);
      expect(p.mode, LeagueMode.headToHead);
      expect(p.status, LeagueStatus.active);
      expect(p.memberCount, 4);
      // `inviteState: "active"` è nel payload e il client non lo legge: è
      // l'invito a essere valido, ed è la LEGA a non accettare più nessuno.
      // Il motivo esatto arriva dal rifiuto di `joinLeague`.
      expect(kBetaAnteprimaAvviata['inviteState'], 'active');
    });

    test(
      'il rifiuto di joinLeague porta il codice, e il client lo traduce',
      () {
        // La beta ha risposto `FAILED_PRECONDITION` con
        // `details.reason == JOIN_CLOSED_AFTER_START`.
        final messaggio = leagueErrorMessage('failed-precondition', null, {
          'reason': LeagueErrorCodes.joinClosedAfterStart,
        });
        expect(messaggio, contains('competizione'));
        expect(messaggio, isNot('Operazione non riuscita. Riprova.'));
      },
    );
  });
}
