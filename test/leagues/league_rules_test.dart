import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/league_model.dart';
import 'package:fyp/core/services/leagues_service.dart';

import 'fake_leagues_service.dart';

void main() {
  group('requisiti degli scontri diretti', () {
    test('servono almeno 4 membri, in numero pari', () {
      expect(LeagueRules.headToHeadAvviabile(0), isFalse);
      expect(LeagueRules.headToHeadAvviabile(2), isFalse);
      expect(LeagueRules.headToHeadAvviabile(3), isFalse);
      expect(LeagueRules.headToHeadAvviabile(4), isTrue);
      // Cinque soddisfa il minimo ma non la parità: senza il numero pari
      // qualcuno resterebbe fuori a ogni turno.
      expect(LeagueRules.headToHeadAvviabile(5), isFalse);
      expect(LeagueRules.headToHeadAvviabile(6), isTrue);
    });

    test('quanti membri mancano al minimo', () {
      expect(legaDiProva(memberCount: 1).membriMancantiPerAvvio, 3);
      expect(legaDiProva(memberCount: 4).membriMancantiPerAvvio, 0);
      // Superato il minimo non "mancano" membri negativi.
      expect(legaDiProva(memberCount: 7).membriMancantiPerAvvio, 0);
    });
  });

  group('limiti della lega', () {
    test('piena a 50 membri, non prima', () {
      expect(legaDiProva(memberCount: 49).piena, isFalse);
      expect(legaDiProva(memberCount: 50).piena, isTrue);
      // Se il server avesse superato il limite, la UI non deve raccontare che
      // c'è ancora posto.
      expect(legaDiProva(memberCount: 51).piena, isTrue);
    });

    test('una lega archiviata non accetta ingressi', () {
      expect(LeagueStatus.active.accettaIngressi, isTrue);
      expect(LeagueStatus.forming.accettaIngressi, isTrue);
      expect(LeagueStatus.archived.accettaIngressi, isFalse);
    });
  });

  group('validazione del nome', () {
    test('rifiuta vuoto, troppo corto e troppo lungo', () {
      expect(validaNomeLega(''), isNotNull);
      expect(validaNomeLega('   '), isNotNull);
      expect(validaNomeLega('ab'), isNotNull);
      // 41 e' il primo rifiuto: il tetto e' 40, ed e' quello del server.
      expect(validaNomeLega('a' * 41), isNotNull);
    });

    test('accetta i casi limite e ignora gli spazi ai bordi', () {
      expect(validaNomeLega('abc'), isNull);
      expect(validaNomeLega('a' * 40), isNull);
      expect(validaNomeLega('  Amici del ping pong  '), isNull);
    });

    test('40 vale, 41 no: il confine e\' quello del server', () {
      // Il valore non e' scelto qui: `NOME_MAX = 40` sta in
      // gestfyp/functions/leagues.js e il contratto client lo dichiara. Un
      // client piu' STRETTO rifiuta nomi che il server accetterebbe, e chi
      // digita non capisce perche'; uno piu' PERMISSIVO fa scoprire il
      // rifiuto dopo aver atteso la callable.
      expect(LeagueRules.nomeMaxCaratteri, 40);
      expect(validaNomeLega('a' * 40), isNull);
      expect(validaNomeLega('a' * 41), isNotNull);
    });

    test('il limite si applica al nome NORMALIZZATO, non al grezzo', () {
      // Il server normalizza prima di misurare: spazi ai bordi tolti, spazi
      // interni collassati. Misurare il grezzo avrebbe rifiutato un nome che
      // il server accetta, per due spazi che il server toglie da se'.
      final conDoppi = '${'a' * 20}  ${'b' * 18}'; // 40 grezzi, 39 normalizzati
      expect(conDoppi.length, 40);
      expect(normalizzaNomeLega(conDoppi).length, 39);
      expect(validaNomeLega(conDoppi), isNull);
      expect(normalizzaNomeLega('  Lega   Rossi  '), 'Lega Rossi');
    });
  });

  group('ruoli', () {
    test('solo fondatore e amministratore vedono i controlli', () {
      expect(LeagueRole.owner.puoAmministrare, isTrue);
      expect(LeagueRole.admin.puoAmministrare, isTrue);
      expect(LeagueRole.member.puoAmministrare, isFalse);
    });

    test('un ruolo sconosciuto dal server degrada a membro', () {
      // Se il backend introduce un ruolo che questa versione non conosce, il
      // client deve concedere MENO, non di più.
      expect(LeagueRole.fromWire('superOwner'), LeagueRole.member);
      expect(LeagueRole.fromWire(null), LeagueRole.member);
    });
  });

  group('classifica a punti', () {
    test('ordina per punteggio decrescente con dense ranking', () {
      final classifica = LeaguesService.classificaDaPunti(
        [membroDiProva('u1'), membroDiProva('u2'), membroDiProva('u3')],
        {'u1': 50, 'u2': 90, 'u3': 70},
      );
      expect(classifica.map((e) => e.uid), ['u2', 'u3', 'u1']);
      expect(classifica.map((e) => e.rank), [1, 2, 3]);
    });

    test('parità: stessa posizione, poi si prosegue senza saltare (1,1,2)', () {
      final classifica = LeaguesService.classificaDaPunti(
        [membroDiProva('u1'), membroDiProva('u2'), membroDiProva('u3')],
        {'u1': 90, 'u2': 90, 'u3': 70},
      );
      expect(classifica.map((e) => e.rank), [1, 1, 2]);
    });

    test('chi non ha punteggio va in fondo con punti nulli, mai zero', () {
      final classifica = LeaguesService.classificaDaPunti(
        [membroDiProva('u1'), membroDiProva('u2')],
        {'u2': 10},
      );
      expect(classifica.first.uid, 'u2');
      expect(classifica.last.uid, 'u1');
      // Nullo e zero sono due cose diverse: zero è un punteggio, nullo è
      // "non c'è ancora".
      expect(classifica.last.punti, isNull);
    });

    test('senza nessun punteggio pubblicato nessuno è primo a pari merito', () {
      final classifica = LeaguesService.classificaDaPunti([
        membroDiProva('u2', username: 'Bea'),
        membroDiProva('u1', username: 'Ada'),
      ], const {});
      // Ordine alfabetico stabile e posizioni distinte: una classifica
      // interamente a pari merito darebbe "1°" a tutti prima ancora che la
      // stagione cominci.
      expect(classifica.map((e) => e.username), ['Ada', 'Bea']);
      expect(classifica.map((e) => e.rank), [1, 2]);
    });

    test('elenco vuoto non produce righe', () {
      expect(LeaguesService.classificaDaPunti(const [], const {}), isEmpty);
    });
  });

  group('identificativi di richiesta', () {
    test('sono opachi e diversi a ogni generazione', () {
      final a = LeaguesService.nuovoClientRequestId();
      final b = LeaguesService.nuovoClientRequestId();
      expect(a, isNot(b));
      expect(a.length, 24);
    });
  });

  group('valori sul filo', () {
    test('modalità e stato tornano dal backend senza sorprese', () {
      expect(LeagueMode.fromWire('headToHead'), LeagueMode.headToHead);
      expect(LeagueMode.fromWire('points'), LeagueMode.points);
      // Valore ignoto ⇒ la modalità di base, non un crash.
      expect(LeagueMode.fromWire('boh'), LeagueMode.points);
      expect(LeagueStatus.fromWire('archived'), LeagueStatus.archived);
      expect(LeagueStatus.fromWire(null), LeagueStatus.forming);
    });

    test('i punti degli scontri diretti sono 3/1/0', () {
      expect(HeadToHeadPoints.win, 3);
      expect(HeadToHeadPoints.draw, 1);
      expect(HeadToHeadPoints.loss, 0);
    });
  });
}
