import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/league_errors.dart';
import 'package:fyp/core/models/league_invite.dart';
import 'package:fyp/core/models/league_model.dart';
import 'package:fyp/core/services/invite_link.dart';
import 'package:fyp/core/services/pending_invite_coordinator.dart';
import 'package:fyp/features/leagues/bloc/create_league_cubit.dart';
import 'package:fyp/features/leagues/bloc/invite_confirmation_cubit.dart';
import 'package:fyp/features/leagues/bloc/league_detail_cubit.dart';
import 'package:fyp/features/leagues/bloc/my_leagues_cubit.dart';

import 'fake_leagues_service.dart';

void main() {
  group('Le mie leghe', () {
    test('elenco vuoto ⇒ stato vuoto con cinque slot liberi', () async {
      final cubit = MyLeaguesCubit(service: FakeLeaguesService(), uid: 'u1')
        ..avvia();
      await Future<void>.delayed(Duration.zero);
      final s = cubit.state as MyLeaguesReady;
      expect(s.vuoto, isTrue);
      expect(s.slotResidui, LeagueRules.maxLeaguePerUtente);
      expect(s.limiteRaggiunto, isFalse);
      await cubit.close();
    });

    test('con leghe: slot residui coerenti', () async {
      final cubit = MyLeaguesCubit(
        service: FakeLeaguesService(
          leghe: [sommarioDiProva('a'), sommarioDiProva('b')],
        ),
        uid: 'u1',
      )..avvia();
      await Future<void>.delayed(Duration.zero);
      final s = cubit.state as MyLeaguesReady;
      expect(s.vuoto, isFalse);
      expect(s.slotResidui, 3);
      await cubit.close();
    });

    test('al quinto la creazione è chiusa', () async {
      final cubit = MyLeaguesCubit(
        service: FakeLeaguesService(
          leghe: List.generate(5, (i) => sommarioDiProva('l$i')),
        ),
        uid: 'u1',
      )..avvia();
      await Future<void>.delayed(Duration.zero);
      final s = cubit.state as MyLeaguesReady;
      expect(s.limiteRaggiunto, isTrue);
      expect(s.slotResidui, 0);
      await cubit.close();
    });
  });

  group('creazione di una lega', () {
    test('il pulsante resta chiuso finché il nome non è plausibile', () {
      final cubit = CreateLeagueCubit(service: FakeLeaguesService());
      expect(cubit.state.puoInviare, isFalse);
      cubit.cambiaNome('ab');
      expect(cubit.state.puoInviare, isFalse);
      cubit.cambiaNome('Amici del ping pong');
      expect(cubit.state.puoInviare, isTrue);
      cubit.close();
    });

    test('successo: espone l\'id per la navigazione', () async {
      final fake = FakeLeaguesService();
      final cubit = CreateLeagueCubit(service: fake);
      cubit.cambiaNome('Amici del ping pong');
      cubit.cambiaModalita(LeagueMode.headToHead);
      await cubit.crea();
      expect(cubit.state.leagueIdCreata, 'lega-nuova');
      expect(cubit.state.inCorso, isFalse);
      expect(fake.createRequestIds, hasLength(1));
      await cubit.close();
    });

    test('guasto di rete: il retry riusa lo STESSO identificativo', () async {
      // È l'invariante che impedisce due leghe da un solo tentativo: se la
      // prima chiamata è arrivata al server ma la risposta si è persa, il
      // secondo invio deve poter essere riconosciuto come lo stesso.
      final fake = FakeLeaguesService()
        ..erroreCreate = const LeagueException('rete');
      final cubit = CreateLeagueCubit(service: fake);
      cubit.cambiaNome('Amici del ping pong');
      await cubit.crea();
      await cubit.crea();
      expect(fake.createRequestIds, hasLength(2));
      expect(fake.createRequestIds[0], fake.createRequestIds[1]);
      await cubit.close();
    });

    test(
      'rifiuto di merito: il tentativo dopo è nuovo, con id nuovo',
      () async {
        // Limite raggiunto è una risposta definitiva: se l'utente esce da una
        // lega e riprova, quello è un tentativo diverso e non deve combaciare
        // con il precedente (verrebbe restituito il vecchio rifiuto).
        // Il messaggio arriva gia' tradotto dal servizio (leagueErrorMessage):
        // il cubit lo trasporta, non lo compone. Il fake riproduce quindi cio'
        // che la produzione consegna davvero.
        final fake = FakeLeaguesService()
          ..erroreCreate = LeagueException(
            leagueErrorMessage('failed-precondition', null, const {
              'codice': LeagueErrorCodes.leagueLimitReached,
            }),
            codice: LeagueErrorCodes.leagueLimitReached,
          );
        final cubit = CreateLeagueCubit(service: fake);
        cubit.cambiaNome('Amici del ping pong');
        await cubit.crea();
        expect(cubit.state.codiceErrore, LeagueErrorCodes.leagueLimitReached);
        expect(cubit.state.errore, 'Non puoi entrare in altre leghe.');
        await cubit.crea();
        expect(fake.createRequestIds[0], isNot(fake.createRequestIds[1]));
        await cubit.close();
      },
    );

    test('abbonamento mancante: nessuna lega creata', () async {
      final fake = FakeLeaguesService()
        ..erroreCreate = const LeagueException(
          'niente abbonamento',
          codice: LeagueErrorCodes.entitlementMissing,
        );
      final cubit = CreateLeagueCubit(service: fake);
      cubit.cambiaNome('Amici del ping pong');
      await cubit.crea();
      expect(cubit.state.leagueIdCreata, isNull);
      expect(cubit.state.codiceErrore, LeagueErrorCodes.entitlementMissing);
      await cubit.close();
    });

    test('scrivere di nuovo cancella l\'errore precedente', () async {
      final fake = FakeLeaguesService()
        ..erroreCreate = const LeagueException('no', codice: 'X');
      final cubit = CreateLeagueCubit(service: fake);
      cubit.cambiaNome('Amici del ping pong');
      await cubit.crea();
      expect(cubit.state.errore, isNotNull);
      cubit.cambiaNome('Amici del ping pong 2');
      expect(cubit.state.errore, isNull);
      await cubit.close();
    });
  });

  group('dettaglio della lega', () {
    test('unisce lega e membri prima di mostrare qualcosa', () async {
      final fake = FakeLeaguesService(
        lega: legaDiProva(memberCount: 2),
        membri: [
          membroDiProva('u1', role: LeagueRole.owner),
          membroDiProva('u2'),
        ],
      );
      final cubit = LeagueDetailCubit(
        service: fake,
        leagueId: 'lega-1',
        currentUid: 'u1',
      )..avvia();
      await Future<void>.delayed(Duration.zero);
      final s = cubit.state as LeagueDetailReady;
      expect(s.membri, hasLength(2));
      expect(s.mioRuolo, LeagueRole.owner);
      expect(s.possoAmministrare, isTrue);
      await cubit.close();
      fake.dispose();
    });

    test(
      'un membro semplice non vede i controlli di amministrazione',
      () async {
        final fake = FakeLeaguesService(
          lega: legaDiProva(),
          membri: [
            membroDiProva('u1', role: LeagueRole.owner),
            membroDiProva('u2'),
          ],
        );
        final cubit = LeagueDetailCubit(
          service: fake,
          leagueId: 'lega-1',
          currentUid: 'u2',
        )..avvia();
        await Future<void>.delayed(Duration.zero);
        final s = cubit.state as LeagueDetailReady;
        expect(s.possoAmministrare, isFalse);
        expect(s.puoRimuovereMembri, isFalse);
        await cubit.close();
        fake.dispose();
      },
    );

    test('lega inesistente o non leggibile ⇒ non disponibile', () async {
      final fake = FakeLeaguesService(lega: null, membri: const []);
      final cubit = LeagueDetailCubit(
        service: fake,
        leagueId: 'lega-1',
        currentUid: 'u1',
      )..avvia();
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state, isA<LeagueDetailUnavailable>());
      await cubit.close();
      fake.dispose();
    });

    test(
      'scontri diretti in formazione: nessuna classifica calcolata',
      () async {
        final fake = FakeLeaguesService(
          lega: legaDiProva(
            mode: LeagueMode.headToHead,
            status: LeagueStatus.forming,
            memberCount: 3,
          ),
          membri: [
            membroDiProva('u1', role: LeagueRole.owner),
            membroDiProva('u2'),
            membroDiProva('u3'),
          ],
        );
        final cubit = LeagueDetailCubit(
          service: fake,
          leagueId: 'lega-1',
          currentUid: 'u1',
        )..avvia();
        await Future<void>.delayed(Duration.zero);
        final s = cubit.state as LeagueDetailReady;
        expect(s.headToHeadInFormazione, isTrue);
        expect(s.requisitiHeadToHeadOk, isFalse);
        expect(s.league.membriMancantiPerAvvio, 1);
        // Niente partite inventate: la classifica non viene nemmeno chiesta.
        expect(fake.ascoltiPunti, 0);
        expect(s.standings, isEmpty);
        await cubit.close();
        fake.dispose();
      },
    );

    test(
      'modalità punti: la classifica arriva e dà la mia posizione',
      () async {
        final fake = FakeLeaguesService(
          lega: legaDiProva(),
          membri: [membroDiProva('u1'), membroDiProva('u2')],
          punti: const {'u1': 50, 'u2': 90},
        );
        final cubit = LeagueDetailCubit(
          service: fake,
          leagueId: 'lega-1',
          currentUid: 'u1',
        )..avvia();
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
        final s = cubit.state as LeagueDetailReady;
        expect(s.standings, hasLength(2));
        expect(s.miaPosizione, 2);
        await cubit.close();
        fake.dispose();
      },
    );

    test('la classifica non si ricalcola se i membri non cambiano', () async {
      final fake = FakeLeaguesService(
        lega: legaDiProva(name: 'Prima'),
        membri: [membroDiProva('u1')],
      );
      final cubit = LeagueDetailCubit(
        service: fake,
        leagueId: 'lega-1',
        currentUid: 'u1',
      )..avvia();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(fake.ascoltiPunti, 1);
      // Cambia solo il nome della lega: l'insieme dei membri è lo stesso, e
      // riaprire la query costerebbe due letture per niente a ogni modifica.
      fake.emettiLega(legaDiProva(name: 'Dopo'));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(fake.ascoltiPunti, 1);
      await cubit.close();
      fake.dispose();
    });

    test('un membro nuovo fa riaprire la query dei punteggi', () async {
      final fake = FakeLeaguesService(
        lega: legaDiProva(),
        membri: [membroDiProva('u1')],
      );
      final cubit = LeagueDetailCubit(
        service: fake,
        leagueId: 'lega-1',
        currentUid: 'u1',
      )..avvia();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      fake.emettiMembri([membroDiProva('u1'), membroDiProva('u2')]);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(fake.ascoltiPunti, 2);
      expect(fake.uidsAscoltati.last, ['u1', 'u2']);
      await cubit.close();
      fake.dispose();
    });

    test('i punteggi cambiano: la classifica interna si muove', () async {
      // IL DIFETTO: la classifica interna si ricalcolava SOLO al cambio dei
      // membri. Ma i punteggi cambiano quando la pipeline pubblica una
      // giornata, che con i membri non c'entra niente: la classifica restava
      // ferma a com'era all'apertura della pagina, e si aggiornava quasi mai
      // — e comunque per il motivo sbagliato.
      final fake = FakeLeaguesService(
        lega: legaDiProva(),
        membri: [membroDiProva('u1'), membroDiProva('u2')],
        punti: const {'u1': 50, 'u2': 90},
      );
      final cubit = LeagueDetailCubit(
        service: fake,
        leagueId: 'lega-1',
        currentUid: 'u1',
      )..avvia();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      var s = cubit.state as LeagueDetailReady;
      expect(s.standings.first.uid, 'u2');
      expect(s.miaPosizione, 2);

      // Giornata pubblicata: nessuno è entrato, nessuno è uscito.
      fake.emettiPunti(const {'u1': 200, 'u2': 90});
      await Future<void>.delayed(Duration.zero);

      s = cubit.state as LeagueDetailReady;
      expect(s.standings.first.uid, 'u1');
      expect(s.standings.first.punti, 200);
      expect(s.miaPosizione, 1);
      // Una sola query aperta: l'insieme dei membri non è cambiato.
      expect(fake.ascoltiPunti, 1);
      await cubit.close();
      fake.dispose();
    });

    test('un membro si rinomina: la classifica lo mostra subito', () async {
      // Corollario dello stesso difetto: nome e squadra della riga vengono dai
      // membri, ma finivano nella classifica solo quando la si rifaceva. Con
      // lo stesso insieme di uid, un rinominarsi non si vedeva mai.
      final fake = FakeLeaguesService(
        lega: legaDiProva(),
        membri: [
          membroDiProva('u1', username: 'Vecchio'),
          membroDiProva('u2'),
        ],
        punti: const {'u1': 200, 'u2': 90},
      );
      final cubit = LeagueDetailCubit(
        service: fake,
        leagueId: 'lega-1',
        currentUid: 'u1',
      )..avvia();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(
        (cubit.state as LeagueDetailReady).standings.first.username,
        'Vecchio',
      );

      fake.emettiMembri([
        membroDiProva('u1', username: 'Nuovo'),
        membroDiProva('u2'),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(
        (cubit.state as LeagueDetailReady).standings.first.username,
        'Nuovo',
      );
      // Stessi uid: la query NON si riapre, si ricalcola e basta.
      expect(fake.ascoltiPunti, 1);
      await cubit.close();
      fake.dispose();
    });

    test(
      'scontri diretti: nessun ascolto dei punteggi, nemmeno ad avvio',
      () async {
        // La classifica a punti non esiste in questa modalità: aprire la query
        // sarebbe pagare letture per una tabella che non si disegna.
        final fake = FakeLeaguesService(
          lega: legaDiProva(mode: LeagueMode.headToHead),
          membri: [membroDiProva('u1'), membroDiProva('u2')],
          punti: const {'u1': 50, 'u2': 90},
        );
        final cubit = LeagueDetailCubit(
          service: fake,
          leagueId: 'lega-1',
          currentUid: 'u1',
        )..avvia();
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        final s = cubit.state as LeagueDetailReady;
        expect(fake.ascoltiPunti, 0);
        expect(s.standings, isEmpty);
        expect(s.standingsInCorso, isFalse);
        await cubit.close();
        fake.dispose();
      },
    );

    test('errore di classifica non abbatte la pagina', () async {
      final fake = FakeLeaguesService(
        lega: legaDiProva(),
        membri: [membroDiProva('u1')],
      )..errorePunti = Exception('boom');
      final cubit = LeagueDetailCubit(
        service: fake,
        leagueId: 'lega-1',
        currentUid: 'u1',
      )..avvia();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      final s = cubit.state as LeagueDetailReady;
      expect(s.standingsErrore, isNotNull);
      // La lega resta leggibile: membri e intestazione ci sono ancora.
      expect(s.membri, hasLength(1));
      await cubit.close();
      fake.dispose();
    });

    test('lega piena: non si può più invitare', () async {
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
      expect(s.puoInvitare, isFalse);
      await cubit.close();
      fake.dispose();
    });

    test('lega archiviata: niente inviti', () async {
      final fake = FakeLeaguesService(
        lega: legaDiProva(status: LeagueStatus.archived),
        membri: [membroDiProva('u1', role: LeagueRole.owner)],
      );
      final cubit = LeagueDetailCubit(
        service: fake,
        leagueId: 'lega-1',
        currentUid: 'u1',
      )..avvia();
      await Future<void>.delayed(Duration.zero);
      expect((cubit.state as LeagueDetailReady).puoInvitare, isFalse);
      await cubit.close();
      fake.dispose();
    });

    test('genera e revoca un invito', () async {
      final fake = FakeLeaguesService(
        lega: legaDiProva(status: LeagueStatus.forming),
        membri: [membroDiProva('u1', role: LeagueRole.owner)],
      );
      final cubit = LeagueDetailCubit(
        service: fake,
        leagueId: 'lega-1',
        currentUid: 'u1',
      )..avvia();
      await Future<void>.delayed(Duration.zero);
      await cubit.generaInvito();
      var s = cubit.state as LeagueDetailReady;
      expect(s.invitoGenerato?.inviteId, fake.invitoDaGenerare.inviteId);

      await cubit.revocaInvito(fake.invitoDaGenerare.inviteId);
      s = cubit.state as LeagueDetailReady;
      // Sparisce dalla UI: un link revocato ma ancora condivisibile è una
      // trappola per chi lo manda.
      expect(s.invitoGenerato, isNull);
      expect(fake.revocati, [fake.invitoDaGenerare.inviteId]);
      await cubit.close();
      fake.dispose();
    });

    test('rimozione membri consentita solo prima dell\'avvio', () async {
      final fake = FakeLeaguesService(
        lega: legaDiProva(status: LeagueStatus.forming),
        membri: [
          membroDiProva('u1', role: LeagueRole.owner),
          membroDiProva('u2'),
        ],
      );
      final cubit = LeagueDetailCubit(
        service: fake,
        leagueId: 'lega-1',
        currentUid: 'u1',
      )..avvia();
      await Future<void>.delayed(Duration.zero);
      expect((cubit.state as LeagueDetailReady).puoRimuovereMembri, isTrue);

      // A competizione avviata togliere un membro cambierebbe risultati già
      // prodotti: il comando non c'è.
      fake.emettiLega(legaDiProva(status: LeagueStatus.active));
      await Future<void>.delayed(Duration.zero);
      expect((cubit.state as LeagueDetailReady).puoRimuovereMembri, isFalse);
      await cubit.close();
      fake.dispose();
    });

    test('errore d\'invito viene mostrato senza perdere la lega', () async {
      final fake =
          FakeLeaguesService(
              lega: legaDiProva(),
              membri: [membroDiProva('u1', role: LeagueRole.owner)],
            )
            ..erroreInvite = const LeagueException(
              'non autorizzato',
              codice: LeagueErrorCodes.notAuthorized,
            );
      final cubit = LeagueDetailCubit(
        service: fake,
        leagueId: 'lega-1',
        currentUid: 'u1',
      )..avvia();
      await Future<void>.delayed(Duration.zero);
      await cubit.generaInvito();
      final s = cubit.state as LeagueDetailReady;
      expect(s.errore, 'non autorizzato');
      expect(s.invitoGenerato, isNull);
      await cubit.close();
      fake.dispose();
    });
  });

  group('operazioni in volo sul dettaglio', () {
    /// Dettaglio già pronto: è la sola condizione in cui i comandi che qui si
    /// provano sono raggiungibili.
    Future<LeagueDetailCubit> pronto(
      FakeLeaguesService fake, {
      String uid = 'u1',
    }) async {
      final cubit = LeagueDetailCubit(
        service: fake,
        leagueId: 'lega-1',
        currentUid: uid,
      )..avvia();
      await Future<void>.delayed(Duration.zero);
      return cubit;
    }

    FakeLeaguesService legaConDueMembri() => FakeLeaguesService(
      lega: legaDiProva(memberCount: 2),
      membri: [
        membroDiProva('u1', role: LeagueRole.owner),
        membroDiProva('u2'),
      ],
    );

    test('lo stream non riapre la porta mentre l\'invito è in volo', () async {
      // IL DIFETTO in una riga: la pagina è viva, quindi mentre la callable
      // risponde arrivano aggiornamenti dello stream (qualcuno entra, il nome
      // cambia). Se ricostruire lo stato azzera `invitoInCorso`, il pulsante
      // torna attivo DURANTE l'operazione e il secondo tocco genera un SECONDO
      // invito valido: due codici in giro per un solo gesto.
      final fake = legaConDueMembri()..cancelloInvito = Completer<void>();
      final cubit = await pronto(fake);

      unawaited(cubit.generaInvito());
      await Future<void>.delayed(Duration.zero);
      expect((cubit.state as LeagueDetailReady).invitoInCorso, isTrue);

      // Un terzo membro entra mentre l'invito sta partendo.
      fake.emettiLega(legaDiProva(memberCount: 3));
      fake.emettiMembri([
        membroDiProva('u1', role: LeagueRole.owner),
        membroDiProva('u2'),
        membroDiProva('u3'),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(
        (cubit.state as LeagueDetailReady).invitoInCorso,
        isTrue,
        reason: 'lo stream ha riabilitato il pulsante durante l\'operazione',
      );

      // Secondo tocco dentro la finestra: deve trovare la porta chiusa.
      unawaited(cubit.generaInvito());
      await Future<void>.delayed(Duration.zero);

      fake.cancelloInvito!.complete();
      await Future<void>.delayed(Duration.zero);

      expect(
        fake.inviteRequestIds,
        hasLength(1),
        reason: 'un solo gesto dell\'utente, un solo invito generato',
      );
      final finale = cubit.state as LeagueDetailReady;
      expect(finale.invitoInCorso, isFalse);
      expect(finale.invitoGenerato, isNotNull);
      await cubit.close();
      fake.dispose();
    });

    test('lo stream non azzera il caricamento del logo in corso', () async {
      // Stessa famiglia di difetto sull'altra operazione lunga: caricare
      // un'immagine dura secondi, e in quei secondi lo stream si muove.
      final fake = legaConDueMembri()..cancelloLogo = Completer<void>();
      final cubit = await pronto(fake);

      final invio = cubit.cambiaLogo(Uint8List.fromList([1, 2, 3]));
      expect((cubit.state as LeagueDetailReady).logoInCorso, isTrue);

      fake.emettiLega(legaDiProva(memberCount: 3));
      await Future<void>.delayed(Duration.zero);

      expect(
        (cubit.state as LeagueDetailReady).logoInCorso,
        isTrue,
        reason: 'lo stream ha azzerato il caricamento del logo in corso',
      );

      // Nella finestra riaperta dal difetto, un secondo tentativo passava e
      // caricava una seconda immagine: qui non deve nemmeno partire.
      await cubit.cambiaLogo(Uint8List.fromList([9, 9, 9]));
      fake.cancelloLogo!.complete();
      await invio;
      expect(fake.logoRequestIds, hasLength(1));
      await cubit.close();
      fake.dispose();
    });

    test(
      'l\'errore del logo sopravvive a un aggiornamento della lega',
      () async {
        // L'errore del logo NON è una notifica di passaggio: è scritto nella
        // pagina insieme al comando «Riprova». Un aggiornamento della lega non
        // deve cancellare l'unico appiglio per rimediare.
        final fake = legaConDueMembri()..erroreLogo = StateError('storage giù');
        final cubit = await pronto(fake);

        await cubit.cambiaLogo(Uint8List.fromList([1, 2, 3]));
        expect((cubit.state as LeagueDetailReady).logoErrore, isNotNull);

        fake.emettiLega(legaDiProva(memberCount: 3));
        await Future<void>.delayed(Duration.zero);

        expect(
          (cubit.state as LeagueDetailReady).logoErrore,
          isNotNull,
          reason: 'l\'errore è sparito insieme al comando per rimediare',
        );
        await cubit.close();
        fake.dispose();
      },
    );

    test('revocare un invito non spegne il logo in caricamento', () async {
      // Ultimo punto del cubit che ricostruiva lo stato da zero invece di
      // aggiornarlo. Revocare un codice deve togliere QUEL codice, non tutto
      // il resto: se durante la revoca stava salendo un logo, l'utente si
      // ritrovava la barra di avanzamento sparita e la porta riaperta per un
      // secondo caricamento della stessa immagine.
      final fake = legaConDueMembri()..cancelloLogo = Completer<void>();
      final cubit = await pronto(fake);

      await cubit.generaInvito();
      final invio = cubit.cambiaLogo(Uint8List.fromList([1, 2, 3]));
      expect((cubit.state as LeagueDetailReady).logoInCorso, isTrue);

      await cubit.revocaInvito(fake.invitoDaGenerare.inviteId);

      final s = cubit.state as LeagueDetailReady;
      // L'invito revocato sparisce: lasciarlo condivisibile inviterebbe a
      // mandare un codice che non funziona.
      expect(s.invitoGenerato, isNull);
      expect(fake.revocati, hasLength(1));
      // Ma il caricamento in corso resta in corso.
      expect(
        s.logoInCorso,
        isTrue,
        reason: 'la revoca ha azzerato un caricamento che stava andando',
      );

      fake.cancelloLogo!.complete();
      await invio;
      expect(fake.logoRequestIds, hasLength(1));
      await cubit.close();
      fake.dispose();
    });

    test('uscita riuscita: il cubit lo dice e smette di ascoltare', () async {
      // Senza un esito la pagina non sa di doversene andare e resta ferma
      // finché le Rules non negano la lettura: l'utente vede «Lega non
      // disponibile» su una lega che ha appena lasciato di sua volontà.
      final fake = legaConDueMembri();
      final cubit = await pronto(fake, uid: 'u2');

      final uscito = await cubit.esci();
      expect(uscito, isTrue);
      expect(fake.usciteChiamate, 1);

      // Le Rules ora negano la lettura: lo stream tace o va in errore. Il
      // dettaglio non deve più reagire, o la schermata cambierebbe sotto la
      // navigazione appena avviata.
      fake.emettiLega(null);
      await Future<void>.delayed(Duration.zero);
      expect(
        cubit.state,
        isA<LeagueDetailReady>(),
        reason: 'il dettaglio ascolta ancora una lega che non è più sua',
      );
      await cubit.close();
      fake.dispose();
    });

    test('uscita fallita: si resta dentro e lo si dice', () async {
      final fake = legaConDueMembri()
        ..erroreUscita = const LeagueException('non ora');
      final cubit = await pronto(fake, uid: 'u2');

      expect(await cubit.esci(), isFalse);
      expect((cubit.state as LeagueDetailReady).errore, 'non ora');
      await cubit.close();
      fake.dispose();
    });

    test('doppio tocco su «Esci»: si esce una volta sola', () async {
      final fake = legaConDueMembri()..cancelloUscita = Completer<void>();
      final cubit = await pronto(fake, uid: 'u2');

      final primo = cubit.esci();
      await Future<void>.delayed(Duration.zero);
      final secondo = cubit.esci();
      fake.cancelloUscita!.complete();
      final esiti = await Future.wait([primo, secondo]);

      expect(fake.usciteChiamate, 1);
      expect(esiti.where((e) => e).length, 1);
      await cubit.close();
      fake.dispose();
    });
  });

  group('conferma dell\'invito', () {
    Future<InviteConfirmationCubit> risolto(
      FakeLeaguesService fake, {
      String token = tokenValido,
      PendingInviteCoordinator? coordinator,
    }) async {
      final cubit = InviteConfirmationCubit(
        service: fake,
        inviteId: token,
        coordinator: coordinator,
      );
      await cubit.risolvi();
      return cubit;
    }

    test(
      'token malformato: invalido subito, senza chiamare il server',
      () async {
        final fake = FakeLeaguesService();
        final cubit = await risolto(fake, token: 'rotto');
        expect(cubit.state, isA<InviteInvalid>());
        expect(
          (cubit.state as InviteInvalid).codice,
          LeagueErrorCodes.inviteInvalid,
        );
        await cubit.close();
      },
    );

    test('invito valido: anteprima e pulsante attivo', () async {
      final fake = FakeLeaguesService(preview: anteprimaDiProva());
      final cubit = await risolto(fake);
      final s = cubit.state as InviteReady;
      expect(s.preview.name, 'Amici del ping pong');
      expect(s.preview.inviterUsername, 'Marco');
      expect(s.puoEntrare, isTrue);
      await cubit.close();
    });

    test('già membro: nessun ingresso, si apre la lega', () async {
      final fake = FakeLeaguesService(
        preview: anteprimaDiProva(viewerState: InviteViewerState.alreadyMember),
      );
      final cubit = await risolto(fake);
      final s = cubit.state as InviteReady;
      expect(s.statoEffettivo, InviteViewerState.alreadyMember);
      expect(s.puoEntrare, isFalse);
      await cubit.close();
    });

    test('limite di cinque leghe raggiunto', () async {
      final fake = FakeLeaguesService(
        preview: anteprimaDiProva(
          viewerState: InviteViewerState.userAtLeagueLimit,
        ),
      );
      final cubit = await risolto(fake);
      expect(
        (cubit.state as InviteReady).statoEffettivo,
        InviteViewerState.userAtLeagueLimit,
      );
      await cubit.close();
    });

    test('lega al completo', () async {
      final fake = FakeLeaguesService(
        preview: anteprimaDiProva(
          viewerState: InviteViewerState.leagueFull,
          memberCount: LeagueRules.maxMembri,
        ),
      );
      final cubit = await risolto(fake);
      expect(
        (cubit.state as InviteReady).statoEffettivo,
        InviteViewerState.leagueFull,
      );
      await cubit.close();
    });

    test('abbonamento mancante: si vede la lega ma non si entra', () async {
      final fake = FakeLeaguesService(
        preview: anteprimaDiProva(
          viewerState: InviteViewerState.entitlementMissing,
        ),
      );
      final cubit = await risolto(fake);
      final s = cubit.state as InviteReady;
      expect(s.puoEntrare, isFalse);
      // La lega resta mostrata: dire di no facendo vedere a cosa, così chi
      // deve abbonarsi sa per cosa lo sta facendo.
      expect(s.preview.name, isNotEmpty);
      await cubit.close();
    });

    test('lega non più disponibile', () async {
      final fake = FakeLeaguesService(
        preview: anteprimaDiProva(
          viewerState: InviteViewerState.leagueUnavailable,
          status: LeagueStatus.archived,
        ),
      );
      final cubit = await risolto(fake);
      expect(
        (cubit.state as InviteReady).statoEffettivo,
        InviteViewerState.leagueUnavailable,
      );
      await cubit.close();
    });

    test('invito revocato: definitivo, niente "riprova"', () async {
      final fake = FakeLeaguesService()
        ..erroreResolve = const LeagueException(
          'revocato',
          codice: LeagueErrorCodes.inviteRevoked,
        );
      final cubit = await risolto(fake);
      expect(cubit.state, isA<InviteInvalid>());
      await cubit.close();
    });

    test('invito scaduto: definitivo', () async {
      final fake = FakeLeaguesService()
        ..erroreResolve = const LeagueException(
          'scaduto',
          codice: LeagueErrorCodes.inviteExpired,
        );
      final cubit = await risolto(fake);
      expect(cubit.state, isA<InviteInvalid>());
      await cubit.close();
    });

    test('guasto di rete: recuperabile, si può riprovare', () async {
      // Distinzione che conta: un invito sano dietro una rete rotta non deve
      // essere raccontato come invito non valido.
      final fake = FakeLeaguesService()
        ..erroreResolve = const LeagueException('server irraggiungibile');
      final cubit = await risolto(fake);
      expect(cubit.state, isA<InviteResolveFailed>());
      await cubit.close();
    });

    test('ingresso riuscito e invito consumato', () async {
      final store = MemoryInviteStore();
      final coordinator = PendingInviteCoordinator(store: store);
      coordinator.osservaRotta(Uri.parse('/invito/$tokenValido'));
      final fake = FakeLeaguesService(preview: anteprimaDiProva());
      final cubit = await risolto(fake, coordinator: coordinator);
      await cubit.entra();
      expect(cubit.state, isA<InviteJoined>());
      expect((cubit.state as InviteJoined).leagueId, 'lega-1');
      // Consumato: non deve riaprirsi al prossimo avvio.
      expect(await store.leggi(), isNull);
      await cubit.close();
    });

    test('la lega si riempie fra anteprima e ingresso', () async {
      // Il caso del cinquantunesimo: l'anteprima diceva di sì, il server dice
      // di no. Vince il server, e la pagina si riscrive di conseguenza.
      final fake = FakeLeaguesService(preview: anteprimaDiProva())
        ..erroreJoin = const LeagueException(
          'piena',
          codice: LeagueErrorCodes.leagueFull,
        );
      final cubit = await risolto(fake);
      expect((cubit.state as InviteReady).puoEntrare, isTrue);
      await cubit.entra();
      final s = cubit.state as InviteReady;
      expect(s.statoEffettivo, InviteViewerState.leagueFull);
      expect(s.puoEntrare, isFalse);
      await cubit.close();
    });

    test('quinta lega raggiunta fra anteprima e ingresso', () async {
      final fake = FakeLeaguesService(preview: anteprimaDiProva())
        ..erroreJoin = LeagueException(
          leagueErrorMessage('failed-precondition', null, const {
            'codice': LeagueErrorCodes.leagueLimitReached,
          }),
          codice: LeagueErrorCodes.leagueLimitReached,
        );
      final cubit = await risolto(fake);
      await cubit.entra();
      final s = cubit.state as InviteReady;
      expect(s.statoEffettivo, InviteViewerState.userAtLeagueLimit);
      expect(s.erroreJoin, 'Non puoi entrare in altre leghe.');
      await cubit.close();
    });

    test(
      'già membro scoperto all\'ingresso: l\'invito è comunque servito',
      () async {
        final store = MemoryInviteStore();
        final coordinator = PendingInviteCoordinator(store: store);
        coordinator.osservaRotta(Uri.parse('/invito/$tokenValido'));
        final fake = FakeLeaguesService(preview: anteprimaDiProva())
          ..erroreJoin = const LeagueException(
            'già dentro',
            codice: LeagueErrorCodes.alreadyMember,
          );
        final cubit = await risolto(fake, coordinator: coordinator);
        await cubit.entra();
        expect(
          (cubit.state as InviteReady).statoEffettivo,
          InviteViewerState.alreadyMember,
        );
        // Consumato lo stesso: altrimenti questa pagina si riaprirebbe a ogni
        // avvio per un invito che non serve più.
        expect(await store.leggi(), isNull);
        await cubit.close();
      },
    );

    test('abbonamento mancante scoperto all\'ingresso', () async {
      final fake = FakeLeaguesService(preview: anteprimaDiProva())
        ..erroreJoin = const LeagueException(
          'niente abbonamento',
          codice: LeagueErrorCodes.entitlementMissing,
        );
      final cubit = await risolto(fake);
      await cubit.entra();
      expect(
        (cubit.state as InviteReady).statoEffettivo,
        InviteViewerState.entitlementMissing,
      );
      await cubit.close();
    });

    test('non si entra due volte con un solo tocco', () async {
      final fake = FakeLeaguesService(preview: anteprimaDiProva());
      final cubit = await risolto(fake);
      // Due invocazioni in volo insieme: la seconda deve trovare la porta
      // chiusa (e comunque il server è idempotente sull'identificativo).
      await Future.wait([cubit.entra(), cubit.entra()]);
      expect(fake.joinRequestIds, hasLength(1));
      await cubit.close();
    });

    test(
      'chi rinuncia non si ritrova la pagina addosso al prossimo avvio',
      () async {
        final store = MemoryInviteStore();
        final coordinator = PendingInviteCoordinator(store: store);
        coordinator.osservaRotta(Uri.parse('/invito/$tokenValido'));
        final fake = FakeLeaguesService(preview: anteprimaDiProva());
        final cubit = await risolto(fake, coordinator: coordinator);
        await cubit.rinuncia();
        expect(await store.leggi(), isNull);
        await cubit.close();
      },
    );

    test('anteprima di classifica mostrata quando c\'è', () async {
      final fake = FakeLeaguesService(
        preview: anteprimaDiProva(
          standingsPreview: const [
            LeagueStanding(rank: 1, uid: 'u2', username: 'Bea', punti: 90),
          ],
        ),
      );
      final cubit = await risolto(fake);
      expect(
        (cubit.state as InviteReady).preview.standingsPreview,
        hasLength(1),
      );
      await cubit.close();
    });
  });
}
