// PORTA CHIUSA DOPO L'AVVIO, e stato archiviato/sciolto.
//
// Il calendario head-to-head è congelato sugli uid presenti all'avvio: farne
// entrare uno in più significherebbe riscrivere il girone a partite già
// giocate, cioè cambiare retroattivamente gli accoppiamenti di tutti gli
// altri. Il server rifiuta con `JOIN_CLOSED_AFTER_START`.
//
// Due cose vanno provate, e sono diverse:
//  1. il client PREVIENE il gesto quando lo stato lo rende già noto —
//     `resolveLeagueInvite` risponde `leagueUnavailable` per una lega avviata,
//     e il pulsante non si accende;
//  2. il client SUBISCE comunque il rifiuto del server come autorità — fra
//     l'anteprima e il tocco possono passare minuti, ed è esattamente
//     l'intervallo in cui una lega si avvia.
//
// E il blocco NON tocca le leghe `points`: il controllo del server è su
// `competitionStartedAt`, che quelle non valorizzano mai.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/league_errors.dart';
import 'package:fyp/core/models/league_invite.dart';
import 'package:fyp/core/models/league_model.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/features/leagues/bloc/invite_confirmation_cubit.dart';
import 'package:fyp/features/leagues/invite_confirmation_page.dart';
import 'package:fyp/features/leagues/my_leagues_page.dart';

import 'fake_leagues_service.dart';

Widget _app(Widget child) => MaterialApp(theme: buildAppTheme(), home: child);

