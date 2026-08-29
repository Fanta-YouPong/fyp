// GESTIONE degli inviti attivi e RINOMINA, al livello del cubit.
//
// Le due capacità arrivano insieme perché sono la stessa storia: `revokeInvite`
// esisteva già ed era completa, ma poteva revocare soltanto un token che il
// client aveva ancora in memoria — cioè uno generato in QUESTA sessione, su
// QUESTO dispositivo. Chiuso il telefono, un codice condiviso per sbaglio
// restava valido e nessuna schermata poteva nemmeno dire che esistesse.
// `listLeagueInvites` non aggiunge una mutazione: aggiunge il modo di NOMINARE
// ciò che si vuole revocare.
//
// Quello che qui si prova non è che le callable funzionino — le prova gestfyp
// — ma che il client non si spari nei piedi da solo: che non chieda l'elenco a
// chi non può vederlo, che non lo richieda a ogni evento degli stream, che il
// secondo tocco non parta dove il server non ha una chiave di idempotenza, e
// che un'emissione degli stream non calpesti un'operazione in volo.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/league_errors.dart';
import 'package:fyp/core/models/league_invite.dart';
import 'package:fyp/core/models/league_model.dart';
import 'package:fyp/features/leagues/bloc/league_detail_cubit.dart';

import 'fake_leagues_service.dart';

