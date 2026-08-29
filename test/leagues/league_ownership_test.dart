// PROPRIETÀ DELLA LEGA: cessione, scioglimento, successione automatica.
//
// Tre capacità che il contratto ha chiuso insieme, e che insieme risolvono lo
// stesso vuoto: il proprietario non poteva uscire (`OWNER_CANNOT_LEAVE`) e non
// poteva cancellare, quindi una lega che non voleva più restava un posto
// occupato per sempre nel limite delle cinque.
//
// Quello che si prova qui è il comportamento del CLIENT: che i comandi
// compaiano a chi li può usare e a nessun altro, che il secondo tocco non
// parta, che la chiave di idempotenza sia riusata dove deve e rigenerata dove
// deve, e — la parte che vale di più — che il ruolo nuovo arrivi dallo STREAM
// dei membri e non da qualcosa che il client si è scritto in memoria.
//
// La successione automatica NON si prova qui come algoritmo: la decide il
// backend nella transazione che cancella l'account (più anziano per
// `joinedAt`, a parità uid). Il client non la ripete. Si prova che la SUBISCA
// correttamente.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/league_errors.dart';
import 'package:fyp/core/models/league_model.dart';
import 'package:fyp/features/leagues/bloc/league_detail_cubit.dart';

import 'fake_leagues_service.dart';

