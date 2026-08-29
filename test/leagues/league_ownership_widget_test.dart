// Le due azioni owner-only e il TABELLONE head-to-head, come li vede chi
// guarda lo schermo.
//
// I test di cubit (`league_ownership_test.dart`) provano che le chiamate
// partano giuste; questi provano che i comandi si vedano solo dove devono, che
// la conferma dica davvero cosa succede, e che il tabellone mostri i numeri
// del server invece di numeri suoi.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:fyp/core/models/league_errors.dart';
import 'package:fyp/core/models/league_h2h.dart';
import 'package:fyp/core/models/league_model.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/core/theme/app_tokens.dart';
import 'package:fyp/features/leagues/league_detail_page.dart';

import 'fake_leagues_service.dart';

Widget _app(Widget child) => MaterialApp(theme: buildAppTheme(), home: child);

/// Superficie ALTA per la durata del test.
///
/// Il dettaglio di una lega e' una `ListView`, che costruisce solo cio' che
/// entra nella finestra: su 800x600 la sezione di gestione e il calendario
/// stanno sotto il bordo e `find.text` non li trova — non perche' manchino, ma
/// perche' non sono ancora stati costruiti. Allargare la finestra e' piu'
/// onesto che scorrere: quello che si vuole provare e' cosa la pagina
/// CONTIENE, non quanto e' lunga.
void _finestraAlta(WidgetTester t, {double altezza = 3000}) {
  t.view.physicalSize = Size(1000, altezza);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

/// Router ridotto ma con la STESSA forma di quello vero: la lista a `/leghe`,
/// il dettaglio come sua figlia. Serve dove il punto è DOVE si finisce.
Widget _conRouter(FakeLeaguesService fake, {String uid = 'u1'}) {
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

FakeLeaguesService _legaDiTre({
  String ownerUid = 'u1',
  LeagueStatus status = LeagueStatus.forming,
}) => FakeLeaguesService(
  lega: legaDiProva(memberCount: 3, ownerUid: ownerUid, status: status),
  membri: [
    membroDiProva(
      'u1',
      role: ownerUid == 'u1' ? LeagueRole.owner : LeagueRole.member,
      username: 'Alice',
    ),
    membroDiProva(
      'u2',
      role: ownerUid == 'u2' ? LeagueRole.owner : LeagueRole.member,
      username: 'Bruno',
    ),
    membroDiProva('u3', username: 'Carla'),
  ],
);

void main() {
  group('gestione della lega: chi la vede', () {
    testWidgets('il proprietario vede i due comandi, e non «Esci»', (t) async {
      _finestraAlta(t);
      final fake = _legaDiTre();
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

      expect(find.text('Gestione della lega'), findsOneWidget);
      expect(find.text('Trasferisci proprietà'), findsOneWidget);
      expect(find.text('Sciogli lega'), findsOneWidget);
      // Il fondatore non esce: `OWNER_CANNOT_LEAVE`. Offrirgli il comando
      // vorrebbe dire proporre un gesto che può solo fallire.
      expect(find.text('Esci dalla lega'), findsNothing);
      fake.dispose();
    });

    testWidgets('un membro semplice vede «Esci» e nient\'altro', (t) async {
      _finestraAlta(t);
      final fake = _legaDiTre(ownerUid: 'u2');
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

      expect(find.text('Esci dalla lega'), findsOneWidget);
      expect(find.text('Gestione della lega'), findsNothing);
      expect(find.text('Trasferisci proprietà'), findsNothing);
      expect(find.text('Sciogli lega'), findsNothing);
      fake.dispose();
    });

    testWidgets('i comandi hanno un bersaglio da 48dp', (t) async {
      _finestraAlta(t);
      final fake = _legaDiTre();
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

      for (final etichetta in ['Trasferisci proprietà', 'Sciogli lega']) {
        final riquadro = t.getSize(
          find.ancestor(
            of: find.text(etichetta),
            matching: find.byType(OutlinedButton),
          ),
        );
        expect(
          riquadro.height,
          greaterThanOrEqualTo(AppLayout.minTouchTarget),
          reason: '$etichetta: sono le due azioni più pesanti della schermata',
        );
      }
      fake.dispose();
    });
  });

  group('trasferimento della proprietà', () {
    testWidgets('si sceglie un membro e la conferma lo NOMINA', (t) async {
      _finestraAlta(t);
      final fake = _legaDiTre();
      await t.pumpWidget(_conRouter(fake));
      await t.pumpAndSettle();

      await t.tap(find.text('Trasferisci proprietà'));
      await t.pumpAndSettle();

      // I finder sono ANCORATI al dialogo: «Bruno» e «Carla» compaiono anche
      // nell'elenco dei membri della pagina sotto, e un `find.text` nudo
      // troverebbe due volte la stessa persona in due posti diversi.
      Finder nelDialogo(String testo) => find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(testo),
      );

      // L'elenco esclude chi guarda: cedere a se stessi è `TRANSFER_TO_SELF`.
      expect(nelDialogo('Bruno'), findsOneWidget);
      expect(nelDialogo('Carla'), findsOneWidget);
      expect(nelDialogo('Alice'), findsNothing);

      // Senza scelta il comando non è attivo.
      final continua = find.widgetWithText(FilledButton, 'Continua');
      expect(t.widget<FilledButton>(continua).onPressed, isNull);

      await t.tap(nelDialogo('Bruno'));
      await t.pumpAndSettle();
      await t.tap(continua);
      await t.pumpAndSettle();

      // «Trasferisci» da solo non dice a chi: la conferma nomina la persona.
      expect(find.textContaining('Passare la lega a Bruno?'), findsOneWidget);
      expect(find.textContaining('Tu resterai nella lega'), findsOneWidget);

      await t.tap(find.widgetWithText(FilledButton, 'Trasferisci'));
      await t.pumpAndSettle();

      expect(fake.trasferimenti.single.uid, 'u2');
      fake.dispose();
    });

    testWidgets('rinunciando alla conferma non si trasferisce niente', (
      t,
    ) async {
      _finestraAlta(t);
      final fake = _legaDiTre();
      await t.pumpWidget(_conRouter(fake));
      await t.pumpAndSettle();

      await t.tap(find.text('Trasferisci proprietà'));
      await t.pumpAndSettle();
      await t.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Carla'),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Continua'));
      await t.pumpAndSettle();
      // `.last`: la conferma sta SOPRA la finestra di scelta, che resta
      // aperta apposta — rinunciare alla conferma non deve costringere a
      // rifare la scelta da capo. Due «Annulla» sono impilati, e quello da
      // premere e' quello in cima.
      await t.tap(find.widgetWithText(TextButton, 'Annulla').last);
      await t.pumpAndSettle();

      expect(fake.trasferimenti, isEmpty);
      // La scelta e' ancora li': si puo' confermare senza ricominciare.
      expect(find.text('Trasferisci proprietà'), findsWidgets);
      fake.dispose();
    });

    testWidgets('rifiuto del server: l\'errore resta nella finestra', (
      t,
    ) async {
      _finestraAlta(t);
      final fake = _legaDiTre()
        ..erroreTrasferimento = const LeagueException(
          'Non fai parte di questa lega.',
          codice: LeagueErrorCodes.notMember,
        );
      await t.pumpWidget(_conRouter(fake));
      await t.pumpAndSettle();

      await t.tap(find.text('Trasferisci proprietà'));
      await t.pumpAndSettle();
      await t.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Bruno'),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Continua'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Trasferisci'));
      await t.pumpAndSettle();

      // La finestra resta aperta, con il motivo accanto all'elenco fra cui
      // scegliere: è lì che si rimedia.
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('Non fai parte di questa lega.'), findsOneWidget);
      fake.dispose();
    });

    testWidgets('trasferito: si resta sulla pagina, e i comandi cambiano', (
      t,
    ) async {
      _finestraAlta(t);
      // Chi cede la lega NON la lascia: resta membro, e la pagina che stava
      // guardando è ancora sua da guardare. Cambia solo cosa può farci.
      final fake = _legaDiTre();
      await t.pumpWidget(_conRouter(fake));
      await t.pumpAndSettle();

      await t.tap(find.text('Trasferisci proprietà'));
      await t.pumpAndSettle();
      await t.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Bruno'),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Continua'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Trasferisci'));
      await t.pumpAndSettle();

      expect(find.byType(LeagueDetailPage), findsOneWidget);
      expect(find.text('LISTA LEGHE'), findsNothing);
      expect(find.textContaining('La lega è ora di Bruno'), findsOneWidget);

      // Poi arriva lo stream con i ruoli nuovi: i permessi si aggiornano
      // senza riaprire niente.
      fake.emettiMembri([
        membroDiProva('u1', role: LeagueRole.member, username: 'Alice'),
        membroDiProva('u2', role: LeagueRole.owner, username: 'Bruno'),
        membroDiProva('u3', username: 'Carla'),
      ]);
      fake.emettiLega(legaDiProva(memberCount: 3, ownerUid: 'u2'));
      await t.pumpAndSettle();

      expect(find.text('Gestione della lega'), findsNothing);
      expect(find.text('Esci dalla lega'), findsOneWidget);
      fake.dispose();
    });
  });

  group('scioglimento della lega', () {
    testWidgets('la conferma dice tutte e cinque le conseguenze', (t) async {
      _finestraAlta(t);
      final fake = _legaDiTre();
      await t.pumpWidget(_conRouter(fake));
      await t.pumpAndSettle();

      await t.tap(find.text('Sciogli lega'));
      await t.pumpAndSettle();

      expect(find.text('Sciogliere la lega?'), findsOneWidget);
      // Solo «la lega sparisce» è intuibile: le altre quattro si
      // scoprirebbero dopo.
      expect(find.textContaining('sparisce da «Le mie leghe»'), findsOneWidget);
      expect(find.textContaining('vengono revocati'), findsOneWidget);
      expect(find.textContaining('Nessuno può più entrare'), findsOneWidget);
      expect(find.textContaining('Il posto torna libero'), findsOneWidget);
      expect(find.textContaining('storico resta conservato'), findsOneWidget);
      expect(find.textContaining('Non si torna indietro'), findsOneWidget);
      // Non è ancora successo niente.
      expect(fake.scioglimenti, 0);
      fake.dispose();
    });

    testWidgets('sciolta: si va alla lista, senza «Lega non disponibile»', (
      t,
    ) async {
      _finestraAlta(t);
      final fake = _legaDiTre();
      await t.pumpWidget(_conRouter(fake));
      await t.pumpAndSettle();

      await t.tap(find.text('Sciogli lega'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Sciogli la lega'));
      await t.pumpAndSettle();

      expect(fake.scioglimenti, 1);
      expect(find.text('LISTA LEGHE'), findsOneWidget);
      expect(find.byType(LeagueDetailPage), findsNothing);
      // Gli stream sono chiusi: nessun rumore da permessi negati dopo
      // un'operazione riuscita.
      expect(find.text('Lega non disponibile'), findsNothing);
      fake.dispose();
    });

    testWidgets('annullando non si scioglie niente', (t) async {
      _finestraAlta(t);
      final fake = _legaDiTre();
      await t.pumpWidget(_conRouter(fake));
      await t.pumpAndSettle();

      await t.tap(find.text('Sciogli lega'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(TextButton, 'Annulla'));
      await t.pumpAndSettle();

      expect(fake.scioglimenti, 0);
      expect(find.byType(LeagueDetailPage), findsOneWidget);
      fake.dispose();
    });

    testWidgets('scioglimento fallito: si resta, con il motivo', (t) async {
      _finestraAlta(t);
      final fake = _legaDiTre()
        ..erroreScioglimento = const LeagueException(
          'Questa lega non è più disponibile.',
          codice: LeagueErrorCodes.leagueUnavailable,
        );
      await t.pumpWidget(_conRouter(fake));
      await t.pumpAndSettle();

      await t.tap(find.text('Sciogli lega'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Sciogli la lega'));
      await t.pumpAndSettle();

      // Portare l'utente alla lista dopo uno scioglimento non riuscito gli
      // racconterebbe una cosa falsa.
      expect(find.byType(LeagueDetailPage), findsOneWidget);
      expect(find.text('LISTA LEGHE'), findsNothing);
      expect(find.text('Questa lega non è più disponibile.'), findsOneWidget);
      fake.dispose();
    });

    testWidgets('lega archiviata dalla console: nessuno dei due comandi', (
      t,
    ) async {
      _finestraAlta(t);
      final fake = _legaDiTre(status: LeagueStatus.archived);
      await t.pumpWidget(_conRouter(fake));
      await t.pumpAndSettle();

      expect(find.text('Sciogli lega'), findsNothing);
      expect(find.text('Trasferisci proprietà'), findsNothing);
      // La sezione resta, e spiega perché non si cede.
      expect(find.text('Gestione della lega'), findsOneWidget);
      fake.dispose();
    });
  });

  group('tabellone head-to-head', () {
    /// Lega H2H avviata, con una giornata giocata e la classifica del server.
    FakeLeaguesService legaAvviata() =>
        FakeLeaguesService(
            lega: legaH2HAvviata(),
            membri: [
              membroDiProva('u1', role: LeagueRole.owner, username: 'Alice'),
              membroDiProva('u2', username: 'Bruno'),
              membroDiProva('u3', username: 'Carla'),
              membroDiProva('u4', username: 'Dario'),
            ],
          )
          ..calendario = calendarioDiProva()
          ..giornate = const [
            H2HGiornata(
              giornataId: 'g07',
              numero: 7,
              indice: 1,
              ciclo: 1,
              turno: 1,
              risultati: [
                H2HRisultato(
                  casa: 'u1',
                  trasferta: 'u4',
                  puntiCasa: 84.5,
                  puntiTrasferta: 71,
                  esito: H2HEsito.casa,
                  puntiH2HCasa: 3,
                ),
                H2HRisultato(
                  casa: 'u2',
                  trasferta: 'u3',
                  puntiCasa: 66,
                  puntiTrasferta: 66,
                  puntiH2HCasa: 1,
                  puntiH2HTrasferta: 1,
                ),
              ],
            ),
          ]
          ..classificaH2H = const H2HClassifica(
            leagueId: 'lega-h2h',
            giornateCalcolate: 1,
            turniPerCiclo: 3,
            ultimaGiornataId: 'g07',
            ultimoTurno: 1,
            ultimoCiclo: 1,
            voci: [
              H2HVoceClassifica(
                rank: 1,
                uid: 'u1',
                punti: 3,
                giocate: 1,
                vittorie: 1,
              ),
              H2HVoceClassifica(
                rank: 2,
                uid: 'u2',
                punti: 1,
                giocate: 1,
                pareggi: 1,
              ),
              H2HVoceClassifica(
                rank: 2,
                uid: 'u3',
                punti: 1,
                giocate: 1,
                pareggi: 1,
              ),
              H2HVoceClassifica(
                rank: 3,
                uid: 'u4',
                punti: 0,
                giocate: 1,
                sconfitte: 1,
              ),
            ],
          );

    Future<void> montaAvviata(WidgetTester t, FakeLeaguesService fake) async {
      _finestraAlta(t, altezza: 5000);
      await t.pumpWidget(
        _app(
          LeagueDetailPage(
            leagueId: 'lega-h2h',
            serviceOverride: fake,
            uidOverride: 'u1',
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    testWidgets('lo scontro concluso: punteggi, esito e punti guadagnati', (
      t,
    ) async {
      _finestraAlta(t);
      final fake = legaAvviata();
      await montaAvviata(t, fake);

      expect(find.text('GIORNATA 7'), findsOneWidget);
      // Il nome dell'avversario NON è nei documenti della competizione: il
      // client lo risolve dalla membership viva.
      expect(find.textContaining('Team u4'), findsWidgets);
      // Numeri all'italiana: virgola per i decimali.
      expect(find.text('84,5'), findsWidgets);
      expect(find.text('71'), findsWidgets);
      // L'esito e i punti sono quelli del server, non una moltiplicazione.
      expect(find.text('Vittoria · +3'), findsOneWidget);
      fake.dispose();
    });

    testWidgets('il prossimo scontro esce dal calendario CONGELATO', (t) async {
      _finestraAlta(t);
      final fake = legaAvviata();
      await montaAvviata(t, fake);

      // Una giornata calcolata ⇒ indice 2 ⇒ turno 2: `u1` contro `u3`.
      expect(find.text('PROSSIMO SCONTRO'), findsOneWidget);
      expect(find.textContaining('Contro Team u3'), findsOneWidget);
      // La giornata NON si nomina: quale sarà la prossima lo decide la
      // pipeline, non il calendario della lega.
      expect(
        find.textContaining('alla prossima giornata calcolata'),
        findsOneWidget,
      );
      fake.dispose();
    });

    testWidgets(
      'la classifica mostra i campi del contratto, e il pari merito',
      (t) async {
        _finestraAlta(t);
        final fake = legaAvviata();
        await montaAvviata(t, fake);

        expect(find.text('Classifica scontri diretti'), findsOneWidget);
        // Punti H2H come punteggio della riga.
        expect(find.text('PT'), findsWidgets);
        expect(find.textContaining('1 giocata · 1V 0N 0P'), findsOneWidget);
        // Due voci allo stesso rank: dense rank, e si dice a parole perché due
        // «2°» di fila si leggono come un refuso.
        expect(find.textContaining('pari merito'), findsNWidgets(2));
        expect(
          find.textContaining('non c\'è un criterio di spareggio'),
          findsOneWidget,
        );
        fake.dispose();
      },
    );

    testWidgets('il calendario mostra giocate e da giocare, distinte', (
      t,
    ) async {
      _finestraAlta(t);
      final fake = legaAvviata();
      await montaAvviata(t, fake);

      expect(find.text('Calendario'), findsOneWidget);
      expect(find.text('Prossimo turno'), findsOneWidget);
      expect(find.textContaining('Da giocare · Turno 2 di 3'), findsOneWidget);
      expect(find.text('Giornata 7'), findsWidgets);
      expect(find.text('Turno 1 di 3'), findsWidgets);
      fake.dispose();
    });

    testWidgets('la lega si avvia MENTRE la pagina è aperta', (t) async {
      // Non c'è un pulsante «Avvia»: la lega entra in competizione alla prima
      // fantagiornata pubblicata. Con un `.get()` chi stava guardando il
      // riquadro «in formazione» ci sarebbe rimasto davanti.
      final fake = FakeLeaguesService(
        lega: legaDiProva(
          id: 'lega-h2h',
          mode: LeagueMode.headToHead,
          status: LeagueStatus.forming,
          memberCount: 4,
        ),
        membri: [
          membroDiProva('u1', role: LeagueRole.owner, username: 'Alice'),
          membroDiProva('u2', username: 'Bruno'),
          membroDiProva('u3', username: 'Carla'),
          membroDiProva('u4', username: 'Dario'),
        ],
      );
      await montaAvviata(t, fake);
      expect(
        find.text('La competizione non è ancora iniziata'),
        findsOneWidget,
      );
      expect(find.text('Calendario'), findsNothing);

      fake.emettiLega(legaH2HAvviata());
      fake.emettiCalendario(calendarioDiProva());
      await t.pumpAndSettle();

      expect(find.text('La competizione non è ancora iniziata'), findsNothing);
      expect(find.text('Calendario'), findsOneWidget);
      // Nessuna giornata calcolata: si proietta il turno 1.
      expect(find.textContaining('Da giocare · Turno 1 di 3'), findsOneWidget);
      fake.dispose();
    });

    testWidgets('avviata: il comando «invita» non c\'è più', (t) async {
      _finestraAlta(t);
      final fake = legaAvviata();
      await montaAvviata(t, fake);

      expect(find.text('Genera codice d\'invito'), findsNothing);
      expect(find.text('Genera un altro codice'), findsNothing);
      expect(
        find.textContaining('La competizione di questa lega è già iniziata'),
        findsOneWidget,
      );
      fake.dispose();
    });

    testWidgets('una lega POINTS non mostra niente di tutto questo', (t) async {
      _finestraAlta(t);
      final fake = _legaDiTre();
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

      expect(find.text('Calendario'), findsNothing);
      expect(find.text('Classifica scontri diretti'), findsNothing);
      // E continua ad avere la sua classifica a punti, e il suo invito.
      expect(find.text('Classifica'), findsOneWidget);
      expect(find.text('Genera codice d\'invito'), findsOneWidget);
      // Nessun ascolto dei documenti H2H: tre listener per tre documenti che
      // non esistono sarebbero tre letture pagate per niente.
      expect(fake.ascoltiH2H, 0);
      fake.dispose();
    });
  });
}