void main() {
  /// Dettaglio già pronto, con chi guarda al ruolo indicato.
  Future<(FakeLeaguesService, LeagueDetailCubit)> dettaglio({
    LeagueRole ruolo = LeagueRole.owner,
    LeagueStatus status = LeagueStatus.forming,
    LeagueInviteList elenco = const LeagueInviteList(),
  }) async {
    final fake = FakeLeaguesService(
      lega: legaDiProva(status: status, memberCount: 2),
      membri: [
        membroDiProva(
          'u1',
          role: ruolo == LeagueRole.owner
              ? LeagueRole.owner
              : LeagueRole.member,
        ),
        membroDiProva(
          'u2',
          role: ruolo == LeagueRole.owner
              ? LeagueRole.member
              : LeagueRole.owner,
        ),
      ],
    )..elencoInviti = elenco;
    final cubit = LeagueDetailCubit(
      service: fake,
      leagueId: 'lega-1',
      currentUid: 'u1',
    )..avvia();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    return (fake, cubit);
  }

  group('elenco degli inviti attivi', () {
    test('un amministratore lo riceve appena la pagina è pronta', () async {
      final (fake, cubit) = await dettaglio(
        elenco: LeagueInviteList(
          invites: [
            invitoAttivoDiProva('inv-vecchio', useCount: 2),
            invitoAttivoDiProva('inv-recente'),
          ],
        ),
      );

      final s = cubit.state as LeagueDetailReady;
      expect(fake.elenchiInvitiChiesti, 1);
      expect(s.inviti.map((i) => i.inviteId), ['inv-vecchio', 'inv-recente']);
      // È il punto dell'intera capacità: inviti che questa sessione non ha
      // generato, e che prima erano invisibili e non revocabili.
      expect(s.invitiVisibili, hasLength(2));
      expect(s.invitiInCorso, isFalse);
      expect(s.invitiErrore, isNull);

      await cubit.close();
      fake.dispose();
    });

    test('un membro semplice non lo chiede nemmeno', () async {
      // Il server risponderebbe NOT_AUTHORIZED: la callable non si spende per
      // farsi dire di no. Il permesso però lo decide comunque il server —
      // qui si evita solo il viaggio.
      final (fake, cubit) = await dettaglio(ruolo: LeagueRole.member);

      expect(fake.elenchiInvitiChiesti, 0);
      expect((cubit.state as LeagueDetailReady).possoAmministrare, isFalse);

      await cubit.close();
      fake.dispose();
    });

    test('gli stream si muovono, l\'elenco si chiede una volta sola', () async {
      final (fake, cubit) = await dettaglio(
        elenco: LeagueInviteList(invites: [invitoAttivoDiProva('inv-1')]),
      );
      expect(fake.elenchiInvitiChiesti, 1);

      // Un membro entra, poi la lega cambia nome: due eventi degli stream, che
      // passano entrambi da `_pubblica`. Se l'elenco si rileggesse lì, ogni
      // ingresso in lega costerebbe una callable.
      fake.emettiMembri([
        membroDiProva('u1', role: LeagueRole.owner),
        membroDiProva('u2'),
        membroDiProva('u3'),
      ]);
      await Future<void>.delayed(Duration.zero);
      fake.emettiLega(legaDiProva(name: 'Nome nuovo'));
      await Future<void>.delayed(Duration.zero);

      expect(fake.elenchiInvitiChiesti, 1);
      // E l'elenco è ancora lì: nessuna emissione lo ha azzerato.
      expect((cubit.state as LeagueDetailReady).inviti, hasLength(1));

      await cubit.close();
      fake.dispose();
    });

    test('lettura fallita: cade l\'elenco, non la pagina', () async {
      final fake =
          FakeLeaguesService(
              lega: legaDiProva(),
              membri: [membroDiProva('u1', role: LeagueRole.owner)],
            )
            ..erroreElencoInviti = const LeagueException(
              'Server non raggiungibile.',
            );
      final cubit = LeagueDetailCubit(
        service: fake,
        leagueId: 'lega-1',
        currentUid: 'u1',
      )..avvia();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      var s = cubit.state as LeagueDetailReady;
      expect(s.invitiErrore, 'Server non raggiungibile.');
      expect(s.invitiInCorso, isFalse);
      // La lega resta leggibile e il resto dei comandi funziona.
      expect(s.league.name, isNotEmpty);
      expect(s.errore, isNull, reason: 'non è un errore di pagina');

      // «Riprova» rilegge davvero, e stavolta riesce.
      fake.erroreElencoInviti = null;
      fake.elencoInviti = LeagueInviteList(
        invites: [invitoAttivoDiProva('inv-1')],
      );
      await cubit.ricaricaInviti();
      s = cubit.state as LeagueDetailReady;
      expect(fake.elenchiInvitiChiesti, 2);
      expect(s.invitiErrore, isNull);
      expect(s.inviti, hasLength(1));

      await cubit.close();
      fake.dispose();
    });

    test(
      'l\'errore di una rilettura non porta via l\'elenco che c\'è',
      () async {
        final (fake, cubit) = await dettaglio(
          elenco: LeagueInviteList(invites: [invitoAttivoDiProva('inv-1')]),
        );

        fake.erroreElencoInviti = const LeagueException('Rete assente.');
        await cubit.ricaricaInviti();

        final s = cubit.state as LeagueDetailReady;
        // Gli inviti già noti restano visibili E revocabili: è la cosa che
        // serve, e sostituirli con un vuoto per un guasto di rete toglierebbe
        // proprio il comando che si stava cercando.
        expect(s.inviti, hasLength(1));
        expect(s.invitiErrore, 'Rete assente.');

        await cubit.close();
        fake.dispose();
      },
    );

    test('la finestra piena del server viene dichiarata', () async {
      final (fake, cubit) = await dettaglio(
        elenco: LeagueInviteList(
          invites: [invitoAttivoDiProva('inv-1')],
          troncato: true,
        ),
      );

      // Tacerlo farebbe leggere un elenco parziale come completo, che è il
      // modo esatto in cui un invito dimenticato resta aperto.
      expect((cubit.state as LeagueDetailReady).invitiTroncati, isTrue);

      await cubit.close();
      fake.dispose();
    });
  });

  group('generazione dentro un elenco', () {
    test(
      'il codice appena generato è visibile PRIMA della rilettura',
      () async {
        final (fake, cubit) = await dettaglio();
        // La rilettura resta in volo: è la finestra in cui, senza la fusione,
        // chi ha appena premuto «Genera» non vedrebbe il proprio codice da
        // nessuna parte — e lo premerebbe di nuovo.
        fake.cancelloElencoInviti = Completer<void>();

        await cubit.generaInvito();
        final s = cubit.state as LeagueDetailReady;
        expect(s.inviti, isEmpty, reason: 'il server non ha ancora risposto');
        expect(s.invitiVisibili.map((i) => i.inviteId), [
          fake.invitoDaGenerare.inviteId,
        ]);
        expect(s.invitoAppenaGenerato, fake.invitoDaGenerare.inviteId);

        fake.cancelloElencoInviti!.complete();
        await Future<void>.delayed(Duration.zero);
        await cubit.close();
        fake.dispose();
      },
    );

    test('quando la rilettura arriva, il duplicato sparisce', () async {
      final (fake, cubit) = await dettaglio();
      fake.elencoInviti = LeagueInviteList(
        invites: [
          invitoAttivoDiProva(
            fake.invitoDaGenerare.inviteId,
            createdAt: DateTime(2026, 8, 25, 10),
            useCount: 1,
          ),
        ],
      );

      await cubit.generaInvito();
      await Future<void>.delayed(Duration.zero);

      final s = cubit.state as LeagueDetailReady;
      // Una riga sola, e vince quella del SERVER: porta la data e il contatore
      // che la risposta della creazione non ha.
      expect(s.invitiVisibili, hasLength(1));
      expect(s.invitiVisibili.single.useCount, 1);
      expect(s.invitiVisibili.single.createdAt, isNotNull);

      await cubit.close();
      fake.dispose();
    });

    test('una generazione fallita non tocca l\'elenco', () async {
      final (fake, cubit) = await dettaglio(
        elenco: LeagueInviteList(invites: [invitoAttivoDiProva('inv-1')]),
      );
      fake.erroreInvite = const LeagueException(
        'Non hai i permessi per questa operazione.',
        codice: LeagueErrorCodes.notAuthorized,
      );

      await cubit.generaInvito();
      final s = cubit.state as LeagueDetailReady;
      expect(s.errore, 'Non hai i permessi per questa operazione.');
      expect(s.inviti, hasLength(1));
      expect(s.invitiVisibili, hasLength(1));

      await cubit.close();
      fake.dispose();
    });
  });

  group('revoca di un invito PRECEDENTE', () {
    test('sparisce dall\'elenco, gli altri restano', () async {
      final (fake, cubit) = await dettaglio(
        elenco: LeagueInviteList(
          invites: [invitoAttivoDiProva('inv-1'), invitoAttivoDiProva('inv-2')],
        ),
      );

      // È esattamente ciò che prima non si poteva fare: revocare un token che
      // questa sessione non ha generato.
      await cubit.revocaInvito('inv-1');

      final s = cubit.state as LeagueDetailReady;
      expect(fake.revocati, ['inv-1']);
      expect(s.inviti.map((i) => i.inviteId), ['inv-2']);
      expect(s.revocheInCorso, isEmpty);

      await cubit.close();
      fake.dispose();
    });

    test('l\'attesa è PER RIGA, non per pagina', () async {
      final (fake, cubit) = await dettaglio(
        elenco: LeagueInviteList(
          invites: [invitoAttivoDiProva('inv-1'), invitoAttivoDiProva('inv-2')],
        ),
      );
      fake.cancelloRevoca = Completer<void>();

      final revoca = cubit.revocaInvito('inv-1');
      await Future<void>.delayed(Duration.zero);

      final s = cubit.state as LeagueDetailReady;
      // Con una sola bandiera, revocare `inv-1` avrebbe spento anche il
      // comando di `inv-2` — e non avrebbe saputo dire quale riga lavorava.
      expect(s.revocheInCorso, {'inv-1'});
      expect(s.revocheInCorso.contains('inv-2'), isFalse);

      fake.cancelloRevoca!.complete();
      await revoca;
      expect((cubit.state as LeagueDetailReady).revocheInCorso, isEmpty);

      await cubit.close();
      fake.dispose();
    });

    test('doppio tocco: si revoca una volta sola', () async {
      final (fake, cubit) = await dettaglio(
        elenco: LeagueInviteList(invites: [invitoAttivoDiProva('inv-1')]),
      );
      fake.cancelloRevoca = Completer<void>();

      // `revokeLeagueInvite` non porta `clientRequestId`: il server non ha
      // nessuna chiave da cui riconoscere il duplicato, quindi la porta la
      // deve chiudere il client.
      final primo = cubit.revocaInvito('inv-1');
      await Future<void>.delayed(Duration.zero);
      final secondo = cubit.revocaInvito('inv-1');
      fake.cancelloRevoca!.complete();
      await Future.wait([primo, secondo]);

      expect(fake.revocati, ['inv-1']);

      await cubit.close();
      fake.dispose();
    });

    test('revoca fallita: la riga resta, e si dice perché', () async {
      final (fake, cubit) = await dettaglio(
        elenco: LeagueInviteList(invites: [invitoAttivoDiProva('inv-1')]),
      );
      fake.erroreRevoca = const LeagueException(
        'Non hai i permessi per questa operazione.',
        codice: LeagueErrorCodes.notAuthorized,
      );

      await cubit.revocaInvito('inv-1');
      final s = cubit.state as LeagueDetailReady;
      // Il codice funziona ancora: toglierlo dall'elenco direbbe una bugia.
      expect(s.inviti, hasLength(1));
      expect(s.revocheInCorso, isEmpty, reason: 'si può riprovare');
      expect(s.errore, 'Non hai i permessi per questa operazione.');

      await cubit.close();
      fake.dispose();
    });

    test('lo stream non azzera una revoca in volo', () async {
      final (fake, cubit) = await dettaglio(
        elenco: LeagueInviteList(invites: [invitoAttivoDiProva('inv-1')]),
      );
      fake.cancelloRevoca = Completer<void>();

      final revoca = cubit.revocaInvito('inv-1');
      await Future<void>.delayed(Duration.zero);

      // Un membro entra mentre la revoca è in volo: è la finestra in cui,
      // ricostruendo lo stato da zero, il comando tornava attivo e il secondo
      // tocco partiva davvero.
      fake.emettiMembri([
        membroDiProva('u1', role: LeagueRole.owner),
        membroDiProva('u2'),
        membroDiProva('u3'),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect((cubit.state as LeagueDetailReady).revocheInCorso, {'inv-1'});

      fake.cancelloRevoca!.complete();
      await revoca;
      expect((cubit.state as LeagueDetailReady).inviti, isEmpty);

      await cubit.close();
      fake.dispose();
    });
  });

  group('rinomina della lega', () {
    test(
      'riuscita: il nome nuovo arriva dallo STREAM, non dal cubit',
      () async {
        final (fake, cubit) = await dettaglio();

        final esito = await cubit.rinomina('  Amici   del  ping pong  ');
        expect(fake.rinominati, ['  Amici   del  ping pong  ']);
        expect(esito, isNotNull);

        var s = cubit.state as LeagueDetailReady;
        expect(s.rinominaInCorso, isFalse);
        expect(s.rinominaErrore, isNull);
        // IL PUNTO: il cubit non ha scritto il nome da nessuna parte. Finché lo
        // stream non parla, la pagina mostra ancora quello vecchio — una sola
        // verità, quella del server.
        expect(s.league.name, 'Amici del ping pong');

        fake.emettiLega(legaDiProva(name: 'Nome nuovo'));
        await Future<void>.delayed(Duration.zero);
        s = cubit.state as LeagueDetailReady;
        expect(s.league.name, 'Nome nuovo');

        await cubit.close();
        fake.dispose();
      },
    );

    test('nome non valido: non si parte nemmeno', () async {
      final (fake, cubit) = await dettaglio();

      final esito = await cubit.rinomina('ab');
      expect(esito, isNull);
      // Nessun viaggio di rete per farsi dire una cosa che si sapeva già.
      expect(fake.rinominati, isEmpty);
      final s = cubit.state as LeagueDetailReady;
      expect(s.rinominaErrore, isNotNull);
      expect(s.rinominaInCorso, isFalse);

      await cubit.close();
      fake.dispose();
    });

    test('quaranta caratteri passano, quarantuno no', () async {
      final (fake, cubit) = await dettaglio();

      // 40 e' `NOME_MAX` del server, e ora anche del client: un nome di 40 non
      // deve piu' fermarsi qui senza nemmeno partire.
      expect(await cubit.rinomina('a' * 41), isNull);
      expect(fake.rinominati, isEmpty);
      expect(await cubit.rinomina('a' * 40), isNotNull);
      expect(fake.rinominati, ['a' * 40]);

      await cubit.close();
      fake.dispose();
    });

    test('permesso negato dal server: si dice, e la lega resta', () async {
      final (fake, cubit) = await dettaglio();
      fake.erroreRinomina = const LeagueException(
        'Non hai i permessi per questa operazione.',
        codice: LeagueErrorCodes.notAuthorized,
      );

      final esito = await cubit.rinomina('Nome nuovo');
      expect(esito, isNull);
      final s = cubit.state as LeagueDetailReady;
      // L'errore vive nella finestra di rinomina, accanto al campo, non nella
      // SnackBar della pagina sotto.
      expect(s.rinominaErrore, 'Non hai i permessi per questa operazione.');
      expect(s.errore, isNull);
      expect(s.rinominaInCorso, isFalse);
      expect(s.league.name, 'Amici del ping pong');

      await cubit.close();
      fake.dispose();
    });

    test(
      'lega archiviata: il server rifiuta e il comando è già nascosto',
      () async {
        final (fake, cubit) = await dettaglio(status: LeagueStatus.archived);

        // Una lega archiviata è sospesa: non accetta inviti e non accetta
        // modifiche. Il comando non si offre — ma non è quella la difesa.
        expect((cubit.state as LeagueDetailReady).puoRinominare, isFalse);

        fake.erroreRinomina = const LeagueException(
          'Questa lega non è più disponibile.',
          codice: LeagueErrorCodes.leagueUnavailable,
        );
        expect(await cubit.rinomina('Nome nuovo'), isNull);
        expect(
          (cubit.state as LeagueDetailReady).rinominaErrore,
          'Questa lega non è più disponibile.',
        );

        await cubit.close();
        fake.dispose();
      },
    );

    test('un membro semplice non vede il comando', () async {
      final (fake, cubit) = await dettaglio(ruolo: LeagueRole.member);
      expect((cubit.state as LeagueDetailReady).puoRinominare, isFalse);
      await cubit.close();
      fake.dispose();
    });

    test('doppio tocco: si rinomina una volta sola', () async {
      final (fake, cubit) = await dettaglio();
      fake.cancelloRinomina = Completer<void>();

      // `renameLeague` non crea niente, quindi non porta `clientRequestId` e
      // il server non può riconoscere il duplicato (V2).
      final primo = cubit.rinomina('Nome nuovo');
      await Future<void>.delayed(Duration.zero);
      expect((cubit.state as LeagueDetailReady).rinominaInCorso, isTrue);
      final secondo = cubit.rinomina('Nome nuovo');

      fake.cancelloRinomina!.complete();
      await Future.wait([primo, secondo]);
      expect(fake.rinominati, ['Nome nuovo']);

      await cubit.close();
      fake.dispose();
    });

    test('lo stream non spegne una rinomina in volo', () async {
      final (fake, cubit) = await dettaglio();
      fake.cancelloRinomina = Completer<void>();

      final rinomina = cubit.rinomina('Nome nuovo');
      await Future<void>.delayed(Duration.zero);

      fake.emettiMembri([
        membroDiProva('u1', role: LeagueRole.owner),
        membroDiProva('u2'),
        membroDiProva('u3'),
      ]);
      await Future<void>.delayed(Duration.zero);
      // Riaccendere il comando qui farebbe partire una seconda rinomina.
      expect((cubit.state as LeagueDetailReady).rinominaInCorso, isTrue);

      fake.cancelloRinomina!.complete();
      await rinomina;
      expect((cubit.state as LeagueDetailReady).rinominaInCorso, isFalse);

      await cubit.close();
      fake.dispose();
    });

    test('una rinomina non fa ricalcolare la classifica', () async {
      final (fake, cubit) = await dettaglio();
      final ascoltiPrima = fake.ascoltiPunti;

      fake.emettiLega(legaDiProva(name: 'Nome nuovo'));
      await Future<void>.delayed(Duration.zero);

      // `_firmaMembri` esiste apposta: la composizione non è cambiata, quindi
      // la query `whereIn` dei punteggi non si riapre.
      expect(fake.ascoltiPunti, ascoltiPrima);

      await cubit.close();
      fake.dispose();
    });
  });

  group('le operazioni non si azzerano a vicenda', () {
    test('generare, elencare, revocare e il logo convivono', () async {
      final (fake, cubit) = await dettaglio(
        elenco: LeagueInviteList(invites: [invitoAttivoDiProva('inv-1')]),
      );
      fake.cancelloLogo = Completer<void>();
      fake.cancelloRevoca = Completer<void>();

      // Logo in caricamento E revoca in volo, insieme.
      final logo = cubit.cambiaLogo(Uint8List.fromList([1, 2, 3]));
      await Future<void>.delayed(Duration.zero);
      final revoca = cubit.revocaInvito('inv-1');
      await Future<void>.delayed(Duration.zero);

      var s = cubit.state as LeagueDetailReady;
      expect(s.logoInCorso, isTrue);
      expect(s.revocheInCorso, {'inv-1'});

      // E in mezzo lo stream si muove, come fa sempre.
      fake.emettiLega(legaDiProva(name: 'Nome nuovo', memberCount: 3));
      await Future<void>.delayed(Duration.zero);
      s = cubit.state as LeagueDetailReady;
      expect(s.logoInCorso, isTrue, reason: 'il logo sta ancora salendo');
      expect(s.revocheInCorso, {'inv-1'}, reason: 'la revoca è ancora in volo');

      fake.cancelloRevoca!.complete();
      await revoca;
      s = cubit.state as LeagueDetailReady;
      // La revoca finisce e NON spegne il logo: era l'ultimo posto del cubit
      // che ricostruiva lo stato da zero.
      expect(s.logoInCorso, isTrue);
      expect(s.inviti, isEmpty);

      fake.cancelloLogo!.complete();
      await logo;
      expect((cubit.state as LeagueDetailReady).logoInCorso, isFalse);

      await cubit.close();
      fake.dispose();
    });
  });
}