void main() {
  group('i tre codici nuovi hanno un messaggio, non il testo del server', () {
    test('nessuno cade nel generico', () {
      for (final codice in [
        LeagueErrorCodes.joinClosedAfterStart,
        LeagueErrorCodes.transferToSelf,
        LeagueErrorCodes.leagueDissolved,
      ]) {
        final messaggio = leagueErrorMessage(
          'failed-precondition',
          'INTERNAL: something went wrong', // il testo del log, non per gli umani
          {'codice': codice},
        );
        expect(messaggio, isNot(contains('INTERNAL')), reason: codice);
        expect(messaggio, isNot('Operazione non riuscita. Riprova.'));
      }
    });

    test('i codici sono nell\'elenco dei noti', () {
      // L'elenco è quello che le verifiche di copertura usano per garantire
      // che nessun codice del backend finisca nel messaggio generico.
      expect(
        kLeagueErrorCodesNoti,
        containsAll([
          LeagueErrorCodes.joinClosedAfterStart,
          LeagueErrorCodes.transferToSelf,
          LeagueErrorCodes.leagueDissolved,
        ]),
      );
    });

    test('il rifiuto arriva anche con `reason` invece di `codice`', () {
      // Il backend li manda in `details.reason`; il client accetta i due nomi
      // come sinonimi, e il contratto lo dichiara.
      expect(
        leagueErrorMessage('failed-precondition', null, {
          'reason': LeagueErrorCodes.joinClosedAfterStart,
        }),
        contains('competizione'),
      );
    });
  });

  group('ingresso in una lega avviata', () {
    /// Anteprima di una lega la cui competizione è partita: il server risponde
    /// `leagueUnavailable`, che è la verità (quel link non fa entrare).
    LeagueInvitePreview anteprimaAvviata() => anteprimaDiProva(
      viewerState: InviteViewerState.leagueUnavailable,
      mode: LeagueMode.headToHead,
      memberCount: 4,
    );

    test('l\'anteprima già impedisce il gesto', () async {
      final fake = FakeLeaguesService(preview: anteprimaAvviata());
      final cubit = InviteConfirmationCubit(
        service: fake,
        inviteId: tokenValido,
      );
      await cubit.risolvi();

      final s = cubit.state as InviteReady;
      expect(s.statoEffettivo, InviteViewerState.leagueUnavailable);
      expect(s.puoEntrare, isFalse);

      // E se qualcuno chiamasse comunque, non parte niente.
      await cubit.entra();
      expect(fake.joinRequestIds, isEmpty);

      await cubit.close();
      fake.dispose();
    });

    test('il rifiuto del server resta l\'autorità, anche dopo un sì', () async {
      // L'anteprima diceva «puoi entrare» — è vero, era vero un minuto fa. Poi
      // la pipeline ha pubblicato una fantagiornata e la lega si è avviata da
      // sola, senza che nessuno premesse niente.
      final fake =
          FakeLeaguesService(
              preview: anteprimaDiProva(mode: LeagueMode.headToHead),
            )
            ..erroreJoin = const LeagueException(
              'La competizione di questa lega è già iniziata: non accetta più nuovi '
              'membri.',
              codice: LeagueErrorCodes.joinClosedAfterStart,
            );
      final cubit = InviteConfirmationCubit(
        service: fake,
        inviteId: tokenValido,
      );
      await cubit.risolvi();
      expect((cubit.state as InviteReady).puoEntrare, isTrue);

      await cubit.entra();
      final s = cubit.state as InviteReady;

      expect(fake.joinRequestIds, hasLength(1));
      expect(s.codiceErroreJoin, LeagueErrorCodes.joinClosedAfterStart);
      // Lo stato scivola su `leagueUnavailable`: il vocabolario dei
      // `viewerState` è chiuso dal contratto e un valore nuovo sarebbe un ramo
      // che nessuno ha scritto.
      expect(s.statoEffettivo, InviteViewerState.leagueUnavailable);
      expect(s.puoEntrare, isFalse);
      // Ma il MOTIVO non si perde.
      expect(s.motivoChiusura, contains('competizione'));

      await cubit.close();
      fake.dispose();
    });

    test(
      'una lega SCIOLTA racconta il suo motivo, non «forse archiviata»',
      () async {
        final fake = FakeLeaguesService(preview: anteprimaDiProva())
          ..erroreJoin = const LeagueException(
            'Questa lega è stata sciolta da chi l\'aveva creata.',
            codice: LeagueErrorCodes.leagueDissolved,
          );
        final cubit = InviteConfirmationCubit(
          service: fake,
          inviteId: tokenValido,
        );
        await cubit.risolvi();
        await cubit.entra();

        final s = cubit.state as InviteReady;
        expect(s.statoEffettivo, InviteViewerState.leagueUnavailable);
        expect(s.motivoChiusura, contains('sciolta'));

        await cubit.close();
        fake.dispose();
      },
    );

    test('una lega POINTS non incontra mai questo rifiuto', () async {
      // Le leghe a punti non valorizzano `competitionStartedAt`, quindi il
      // loro comportamento non cambia di una riga.
      final fake = FakeLeaguesService(
        preview: anteprimaDiProva(mode: LeagueMode.points),
      );
      final cubit = InviteConfirmationCubit(
        service: fake,
        inviteId: tokenValido,
      );
      await cubit.risolvi();

      final s = cubit.state as InviteReady;
      expect(s.preview.mode, LeagueMode.points);
      expect(s.puoEntrare, isTrue);
      expect(s.motivoChiusura, isNull);

      await cubit.entra();
      expect(cubit.state, isA<InviteJoined>());

      await cubit.close();
      fake.dispose();
    });

    test('chi è già membro continua a entrare, avvio o non avvio', () async {
      // Riaprire un vecchio link deve riportare nella lega: il server risponde
      // `alreadyMember: true` e non un rifiuto, anche a competizione avviata.
      final fake = FakeLeaguesService(
        preview: anteprimaDiProva(
          viewerState: InviteViewerState.alreadyMember,
          mode: LeagueMode.headToHead,
        ),
      );
      final cubit = InviteConfirmationCubit(
        service: fake,
        inviteId: tokenValido,
      );
      await cubit.risolvi();

      final s = cubit.state as InviteReady;
      expect(s.statoEffettivo, InviteViewerState.alreadyMember);
      expect(s.motivoChiusura, isNull);

      await cubit.close();
      fake.dispose();
    });
  });

  group('la pagina d\'invito lo dice a chi legge', () {
    testWidgets('il motivo del server vince sulla frase generica', (t) async {
      final fake =
          FakeLeaguesService(
              preview: anteprimaDiProva(mode: LeagueMode.headToHead),
            )
            ..erroreJoin = const LeagueException(
              'La competizione di questa lega è già iniziata: non accetta più nuovi '
              'membri.',
              codice: LeagueErrorCodes.joinClosedAfterStart,
            );
      await t.pumpWidget(
        _app(
          InviteConfirmationPage(inviteId: tokenValido, serviceOverride: fake),
        ),
      );
      await t.pumpAndSettle();

      await t.tap(find.widgetWithText(FilledButton, 'Entra nella lega'));
      await t.pumpAndSettle();

      expect(
        find.textContaining('La competizione di questa lega è già iniziata'),
        findsOneWidget,
      );
      // «forse è archiviata» sarebbe falso: la lega è viva e sta giocando.
      expect(find.textContaining('potrebbe essere stata'), findsNothing);
      expect(
        find.widgetWithText(FilledButton, 'Entra nella lega'),
        findsNothing,
      );
      fake.dispose();
    });

    testWidgets(
      'senza motivo dal server resta la frase generica, e copre due casi',
      (t) async {
        // L'anteprima non sa distinguere: `resolveLeagueInvite` risponde
        // `leagueUnavailable` sia per l'archiviazione sia per l'avvio, e il
        // contratto lo dichiara. La frase generica deve dirlo, non fingere di
        // sapere.
        final fake = FakeLeaguesService(
          preview: anteprimaDiProva(
            viewerState: InviteViewerState.leagueUnavailable,
          ),
        );
        await t.pumpWidget(
          _app(
            InviteConfirmationPage(
              inviteId: tokenValido,
              serviceOverride: fake,
            ),
          ),
        );
        await t.pumpAndSettle();

        expect(find.textContaining('archiviata'), findsOneWidget);
        expect(
          find.textContaining('competizione è già iniziata'),
          findsOneWidget,
        );
        fake.dispose();
      },
    );
  });

  group('stato archiviato e sciolto in «Le mie leghe»', () {
    testWidgets('una lega SCIOLTA non compare: lo specchio non esiste più', (
      t,
    ) async {
      // Il client non filtra niente e non deve: lo scioglimento cancella
      // `users/{uid}/leagues/{leagueId}` nella stessa transazione, ed è ciò
      // che libera il posto nel limite di cinque. Filtrare lato client
      // avrebbe voluto dire tenere il posto occupato e nasconderlo.
      await t.pumpWidget(
        _app(
          MyLeaguesPage(
            serviceOverride: FakeLeaguesService(
              leghe: [sommarioDiProva('viva', name: 'Amici del ping pong')],
            ),
            uidOverride: 'u1',
          ),
        ),
      );
      await t.pumpAndSettle();

      expect(find.text('Amici del ping pong'), findsOneWidget);
      expect(find.textContaining('1 di 5 leghe usate'), findsOneWidget);
    });

    testWidgets('una lega archiviata DALLA CONSOLE compare, con lo stato', (
      t,
    ) async {
      // Sospensione reversibile: lo specchio resta, con `status: archived`, e
      // `leaguesCount` non si muove. Nasconderla direbbe a chi la cerca che è
      // sparita, e il posto resterebbe occupato senza spiegazione.
      await t.pumpWidget(
        _app(
          MyLeaguesPage(
            serviceOverride: FakeLeaguesService(
              leghe: [
                sommarioDiProva(
                  'sospesa',
                  name: 'Ufficio',
                  status: LeagueStatus.archived,
                ),
              ],
            ),
            uidOverride: 'u1',
          ),
        ),
      );
      await t.pumpAndSettle();

      expect(find.text('Ufficio'), findsOneWidget);
      expect(find.text('Archiviata'), findsOneWidget);
      expect(find.textContaining('1 di 5 leghe usate'), findsOneWidget);
    });
  });
}