void main() {
  /// Dettaglio pronto, con chi guarda (`u1`) al ruolo indicato e tre membri.
  Future<(FakeLeaguesService, LeagueDetailCubit)> dettaglio({
    LeagueRole ruolo = LeagueRole.owner,
    LeagueStatus status = LeagueStatus.forming,
    DateTime? dissolvedAt,
    int membri = 3,
  }) async {
    final ioSonoOwner = ruolo == LeagueRole.owner;
    final fake = FakeLeaguesService(
      lega: legaDiProva(
        status: status,
        memberCount: membri,
        ownerUid: ioSonoOwner ? 'u1' : 'u2',
        dissolvedAt: dissolvedAt,
      ),
      membri: [
        membroDiProva(
          'u1',
          role: ioSonoOwner ? LeagueRole.owner : LeagueRole.member,
          username: 'Alice',
        ),
        membroDiProva(
          'u2',
          role: ioSonoOwner ? LeagueRole.member : LeagueRole.owner,
          username: 'Bruno',
        ),
        if (membri > 2) membroDiProva('u3', username: 'Carla'),
      ],
    );
    final cubit = LeagueDetailCubit(
      service: fake,
      leagueId: 'lega-1',
      currentUid: 'u1',
    )..avvia();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    return (fake, cubit);
  }

  group('chi vede i comandi di proprietà', () {
    test('il proprietario li vede entrambi', () async {
      final (fake, cubit) = await dettaglio();
      final s = cubit.state as LeagueDetailReady;

      expect(s.sonoProprietario, isTrue);
      expect(s.puoTrasferire, isTrue);
      expect(s.puoSciogliere, isTrue);

      await cubit.close();
      fake.dispose();
    });

    test('un membro semplice non ne vede nessuno', () async {
      final (fake, cubit) = await dettaglio(ruolo: LeagueRole.member);
      final s = cubit.state as LeagueDetailReady;

      expect(s.sonoProprietario, isFalse);
      expect(s.puoTrasferire, isFalse);
      expect(s.puoSciogliere, isFalse);
      // E continua a poter uscire: è la sua via, e non cambia.
      expect(s.mioRuolo, LeagueRole.member);

      await cubit.close();
      fake.dispose();
    });

    test(
      'non basta `possoAmministrare`: cedere e sciogliere sono owner-only',
      () async {
        // `admin` mette owner e admin sullo stesso piano per inviti e rimozioni,
        // ed è giusto lì. Il server rifiuta un admin su queste due callable, e
        // offrirgliele qui vorrebbe dire proporre due gesti che possono solo
        // fallire. (`admin` non viene assegnato da nessuna operazione in V1: si
        // costruisce a mano per provare proprio questo confine.)
        final fake = FakeLeaguesService(
          lega: legaDiProva(ownerUid: 'u2'),
          membri: [
            membroDiProva('u1', role: LeagueRole.admin),
            membroDiProva('u2', role: LeagueRole.owner),
          ],
        );
        final cubit = LeagueDetailCubit(
          service: fake,
          leagueId: 'lega-1',
          currentUid: 'u1',
        )..avvia();
        await Future<void>.delayed(Duration.zero);
        final s = cubit.state as LeagueDetailReady;

        expect(s.possoAmministrare, isTrue);
        expect(s.sonoProprietario, isFalse);
        expect(s.puoTrasferire, isFalse);
        expect(s.puoSciogliere, isFalse);

        await cubit.close();
        fake.dispose();
      },
    );

    test('senza nessun altro membro non c\'è a chi cedere', () async {
      final (fake, cubit) = await dettaglio(membri: 2);
      fake.emettiMembri([
        membroDiProva('u1', role: LeagueRole.owner, username: 'Alice'),
      ]);
      await Future<void>.delayed(Duration.zero);
      final s = cubit.state as LeagueDetailReady;

      expect(s.candidatiTrasferimento, isEmpty);
      // Un comando che apre un elenco vuoto è peggio della sua assenza.
      expect(s.puoTrasferire, isFalse);
      // Sciogliere invece si può, ed è esattamente il caso che serve.
      expect(s.puoSciogliere, isTrue);

      await cubit.close();
      fake.dispose();
    });

    test('i candidati escludono me e il proprietario', () async {
      final (fake, cubit) = await dettaglio();
      final s = cubit.state as LeagueDetailReady;

      expect(s.candidatiTrasferimento.map((m) => m.uid), ['u2', 'u3']);

      await cubit.close();
      fake.dispose();
    });

    test('lega archiviata dalla console: si può ancora cedere? No', () async {
      // `LEAGUE_UNAVAILABLE`, come per la rinomina. E non si può nemmeno
      // sciogliere: l'archiviazione amministrativa è una sospensione
      // dichiarata REVERSIBILE, e scioglierla renderebbe definitivo ciò che
      // un moderatore aveva scelto di poter disfare.
      final (fake, cubit) = await dettaglio(status: LeagueStatus.archived);
      final s = cubit.state as LeagueDetailReady;

      expect(s.league.archiviataDallaConsole, isTrue);
      expect(s.league.sciolta, isFalse);
      expect(s.puoTrasferire, isFalse);
      expect(s.puoSciogliere, isFalse);

      await cubit.close();
      fake.dispose();
    });

    test(
      'archiviata dalla console e SCIOLTA si distinguono da dissolvedAt',
      () async {
        final (fake, cubit) = await dettaglio(
          status: LeagueStatus.archived,
          dissolvedAt: DateTime(2026, 8, 20),
        );
        final s = cubit.state as LeagueDetailReady;

        // Stesso `status`: senza `dissolvedAt` non sarebbero distinguibili, ed è
        // per questo che il campo esiste.
        expect(s.league.status, LeagueStatus.archived);
        expect(s.league.sciolta, isTrue);
        expect(s.league.archiviataDallaConsole, isFalse);

        await cubit.close();
        fake.dispose();
      },
    );
  });

  group('trasferimento della proprietà', () {
    test('manda l\'uid scelto e una chiave di idempotenza valida', () async {
      final (fake, cubit) = await dettaglio();

      expect(await cubit.trasferisciProprieta('u2'), isTrue);
      expect(fake.trasferimenti, hasLength(1));
      expect(fake.trasferimenti.single.uid, 'u2');
      // 8–64 caratteri, `[A-Za-z0-9_-]`: è il formato che il server verifica,
      // e un identificativo malformato vale `REQUEST_ID_INVALID`.
      expect(
        fake.trasferimenti.single.requestId,
        matches(RegExp(r'^[A-Za-z0-9_-]{8,64}$')),
      );

      await cubit.close();
      fake.dispose();
    });

    test('il secondo tocco non parte mentre il primo è in volo', () async {
      final (fake, cubit) = await dettaglio();
      fake.cancelloTrasferimento = Completer<void>();

      final primo = cubit.trasferisciProprieta('u2');
      await Future<void>.delayed(Duration.zero);
      expect((cubit.state as LeagueDetailReady).trasferimentoInCorso, isTrue);

      // Due dialoghi che partono insieme manderebbero due DESTINATARI
      // diversi, e l'idempotenza lato server non li distingue: sono due
      // operazioni, non due tentativi della stessa.
      expect(await cubit.trasferisciProprieta('u3'), isFalse);
      expect(fake.trasferimenti, hasLength(1));

      fake.cancelloTrasferimento!.complete();
      expect(await primo, isTrue);
      expect((cubit.state as LeagueDetailReady).trasferimentoInCorso, isFalse);

      await cubit.close();
      fake.dispose();
    });

    test('cedere a se stessi non parte nemmeno', () async {
      // `TRANSFER_TO_SELF` esiste lato server ed è l'autorità; qui si evita il
      // viaggio di rete per una risposta già certa.
      final (fake, cubit) = await dettaglio();

      expect(await cubit.trasferisciProprieta('u1'), isFalse);
      expect(await cubit.trasferisciProprieta(''), isFalse);
      expect(fake.trasferimenti, isEmpty);

      await cubit.close();
      fake.dispose();
    });

    test(
      'un guasto di rete RIUSA la stessa chiave al tentativo dopo',
      () async {
        // È il punto dell'idempotenza: senza registro, il ritentativo di un
        // trasferimento riuscito arriverebbe quando chi chiama non è più
        // proprietario e riceverebbe `NOT_AUTHORIZED` — un errore che descrive
        // esattamente il successo appena ottenuto.
        final (fake, cubit) = await dettaglio();
        fake.erroreTrasferimento = const LeagueException(
          'Server non raggiungibile. Controlla la connessione e riprova.',
        );

        expect(await cubit.trasferisciProprieta('u2'), isFalse);
        fake.erroreTrasferimento = null;
        expect(await cubit.trasferisciProprieta('u2'), isTrue);

        expect(fake.trasferimenti, hasLength(2));
        expect(
          fake.trasferimenti[0].requestId,
          fake.trasferimenti[1].requestId,
        );

        await cubit.close();
        fake.dispose();
      },
    );

    test(
      'un rifiuto di MERITO chiude il tentativo e ne apre un altro',
      () async {
        // Il registro di idempotenza è condiviso da tutte le callable di lega e
        // la chiave non porta l'operazione: riusarla per una seconda operazione
        // vale `REQUEST_ID_INVALID`. Dopo un rifiuto di merito il prossimo invio
        // è un'ALTRA operazione, e vuole un'altra chiave.
        final (fake, cubit) = await dettaglio();
        fake.erroreTrasferimento = const LeagueException(
          'Non fai parte di questa lega.',
          codice: LeagueErrorCodes.notMember,
        );

        expect(await cubit.trasferisciProprieta('u2'), isFalse);
        fake.erroreTrasferimento = null;
        expect(await cubit.trasferisciProprieta('u3'), isTrue);

        expect(
          fake.trasferimenti[0].requestId,
          isNot(fake.trasferimenti[1].requestId),
        );

        await cubit.close();
        fake.dispose();
      },
    );

    test(
      'l\'errore vive nel dialogo, non nella SnackBar della pagina',
      () async {
        final (fake, cubit) = await dettaglio();
        fake.erroreTrasferimento = const LeagueException(
          'Non hai i permessi per questa operazione.',
          codice: LeagueErrorCodes.notAuthorized,
        );

        expect(await cubit.trasferisciProprieta('u2'), isFalse);
        final s = cubit.state as LeagueDetailReady;
        expect(
          s.trasferimentoErrore,
          'Non hai i permessi per questa operazione.',
        );
        // La SnackBar della pagina sotto resta pulita: l'errore sta accanto
        // all'elenco fra cui scegliere, che è dove si rimedia.
        expect(s.errore, isNull);
        expect(s.trasferimentoInCorso, isFalse);

        await cubit.close();
        fake.dispose();
      },
    );

    test(
      'il ruolo nuovo arriva dallo STREAM, non da una scrittura locale',
      () async {
        final (fake, cubit) = await dettaglio();
        expect((cubit.state as LeagueDetailReady).sonoProprietario, isTrue);

        expect(await cubit.trasferisciProprieta('u2'), isTrue);
        // Subito dopo la callable il client NON si è promosso né retrocesso da
        // solo: sta ancora guardando i membri che aveva.
        expect((cubit.state as LeagueDetailReady).sonoProprietario, isTrue);

        // Poi arriva il server, con la verità.
        fake.emettiMembri([
          membroDiProva('u1', role: LeagueRole.member, username: 'Alice'),
          membroDiProva('u2', role: LeagueRole.owner, username: 'Bruno'),
          membroDiProva('u3', username: 'Carla'),
        ]);
        fake.emettiLega(legaDiProva(memberCount: 3, ownerUid: 'u2'));
        await Future<void>.delayed(Duration.zero);

        final s = cubit.state as LeagueDetailReady;
        expect(s.sonoProprietario, isFalse);
        expect(s.mioRuolo, LeagueRole.member);
        expect(s.puoTrasferire, isFalse);
        expect(s.puoSciogliere, isFalse);
        // Il vecchio proprietario RESTA nella lega: cedere non è uscire.
        expect(s.membri.map((m) => m.uid), contains('u1'));

        await cubit.close();
        fake.dispose();
      },
    );
  });

  group('scioglimento della lega', () {
    test('chiama la callable una volta sola e conferma', () async {
      final (fake, cubit) = await dettaglio();

      expect(await cubit.sciogli(), isTrue);
      expect(fake.scioglimenti, 1);

      await cubit.close();
      fake.dispose();
    });

    test('il secondo tocco non parte, nemmeno dopo il successo', () async {
      final (fake, cubit) = await dettaglio();
      fake.cancelloScioglimento = Completer<void>();

      final primo = cubit.sciogli();
      await Future<void>.delayed(Duration.zero);
      expect((cubit.state as LeagueDetailReady).scioglimentoInCorso, isTrue);
      expect(await cubit.sciogli(), isFalse);

      fake.cancelloScioglimento!.complete();
      expect(await primo, isTrue);
      // Sciolta: la porta resta chiusa.
      expect(await cubit.sciogli(), isFalse);
      expect(fake.scioglimenti, 1);

      await cubit.close();
      fake.dispose();
    });

    test('a conferma avvenuta gli stream si chiudono', () async {
      // Lo specchio `users/{uid}/leagues/{leagueId}` viene cancellato nella
      // stessa transazione: lasciare in ascolto una schermata che sta per
      // sparire la fa lampeggiare sotto la navigazione appena avviata.
      final (fake, cubit) = await dettaglio();
      expect(await cubit.sciogli(), isTrue);

      final prima = cubit.state;
      fake.emettiLega(null);
      fake.emettiMembri(const []);
      await Future<void>.delayed(Duration.zero);

      // Nessun `LeagueDetailUnavailable` dopo un'operazione riuscita.
      expect(cubit.state, prima);

      await cubit.close();
      fake.dispose();
    });

    test(
      '«già sciolta» non è un errore: è l\'idempotenza per natura',
      () async {
        final (fake, cubit) = await dettaglio();
        fake.esitoScioglimento = const LeagueDissolveResult(
          leagueId: 'lega-1',
          giaSciolta: true,
          postiLiberati: 0,
        );

        // Per chi ha premuto significa la stessa cosa: la lega è chiusa. Si va
        // via lo stesso, e non si mostra un errore per un secondo decremento
        // che il server ha correttamente evitato.
        expect(await cubit.sciogli(), isTrue);
        expect((cubit.state as LeagueDetailReady).errore, isNull);

        await cubit.close();
        fake.dispose();
      },
    );

    test(
      'scioglimento fallito: si resta, con il motivo, e si può riprovare',
      () async {
        final (fake, cubit) = await dettaglio();
        fake.erroreScioglimento = const LeagueException(
          'Questa lega non è più disponibile.',
          codice: LeagueErrorCodes.leagueUnavailable,
        );

        expect(await cubit.sciogli(), isFalse);
        final s = cubit.state as LeagueDetailReady;
        expect(s.errore, 'Questa lega non è più disponibile.');
        expect(s.scioglimentoInCorso, isFalse);

        // La porta si riapre: un guasto di rete non deve lasciare il
        // proprietario senza più modo di riprovare.
        fake.erroreScioglimento = null;
        expect(await cubit.sciogli(), isTrue);
        expect(fake.scioglimenti, 2);

        await cubit.close();
        fake.dispose();
      },
    );
  });

  group('successione automatica alla cancellazione dell\'account', () {
    test('il client SUBISCE il nuovo proprietario, non lo calcola', () async {
      // Il backend risolve nella stessa transazione che rimuove il vecchio:
      // `joinedAt` crescente, a parità uid crescente. Il client non ripete
      // quella regola — la riceve dallo stream dei membri e basta.
      final (fake, cubit) = await dettaglio(ruolo: LeagueRole.member);
      expect((cubit.state as LeagueDetailReady).sonoProprietario, isFalse);

      // `u2` (proprietario) cancella l'account: resta `u1`, più anziano, che
      // eredita.
      fake.emettiMembri([
        membroDiProva('u1', role: LeagueRole.owner, username: 'Alice'),
        membroDiProva('u3', username: 'Carla'),
      ]);
      fake.emettiLega(legaDiProva(memberCount: 2, ownerUid: 'u1'));
      await Future<void>.delayed(Duration.zero);

      final s = cubit.state as LeagueDetailReady;
      expect(s.sonoProprietario, isTrue);
      // I permessi si aggiornano SENZA riaprire la pagina: derivano dai
      // membri, non da qualcosa deciso una volta all'avvio.
      expect(s.puoTrasferire, isTrue);
      expect(s.puoSciogliere, isTrue);
      expect(s.possoAmministrare, isTrue);

      await cubit.close();
      fake.dispose();
    });

    test('nessuna copia locale del vecchio proprietario sopravvive', () async {
      final (fake, cubit) = await dettaglio();
      expect((cubit.state as LeagueDetailReady).mioRuolo, LeagueRole.owner);

      // Io stesso vengo retrocesso (mi hanno ceduto e ripreso la lega, oppure
      // ho ceduto da un altro dispositivo): il ruolo scende, e nessun flag
      // tenuto in memoria lo riporta su.
      fake.emettiMembri([
        membroDiProva('u1', role: LeagueRole.member, username: 'Alice'),
        membroDiProva('u2', role: LeagueRole.owner, username: 'Bruno'),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect((cubit.state as LeagueDetailReady).mioRuolo, LeagueRole.member);

      // E torna su se il server lo dice, senza nessuna riapertura.
      fake.emettiMembri([
        membroDiProva('u1', role: LeagueRole.owner, username: 'Alice'),
        membroDiProva('u2', username: 'Bruno'),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect((cubit.state as LeagueDetailReady).mioRuolo, LeagueRole.owner);

      await cubit.close();
      fake.dispose();
    });

    test(
      'chi eredita riceve anche l\'elenco degli inviti, senza riaprire',
      () async {
        // Gli inviti si chiedono a chi può vederli, e il ruolo arriva dal
        // secondo stream: chi non poteva vederli all'apertura e lo diventa dopo
        // deve poterli avere comunque, o resterebbe con una sezione vuota
        // finché non riapre la pagina.
        final (fake, cubit) = await dettaglio(ruolo: LeagueRole.member);
        expect(fake.elenchiInvitiChiesti, 0);

        fake.emettiMembri([
          membroDiProva('u1', role: LeagueRole.owner, username: 'Alice'),
          membroDiProva('u3', username: 'Carla'),
        ]);
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        expect(fake.elenchiInvitiChiesti, 1);

        await cubit.close();
        fake.dispose();
      },
    );
  });

  group('ingresso chiuso dopo l\'avvio', () {
    test('lega H2H avviata: niente comando «invita»', () async {
      // `createLeagueInvite` resta consentita lato server — serve a ripulire i
      // link vecchi — ma un invito creato dopo l'avvio è un link che non farà
      // entrare nessuno. Nasconderlo è compito del client, che
      // `competitionStartedAt` ce l'ha.
      final fake = FakeLeaguesService(
        lega: legaH2HAvviata(),
        membri: [
          membroDiProva('u1', role: LeagueRole.owner),
          membroDiProva('u2'),
          membroDiProva('u3'),
          membroDiProva('u4'),
        ],
      );
      final cubit = LeagueDetailCubit(
        service: fake,
        leagueId: 'lega-h2h',
        currentUid: 'u1',
      )..avvia();
      await Future<void>.delayed(Duration.zero);
      final s = cubit.state as LeagueDetailReady;

      expect(s.league.competizioneAvviata, isTrue);
      expect(s.league.accettaIngressi, isFalse);
      expect(s.puoInvitare, isFalse);
      // E i membri non si rimuovono più: `REMOVAL_UNDEFINED_AFTER_START`.
      expect(s.puoRimuovereMembri, isFalse);

      await cubit.close();
      fake.dispose();
    });

    test('una lega POINTS non è toccata: si invita come sempre', () async {
      // Il controllo del server è su `competitionStartedAt`, non sulla
      // modalità, e le leghe a punti non lo valorizzano mai. Applicare il
      // blocco anche a loro sarebbe stato il modo di rompere le leghe che
      // funzionavano.
      final (fake, cubit) = await dettaglio();
      final s = cubit.state as LeagueDetailReady;

      expect(s.league.mode, LeagueMode.points);
      expect(s.league.competizioneAvviata, isFalse);
      expect(s.league.accettaIngressi, isTrue);
      expect(s.puoInvitare, isTrue);
      expect(s.puoRimuovereMembri, isTrue);

      await cubit.close();
      fake.dispose();
    });

    test(
      'lega piena: l\'invito è chiuso per un altro motivo, e resta',
      () async {
        final fake = FakeLeaguesService(
          lega: legaDiProva(memberCount: LeagueRules.maxMembri),
          membri: [membroDiProva('u1', role: LeagueRole.owner)],
        );
        final cubit = LeagueDetailCubit(
          service: fake,
          leagueId: 'lega-1',
          currentUid: 'u1',
        )..avvia();
        await Future<void>.delayed(Duration.zero);
        final s = cubit.state as LeagueDetailReady;

        expect(s.league.piena, isTrue);
        expect(s.puoInvitare, isFalse);
        // Non per l'avvio: quello non c'è stato.
        expect(s.league.accettaIngressi, isTrue);

        await cubit.close();
        fake.dispose();
      },
    );
  });
}
