import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:fyp/core/models/league_errors.dart';
import 'package:fyp/core/models/league_invite.dart';
import 'package:fyp/core/models/league_model.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/features/leagues/invite_confirmation_page.dart';
import 'package:fyp/features/leagues/league_detail_page.dart';
import 'package:fyp/features/leagues/my_leagues_page.dart';

import 'fake_leagues_service.dart';

/// Le pagine sono montate senza router: quello che va verificato qui è cosa
/// l'utente LEGGE in ogni stato, non dove lo porta il tocco (la navigazione è
/// coperta dai test della guardia in `invite_link_test.dart`).
Widget _app(Widget child) => MaterialApp(theme: buildAppTheme(), home: child);

void main() {
  group('Le mie leghe', () {
    testWidgets('stato vuoto: dice entrambe le vie d\'ingresso', (t) async {
      await t.pumpWidget(
        _app(
          MyLeaguesPage(
            serviceOverride: FakeLeaguesService(),
            uidOverride: 'u1',
          ),
        ),
      );
      await t.pumpAndSettle();

      expect(find.text('Nessuna lega privata'), findsOneWidget);
      expect(find.textContaining('codice di un invito'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Crea lega'), findsOneWidget);
      // Chi aspetta un invito deve avere QUI qualcosa da toccare, non solo da
      // leggere: lo stato vuoto è esattamente lo stato in cui si trova chi è
      // appena stato invitato e non è ancora entrato da nessuna parte.
      expect(find.byType(EntraConCodice), findsOneWidget);
      expect(
        find.widgetWithText(FilledButton, 'Entra nella lega'),
        findsOneWidget,
      );
    });

    testWidgets('elenco: nome, modalità e conteggio membri', (t) async {
      await t.pumpWidget(
        _app(
          MyLeaguesPage(
            serviceOverride: FakeLeaguesService(
              leghe: [
                sommarioDiProva('a', name: 'Amici del ping pong'),
                sommarioDiProva(
                  'b',
                  name: 'Ufficio',
                  mode: LeagueMode.headToHead,
                  status: LeagueStatus.forming,
                  memberCount: 3,
                ),
              ],
            ),
            uidOverride: 'u1',
          ),
        ),
      );
      await t.pumpAndSettle();

      expect(find.text('Amici del ping pong'), findsOneWidget);
      expect(find.text('Ufficio'), findsOneWidget);
      expect(find.text('Punti'), findsOneWidget);
      expect(find.text('Scontri diretti'), findsOneWidget);
      expect(find.text('In formazione'), findsOneWidget);
      expect(find.textContaining('2 di 5 leghe usate'), findsOneWidget);
    });

    testWidgets('al quinto: il limite è dichiarato e il pulsante sparisce', (
      t,
    ) async {
      await t.pumpWidget(
        _app(
          MyLeaguesPage(
            serviceOverride: FakeLeaguesService(
              leghe: List.generate(5, (i) => sommarioDiProva('l$i')),
            ),
            uidOverride: 'u1',
          ),
        ),
      );
      await t.pumpAndSettle();

      expect(find.textContaining('massimo di 5 leghe'), findsOneWidget);
      // Meglio dirlo qui che sulla pagina di un invito, dove non si può fare
      // niente.
      expect(find.byType(FloatingActionButton), findsNothing);
    });
  });

  group('conferma dell\'invito', () {
    Future<void> monta(
      WidgetTester t, {
      required LeagueInvitePreview? preview,
      Object? erroreResolve,
      Object? erroreJoin,
    }) async {
      final fake = FakeLeaguesService(preview: preview)
        ..erroreResolve = erroreResolve
        ..erroreJoin = erroreJoin;
      await t.pumpWidget(
        _app(
          InviteConfirmationPage(inviteId: tokenValido, serviceOverride: fake),
        ),
      );
      await t.pumpAndSettle();
    }

    testWidgets('valido: lega, invitante e messaggio di prodotto', (t) async {
      await monta(t, preview: anteprimaDiProva());

      expect(find.text('Amici del ping pong'), findsOneWidget);
      expect(find.text('Marco ti invita a entrare'), findsOneWidget);
      expect(
        find.text(
          'Sfida i tuoi amici e scopri chi ne capisce davvero di ping pong.',
        ),
        findsOneWidget,
      );
      final cta = find.widgetWithText(FilledButton, 'Entra nella lega');
      expect(cta, findsOneWidget);
      expect(t.widget<FilledButton>(cta).onPressed, isNotNull);
    });

    testWidgets('già membro: nessun ingresso, si apre la lega', (t) async {
      await monta(
        t,
        preview: anteprimaDiProva(viewerState: InviteViewerState.alreadyMember),
      );

      expect(find.text('Sei già in questa lega'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Apri lega'), findsOneWidget);
      expect(find.text('Entra nella lega'), findsNothing);
    });

    testWidgets('cinque leghe: il testo è quello deciso dal prodotto', (
      t,
    ) async {
      await monta(
        t,
        preview: anteprimaDiProva(
          viewerState: InviteViewerState.userAtLeagueLimit,
        ),
      );

      expect(
        find.textContaining('Non puoi entrare in altre leghe.'),
        findsOneWidget,
      );
      expect(find.text('Entra nella lega'), findsNothing);
    });

    testWidgets('lega al completo: si spiega il limite di 50', (t) async {
      await monta(
        t,
        preview: anteprimaDiProva(
          viewerState: InviteViewerState.leagueFull,
          memberCount: LeagueRules.maxMembri,
        ),
      );

      expect(find.textContaining('al completo'), findsOneWidget);
      expect(find.textContaining('50 membri'), findsOneWidget);
      expect(find.text('Entra nella lega'), findsNothing);
    });

    testWidgets('senza abbonamento: si vede la lega, l\'invito resta valido', (
      t,
    ) async {
      await monta(
        t,
        preview: anteprimaDiProva(
          viewerState: InviteViewerState.entitlementMissing,
        ),
      );

      expect(find.textContaining('abbonamento'), findsOneWidget);
      // È la promessa che tiene in piedi il giro dal sito: si torna e
      // l'invito è ancora qui.
      expect(find.textContaining('l\'invito ti aspetta'), findsOneWidget);
      // La lega resta visibile: si sta dicendo di no A QUALCOSA.
      expect(find.text('Amici del ping pong'), findsOneWidget);
    });

    testWidgets('lega archiviata: non disponibile', (t) async {
      await monta(
        t,
        preview: anteprimaDiProva(
          viewerState: InviteViewerState.leagueUnavailable,
          status: LeagueStatus.archived,
        ),
      );

      expect(find.textContaining('non è più disponibile'), findsOneWidget);
    });

    testWidgets('invito revocato: errore chiaro, nessun "riprova"', (t) async {
      await monta(
        t,
        preview: null,
        erroreResolve: const LeagueException(
          'Questo invito è stato revocato. Chiedi un nuovo link a chi ti ha invitato.',
          codice: LeagueErrorCodes.inviteRevoked,
        ),
      );

      expect(find.text('Invito non valido'), findsOneWidget);
      expect(find.textContaining('revocato'), findsOneWidget);
      // Riprovare non lo aggiusterebbe: si offre l'unica uscita utile.
      expect(find.text('Riprova'), findsNothing);
      expect(
        find.widgetWithText(FilledButton, 'Vai alle mie leghe'),
        findsOneWidget,
      );
    });

    testWidgets('guasto di rete: qui "riprova" ha senso', (t) async {
      await monta(
        t,
        preview: null,
        erroreResolve: const LeagueException('Server non raggiungibile.'),
      );

      expect(find.text('Riprova'), findsOneWidget);
      expect(find.text('Invito non valido'), findsNothing);
    });

    testWidgets('lega piena scoperta al tocco: la pagina si riscrive', (
      t,
    ) async {
      // Il cinquantunesimo membro: l'anteprima diceva di sì, il server dice
      // di no. Vince il server, e la UI smette di promettere l'ingresso.
      await monta(
        t,
        preview: anteprimaDiProva(),
        erroreJoin: const LeagueException(
          'Questa lega è al completo: ha raggiunto i 50 membri.',
          codice: LeagueErrorCodes.leagueFull,
        ),
      );

      await t.tap(find.widgetWithText(FilledButton, 'Entra nella lega'));
      await t.pumpAndSettle();

      expect(find.text('Entra nella lega'), findsNothing);
      expect(find.textContaining('al completo'), findsOneWidget);
    });

    testWidgets('anteprima di classifica quando il server la fornisce', (
      t,
    ) async {
      await monta(
        t,
        preview: anteprimaDiProva(
          standingsPreview: const [
            LeagueStanding(rank: 1, uid: 'u2', username: 'Bea', punti: 90),
            LeagueStanding(rank: 2, uid: 'u3', username: 'Ciro', punti: 71.5),
          ],
        ),
      );

      expect(find.text('Chi comanda'), findsOneWidget);
      expect(find.text('Bea'), findsOneWidget);
      // 90 esatti non si portano dietro uno zero che nei dati non c'è, e il
      // separatore decimale è la virgola: stessa scrittura del dettaglio lega.
      expect(find.text('90'), findsOneWidget);
      expect(find.text('71,5'), findsOneWidget);
      expect(find.text('90.0'), findsNothing);
      expect(find.text('71.5'), findsNothing);
    });
  });

  group('uscita dalla lega', () {
    /// Router ridotto all'osso ma con la STESSA forma di quello vero: la lista
    /// a `/leghe` e il dettaglio come sua figlia. È quello che serve per
    /// verificare dove si finisce, che è il punto del difetto.
    Widget conRouter(FakeLeaguesService fake, {String uid = 'u2'}) {
      final router = GoRouter(
        initialLocation: '/leghe/lega-1',
        routes: [
          GoRoute(
            path: '/leghe',
            builder: (c, s) => const Scaffold(body: Text('LISTA LEGHE')),
            routes: [
              GoRoute(
                path: ':leagueId',
                builder: (c, s) => LeagueDetailPage(
                  leagueId: s.pathParameters['leagueId']!,
                  serviceOverride: fake,
                  uidOverride: uid,
                ),
              ),
            ],
          ),
        ],
      );
      return MaterialApp.router(theme: buildAppTheme(), routerConfig: router);
    }

    FakeLeaguesService legaDiDue() => FakeLeaguesService(
      lega: legaDiProva(memberCount: 2),
      membri: [
        membroDiProva('u1', role: LeagueRole.owner),
        membroDiProva('u2'),
      ],
    );

    testWidgets('uscita confermata: si torna alla lista, non a un errore', (
      t,
    ) async {
      // IL DIFETTO: senza navigazione l'utente restava sul dettaglio finché le
      // Rules non gli negavano la lettura, e allora leggeva «Lega non
      // disponibile» — un errore, per un gesto riuscito e voluto.
      final fake = legaDiDue();
      await t.pumpWidget(conRouter(fake));
      await t.pumpAndSettle();

      await t.tap(find.text('Esci dalla lega'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Esci'));
      await t.pumpAndSettle();

      expect(fake.usciteChiamate, 1);
      expect(find.text('LISTA LEGHE'), findsOneWidget);
      expect(find.byType(LeagueDetailPage), findsNothing);
      expect(find.text('Lega non disponibile'), findsNothing);
      fake.dispose();
    });

    testWidgets('uscita non riuscita: si resta, con il motivo', (t) async {
      final fake = legaDiDue()
        ..erroreUscita = const LeagueException('Riprova più tardi.');
      await t.pumpWidget(conRouter(fake));
      await t.pumpAndSettle();

      await t.tap(find.text('Esci dalla lega'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Esci'));
      await t.pumpAndSettle();

      // Portare alla lista dopo un'uscita fallita racconterebbe una cosa falsa.
      expect(find.text('LISTA LEGHE'), findsNothing);
      expect(find.byType(LeagueDetailPage), findsOneWidget);
      expect(find.text('Riprova più tardi.'), findsOneWidget);
      fake.dispose();
    });

    testWidgets('rinunciando non si esce e non ci si sposta', (t) async {
      final fake = legaDiDue();
      await t.pumpWidget(conRouter(fake));
      await t.pumpAndSettle();

      await t.tap(find.text('Esci dalla lega'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(TextButton, 'Annulla'));
      await t.pumpAndSettle();

      expect(fake.usciteChiamate, 0);
      expect(find.byType(LeagueDetailPage), findsOneWidget);
      fake.dispose();
    });
  });
}
