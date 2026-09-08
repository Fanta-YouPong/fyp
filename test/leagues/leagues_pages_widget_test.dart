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

    testWidgets('senza iscrizione: si vede la lega, l\'invito resta valido', (
      t,
    ) async {
      await monta(
        t,
        preview: anteprimaDiProva(
          viewerState: InviteViewerState.entitlementMissing,
        ),
      );

      expect(find.textContaining('iscrizione'), findsOneWidget);
      // La promessa: l'invito resta salvato e la pagina non rimanda a nulla
      // fuori dall'app (nessun «completala sul sito»).
      expect(find.textContaining('ti aspetta qui'), findsOneWidget);
      expect(find.textContaining('sul sito'), findsNothing);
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

  group('inviti attivi nel dettaglio', () {
    FakeLeaguesService legaAmministrata({
      LeagueInviteList elenco = const LeagueInviteList(),
      LeagueStatus status = LeagueStatus.forming,
    }) => FakeLeaguesService(
      lega: legaDiProva(status: status, memberCount: 2),
      membri: [
        membroDiProva('u1', role: LeagueRole.owner, username: 'Alice'),
        membroDiProva('u2', username: 'Bob'),
      ],
    )..elencoInviti = elenco;

    testWidgets('i codici attivi si vedono, anche quelli di altre sessioni', (
      t,
    ) async {
      // IL DIFETTO CHIUSO QUI: prima la pagina teneva UN invito, in memoria,
      // quello generato in questa sessione. Gli altri esistevano, funzionavano
      // ed erano invisibili — quindi non revocabili da nessuna superficie.
      final fake = legaAmministrata(
        elenco: LeagueInviteList(
          invites: [
            invitoAttivoDiProva(
              'aB3dE5fG7hJ9kL1mN3pQ5r',
              createdAt: DateTime.now().subtract(const Duration(hours: 3)),
              useCount: 2,
            ),
            invitoAttivoDiProva('zY9xW7vU5tS3rQ1pO9nM7l', creatoDa: 'u2'),
          ],
        ),
      );
      await t.pumpWidget(
        _app(
          LeagueDetailPage(
            leagueId: 'lega-1',
            serviceOverride: fake,
            uidOverride: 'u1',
          ),
        ),
      );
      await t.pumpAndSettle();

      expect(find.text('aB3dE5fG7hJ9kL1mN3pQ5r'), findsOneWidget);
      expect(find.text('zY9xW7vU5tS3rQ1pO9nM7l'), findsOneWidget);
      // Data e utilizzi, ma solo dove il server li ha mandati — e l'autore
      // solo se NON è chi guarda. Il codice di Alice, letto da Alice, porta
      // quindi data e utilizzi e basta: «da Alice» sarebbe rumore.
      expect(find.text('Creato 3 ore fa · usato 2 volte'), findsOneWidget);
      // Quello di Bob non ha data né utilizzi: resta solo l'autore, che è
      // esattamente l'informazione per cui l'elenco esiste.
      expect(find.text('da Bob'), findsOneWidget);
      fake.dispose();
    });

    testWidgets('nessun codice attivo: lo si dice, e non è un errore', (
      t,
    ) async {
      final fake = legaAmministrata();
      await t.pumpWidget(
        _app(
          LeagueDetailPage(
            leagueId: 'lega-1',
            serviceOverride: fake,
            uidOverride: 'u1',
          ),
        ),
      );
      await t.pumpAndSettle();

      expect(find.textContaining('Nessun codice attivo'), findsOneWidget);
      expect(find.text('Genera codice d\'invito'), findsOneWidget);
      fake.dispose();
    });

    testWidgets('la finestra piena del server viene dichiarata', (t) async {
      final fake = legaAmministrata(
        elenco: LeagueInviteList(
          invites: [invitoAttivoDiProva('aB3dE5fG7hJ9kL1mN3pQ5r')],
          troncato: true,
        ),
      );
      await t.pumpWidget(
        _app(
          LeagueDetailPage(
            leagueId: 'lega-1',
            serviceOverride: fake,
            uidOverride: 'u1',
          ),
        ),
      );
      await t.pumpAndSettle();

      // Un elenco parziale mostrato come completo è il modo esatto in cui un
      // invito dimenticato resta aperto.
      expect(find.textContaining('la lega ne ha altri'), findsOneWidget);
      fake.dispose();
    });

    testWidgets('si revoca un invito PRECEDENTE, non solo l\'ultimo', (
      t,
    ) async {
      final fake = legaAmministrata(
        elenco: LeagueInviteList(
          invites: [
            invitoAttivoDiProva('aB3dE5fG7hJ9kL1mN3pQ5r'),
            invitoAttivoDiProva('zY9xW7vU5tS3rQ1pO9nM7l'),
          ],
        ),
      );
      await t.pumpWidget(
        _app(
          LeagueDetailPage(
            leagueId: 'lega-1',
            serviceOverride: fake,
            uidOverride: 'u1',
          ),
        ),
      );
      await t.pumpAndSettle();

      // Il primo comando di revoca è quello della prima riga.
      await t.tap(find.byTooltip('Revoca invito').first);
      await t.pumpAndSettle();
      expect(find.text('Revocare l\'invito?'), findsOneWidget);
      await t.tap(find.widgetWithText(FilledButton, 'Revoca'));
      await t.pumpAndSettle();

      expect(fake.revocati, ['aB3dE5fG7hJ9kL1mN3pQ5r']);
      // Sparisce quello revocato, resta l'altro: un codice revocato ma ancora
      // condivisibile è una trappola per chi lo manda.
      expect(find.text('aB3dE5fG7hJ9kL1mN3pQ5r'), findsNothing);
      expect(find.text('zY9xW7vU5tS3rQ1pO9nM7l'), findsOneWidget);
      fake.dispose();
    });

    testWidgets('rinunciando alla revoca il codice resta valido', (t) async {
      final fake = legaAmministrata(
        elenco: LeagueInviteList(
          invites: [invitoAttivoDiProva('aB3dE5fG7hJ9kL1mN3pQ5r')],
        ),
      );
      await t.pumpWidget(
        _app(
          LeagueDetailPage(
            leagueId: 'lega-1',
            serviceOverride: fake,
            uidOverride: 'u1',
          ),
        ),
      );
      await t.pumpAndSettle();

      await t.tap(find.byTooltip('Revoca invito'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(TextButton, 'Annulla'));
      await t.pumpAndSettle();

      expect(fake.revocati, isEmpty);
      expect(find.text('aB3dE5fG7hJ9kL1mN3pQ5r'), findsOneWidget);
      fake.dispose();
    });

    testWidgets('lettura fallita: si dice, con «Riprova» accanto', (t) async {
      final fake = legaAmministrata()
        ..erroreElencoInviti = const LeagueException(
          'Server non raggiungibile. Controlla la connessione e riprova.',
        );
      await t.pumpWidget(
        _app(
          LeagueDetailPage(
            leagueId: 'lega-1',
            serviceOverride: fake,
            uidOverride: 'u1',
          ),
        ),
      );
      await t.pumpAndSettle();

      expect(find.textContaining('Server non raggiungibile'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Riprova'), findsOneWidget);
      // «Nessun codice attivo» sarebbe una bugia: non si sa se ce ne siano.
      expect(find.textContaining('Nessun codice attivo'), findsNothing);

      fake.erroreElencoInviti = null;
      fake.elencoInviti = LeagueInviteList(
        invites: [invitoAttivoDiProva('aB3dE5fG7hJ9kL1mN3pQ5r')],
      );
      await t.tap(find.widgetWithText(TextButton, 'Riprova'));
      await t.pumpAndSettle();
      expect(find.text('aB3dE5fG7hJ9kL1mN3pQ5r'), findsOneWidget);
      fake.dispose();
    });

    testWidgets('un membro semplice non vede nulla di tutto questo', (t) async {
      final fake = legaAmministrata(
        elenco: LeagueInviteList(
          invites: [invitoAttivoDiProva('aB3dE5fG7hJ9kL1mN3pQ5r')],
        ),
      );
      await t.pumpWidget(
        _app(
          LeagueDetailPage(
            leagueId: 'lega-1',
            serviceOverride: fake,
            uidOverride: 'u2',
          ),
        ),
      );
      await t.pumpAndSettle();

      expect(find.text('Invita'), findsNothing);
      expect(find.text('aB3dE5fG7hJ9kL1mN3pQ5r'), findsNothing);
      // E la callable non è stata nemmeno spesa per farsi dire di no.
      expect(fake.elenchiInvitiChiesti, 0);
      fake.dispose();
    });

    testWidgets('lega archiviata: nessun invito, e il motivo', (t) async {
      final fake = legaAmministrata(status: LeagueStatus.archived);
      await t.pumpWidget(
        _app(
          LeagueDetailPage(
            leagueId: 'lega-1',
            serviceOverride: fake,
            uidOverride: 'u1',
          ),
        ),
      );
      await t.pumpAndSettle();

      expect(find.textContaining('archiviata'), findsOneWidget);
      expect(find.text('Genera codice d\'invito'), findsNothing);
      fake.dispose();
    });
  });

  group('rinomina dal dettaglio', () {
    FakeLeaguesService lega({
      LeagueRole ruoloDiChiGuarda = LeagueRole.owner,
      LeagueStatus status = LeagueStatus.forming,
    }) => FakeLeaguesService(
      lega: legaDiProva(status: status, memberCount: 2),
      membri: [
        membroDiProva('u1', role: ruoloDiChiGuarda, username: 'Alice'),
        membroDiProva('u2', username: 'Bob'),
      ],
    );

    Widget pagina(FakeLeaguesService fake) => _app(
      LeagueDetailPage(
        leagueId: 'lega-1',
        serviceOverride: fake,
        uidOverride: 'u1',
      ),
    );

    testWidgets('il comando c\'è per chi amministra', (t) async {
      final fake = lega();
      await t.pumpWidget(pagina(fake));
      await t.pumpAndSettle();
      expect(find.byTooltip('Rinomina la lega'), findsOneWidget);
      fake.dispose();
    });

    testWidgets('un membro semplice non lo vede', (t) async {
      final fake = lega(ruoloDiChiGuarda: LeagueRole.member);
      await t.pumpWidget(pagina(fake));
      await t.pumpAndSettle();
      expect(find.byTooltip('Rinomina la lega'), findsNothing);
      fake.dispose();
    });

    testWidgets('lega archiviata: il comando non si offre', (t) async {
      // Il server rifiuterebbe (LEAGUE_UNAVAILABLE): offrirlo significherebbe
      // mostrare un comando che può solo fallire.
      final fake = lega(status: LeagueStatus.archived);
      await t.pumpWidget(pagina(fake));
      await t.pumpAndSettle();
      expect(find.byTooltip('Rinomina la lega'), findsNothing);
      fake.dispose();
    });

    testWidgets('si rinomina, e il nome nuovo arriva dallo STREAM', (t) async {
      final fake = lega();
      await t.pumpWidget(pagina(fake));
      await t.pumpAndSettle();

      await t.tap(find.byTooltip('Rinomina la lega'));
      await t.pumpAndSettle();
      expect(find.text('Rinomina la lega'), findsWidgets);

      await t.enterText(find.byType(TextField), 'Campioni del garage');
      await t.tap(find.widgetWithText(FilledButton, 'Salva'));
      await t.pumpAndSettle();

      expect(fake.rinominati, ['Campioni del garage']);
      // La finestra si chiude e l'esito si annuncia.
      expect(find.byType(TextField), findsNothing);
      expect(find.textContaining('La lega ora si chiama'), findsOneWidget);

      // Il nome nella pagina NON è stato scritto dal cubit: cambia quando
      // parla lo stream, che è la stessa fonte di ogni altra superficie.
      fake.emettiLega(legaDiProva(name: 'Campioni del garage'));
      await t.pumpAndSettle();
      expect(find.text('Campioni del garage'), findsWidgets);
      fake.dispose();
    });

    testWidgets('nome troppo corto: si dice sotto il campo, e non si parte', (
      t,
    ) async {
      final fake = lega();
      await t.pumpWidget(pagina(fake));
      await t.pumpAndSettle();

      await t.tap(find.byTooltip('Rinomina la lega'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'ab');
      await t.tap(find.widgetWithText(FilledButton, 'Salva'));
      await t.pumpAndSettle();

      // Nessun viaggio di rete per farsi dire una cosa che si sapeva già.
      expect(fake.rinominati, isEmpty);
      expect(find.textContaining('Almeno 3 caratteri'), findsOneWidget);
      // La finestra resta aperta, sul testo da correggere.
      expect(find.byType(TextField), findsOneWidget);
      fake.dispose();
    });

    testWidgets('rifiuto del server: l\'errore resta nella finestra', (
      t,
    ) async {
      final fake = lega()
        ..erroreRinomina = const LeagueException(
          'Non hai i permessi per questa operazione.',
          codice: LeagueErrorCodes.notAuthorized,
        );
      await t.pumpWidget(pagina(fake));
      await t.pumpAndSettle();

      await t.tap(find.byTooltip('Rinomina la lega'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'Campioni del garage');
      await t.tap(find.widgetWithText(FilledButton, 'Salva'));
      await t.pumpAndSettle();

      expect(find.byType(TextField), findsOneWidget);
      expect(find.textContaining('Non hai i permessi'), findsOneWidget);
      fake.dispose();
    });

    testWidgets('annullando non si rinomina', (t) async {
      final fake = lega();
      await t.pumpWidget(pagina(fake));
      await t.pumpAndSettle();

      await t.tap(find.byTooltip('Rinomina la lega'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'Campioni del garage');
      await t.tap(find.widgetWithText(TextButton, 'Annulla'));
      await t.pumpAndSettle();

      expect(fake.rinominati, isEmpty);
      expect(find.byType(TextField), findsNothing);
      fake.dispose();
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
