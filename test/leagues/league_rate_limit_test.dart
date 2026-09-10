// USER_BLOCKED E RATE_LIMITED NELLE LEGHE (#64).
//
// Il backend rifiuta le callable delle leghe a un account sospeso o bannato
// con `USER_BLOCKED`, e applica un limite di frequenza per uid su
// `createLeague`, `createLeagueInvite`, `joinLeague` e `setLeagueLogo` con
// `RATE_LIMITED`.
//
// Due codici, due motivi opposti, lo stesso comportamento richiesto:
//
//   USER_BLOCKED    riprovare non funzionera' MAI. Un pulsante «Riprova»
//                   promette una via d'uscita che non esiste;
//   RATE_LIMITED    la stessa operazione riuscira' fra qualche minuto, ma
//                   ogni tentativo dentro la finestra la allunga. Qui il
//                   pulsante attivo non e' inutile: e' DANNOSO.
//
// Il modo in cui questa cosa sbagliava non era un errore visibile.
// `statoEffettivo` cade su `preview.viewerState` per ogni codice che non sa
// tradurre, e nessuno dei due e' nel vocabolario chiuso di
// `InviteViewerState`: la lega restava «joinable», il messaggio compariva, e
// accanto restava un pulsante che invitava a peggiorare la situazione.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/account_status/account_status.dart';
import 'package:fyp/core/models/league_errors.dart';
import 'package:fyp/core/models/signup_errors.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/features/leagues/bloc/create_league_cubit.dart';
import 'package:fyp/features/leagues/invite_confirmation_page.dart';

import 'fake_leagues_service.dart';

Widget _app(Widget child) => MaterialApp(theme: buildAppTheme(), home: child);

void main() {
  group('il contratto dei due codici', () {
    test('RATE_LIMITED ha un messaggio dedicato, non quello generico', () {
      final messaggio = leagueErrorMessage('resource-exhausted', 'qualsiasi', {
        'codice': LeagueErrorCodes.rateLimited,
      });

      expect(messaggio, contains('Aspetta qualche minuto'));
      expect(
        messaggio,
        isNot('Operazione non riuscita. Riprova.'),
        reason: 'era questo il fallback in cui cadeva prima',
      );
    });

    test('e il testo e lo STESSO dell\'iscrizione, per lo stesso codice', () {
      // Due frasi diverse per lo stesso meccanismo insegnerebbero all'utente
      // che sono due cose diverse.
      expect(
        leagueErrorMessage('resource-exhausted', null, {
          'codice': LeagueErrorCodes.rateLimited,
        }),
        signupErrorMessage('resource-exhausted', null, {
          'codice': SignupErrorCodes.rateLimited,
        }),
      );
    });

    test('USER_BLOCKED sulle leghe da il messaggio dell\'account', () {
      // Non un secondo testo: quello che l'utente ha gia' letto quando gli e'
      // stata rifiutata la formazione.
      expect(
        leagueErrorMessage('permission-denied', null, {
          'codice': kUserBlockedCode,
        }),
        kUserBlockedMessage,
      );
    });

    test('RATE_LIMITED e fra i codici noti', () {
      // `kLeagueErrorCodesNoti` e' cio' che il test di copertura scandisce:
      // un codice fuori da qui e' un codice che puo' cadere nel generico
      // senza che nessuno se ne accorga.
      expect(kLeagueErrorCodesNoti, contains(LeagueErrorCodes.rateLimited));
    });

    test('ritentareNonAiutaOra copre i due codici e nient\'altro', () {
      expect(ritentareNonAiutaOra(LeagueErrorCodes.rateLimited), isTrue);
      expect(ritentareNonAiutaOra(kUserBlockedCode), isTrue);

      // Un rifiuto di merito NON spegne il pulsante: il nome si corregge e si
      // riprova, ed e' esattamente quello che l'utente deve poter fare.
      expect(ritentareNonAiutaOra(LeagueErrorCodes.nameInvalid), isFalse);
      expect(ritentareNonAiutaOra(null), isFalse);
    });
  });

  group('entrare in una lega', () {
    /// Il pulsante «Entra» del ramo joinable.
    ///
    /// Non sparisce dall'albero: la pagina lo costruisce sempre e lo spegne
    /// con `onPressed: null`. Quindi si guarda quello, non la presenza —
    /// `findsNothing` passerebbe solo per i codici che hanno un ramo tutto
    /// loro nel vocabolario di `InviteViewerState`, e questi due non ce
    /// l'hanno di proposito.
    VoidCallback? azioneEntra(WidgetTester t) => t
        .widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Entra nella lega'),
        )
        .onPressed;

    Future<FakeLeaguesService> conRifiutoAllIngresso(
      WidgetTester t,
      LeagueException rifiuto,
    ) async {
      final fake = FakeLeaguesService(preview: anteprimaDiProva())
        ..erroreJoin = rifiuto;
      await t.pumpWidget(
        _app(
          InviteConfirmationPage(inviteId: tokenValido, serviceOverride: fake),
        ),
      );
      await t.pumpAndSettle();
      expect(
        azioneEntra(t),
        isNotNull,
        reason: 'in anteprima la lega e joinable: il pulsante deve esserci',
      );
      await t.tap(find.widgetWithText(FilledButton, 'Entra nella lega'));
      await t.pumpAndSettle();
      return fake;
    }

    testWidgets('dopo RATE_LIMITED il pulsante «Entra» si spegne', (t) async {
      final fake = await conRifiutoAllIngresso(
        t,
        const LeagueException(
          'Hai fatto troppe richieste. Aspetta qualche minuto e riprova.',
          codice: LeagueErrorCodes.rateLimited,
        ),
      );

      // Il messaggio si LEGGE ancora: sparisce l'invito a ritentare, non la
      // spiegazione.
      expect(find.textContaining('Aspetta qualche minuto'), findsOneWidget);
      expect(
        azioneEntra(t),
        isNull,
        reason: 'premerlo di nuovo allungherebbe la finestra del limite',
      );
      fake.dispose();
    });

    testWidgets('dopo USER_BLOCKED il pulsante «Entra» si spegne', (t) async {
      final fake = await conRifiutoAllIngresso(
        t,
        const LeagueException(kUserBlockedMessage, codice: kUserBlockedCode),
      );

      expect(find.textContaining('sospeso o bloccato'), findsOneWidget);
      expect(
        azioneEntra(t),
        isNull,
        reason: 'riprovare non funzionera mai finche l account e bloccato',
      );
      fake.dispose();
    });

    testWidgets('un rifiuto di merito NON spegne il pulsante', (t) async {
      // Il controtest: `puoEntrare` non deve essere diventato «false a ogni
      // errore». `REQUEST_ID_INVALID` e' proprio il caso in cui riprovare e'
      // la cosa giusta, e il suo messaggio lo dice.
      final fake = await conRifiutoAllIngresso(
        t,
        const LeagueException(
          'Richiesta non valida. Riprova.',
          codice: LeagueErrorCodes.requestIdInvalid,
        ),
      );

      expect(find.textContaining('Riprova'), findsOneWidget);
      expect(
        azioneEntra(t),
        isNotNull,
        reason: 'qui riprovare e la cosa giusta e il testo lo promette',
      );
      fake.dispose();
    });
  });

  group('creare una lega', () {
    // Livello cubit: `puoInviare` e' l'unica cosa che decide se il pulsante
    // della pagina e' premibile (`create_league_page.dart:170`), e provarlo
    // qui evita di legare l'asserzione all'albero dei widget di quella
    // schermata.
    Future<CreateLeagueCubit> conRifiutoAllaCreazione(
      LeagueException rifiuto,
    ) async {
      final cubit = CreateLeagueCubit(
        service: FakeLeaguesService()..erroreCreate = rifiuto,
      );
      cubit.cambiaNome('Amici del ping pong');
      expect(cubit.state.puoInviare, isTrue, reason: 'nome valido');
      await cubit.crea();
      return cubit;
    }

    test('dopo RATE_LIMITED il pulsante «Crea» si spegne', () async {
      final cubit = await conRifiutoAllaCreazione(
        const LeagueException(
          'Hai fatto troppe richieste. Aspetta qualche minuto e riprova.',
          codice: LeagueErrorCodes.rateLimited,
        ),
      );

      expect(cubit.state.errore, contains('Aspetta qualche minuto'));
      expect(
        cubit.state.puoInviare,
        isFalse,
        reason: 'il tentativo successivo allungherebbe la finestra',
      );
      await cubit.close();
    });

    test('dopo USER_BLOCKED il pulsante «Crea» si spegne', () async {
      final cubit = await conRifiutoAllaCreazione(
        const LeagueException(kUserBlockedMessage, codice: kUserBlockedCode),
      );

      expect(cubit.state.puoInviare, isFalse);
      await cubit.close();
    });

    test('un nome rifiutato dal server lascia il pulsante attivo', () async {
      // Controtest: qui riprovare E' la cosa giusta, perche' l'utente puo'
      // correggere il nome senza uscire dalla schermata.
      final cubit = await conRifiutoAllaCreazione(
        const LeagueException(
          'Il nome della lega non è valido.',
          codice: LeagueErrorCodes.nameInvalid,
        ),
      );

      expect(
        cubit.state.puoInviare,
        isTrue,
        reason: 'il nome si corregge e si riprova',
      );
      await cubit.close();
    });
  });
}
