// INSTRADAMENTO PER TIPO DI GIORNATA (fyp #58, TP-001 §1 / CF-001 §3).
//
// La regola: nelle Fantagiornate Torneo la Home propone i PRONOSTICI al posto
// della formazione, e la formazione non è raggiungibile per quella giornata.
// Nelle giornate di campionato non cambia niente — ed è metà del lavoro di
// queste prove: una feature nuova che sposta anche solo un bottone delle
// giornate esistenti è una regressione, non un'aggiunta.
//
// La deadline NON viene ricalcolata per tipo: è quella del calendario, la
// stessa `FinestraSchieramento` per entrambi i contratti.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/schieramento_window.dart';
import 'package:fyp/core/router/app_router.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/features/home/widgets/next_matchday_card.dart';
import 'package:fyp/features/team/widgets/giornata_torneo_view.dart';
import 'package:go_router/go_router.dart';

final _now = DateTime(2026, 12, 3, 10);

FantagiornataModel _giornata(TipoGiornata tipo) => FantagiornataModel(
  id: 'g11',
  numero: 11,
  tipo: tipo,
  dataInizio: _now.add(const Duration(days: 1)),
  deadline: _now.add(const Duration(hours: 5)),
);

FinestraSchieramento _finestra(TipoGiornata tipo, {bool aperta = true}) =>
    FinestraSchieramento(
      aperta: aperta,
      motivo: aperta
          ? MotivoFinestraSchieramento.disponibile
          : MotivoFinestraSchieramento.attesaCalcolo,
      giornataTarget: _giornata(tipo),
      termine: aperta
          ? _now.add(const Duration(hours: 5))
          : _now.subtract(const Duration(minutes: 1)),
    );

/// Card con un router vero: serve a osservare DOVE porta il bottone.
Future<void> _mostraCard(
  WidgetTester tester,
  FinestraSchieramento finestra, {
  bool rosaCompleta = true,
}) async {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Scaffold(
          body: Center(
            child: NextMatchdayCard(
              finestra: finestra,
              now: () => _now,
              tickerStream: const Stream<void>.empty(),
              rosaCompleta: rosaCompleta,
            ),
          ),
        ),
      ),
      GoRoute(
        path: kPronosticiPath,
        builder: (context, state) => const Scaffold(body: Text('SCHEDA')),
      ),
      GoRoute(
        path: '/team',
        builder: (context, state) => const Scaffold(body: Text('FORMAZIONE')),
      ),
    ],
  );
  await tester.pumpWidget(
    MaterialApp.router(theme: buildAppTheme(), routerConfig: router),
  );
  await tester.pump();
}

void main() {
  group('giornataAPronostici', () {
    test('torneo e ci si giocano a pronostici, campionato no', () {
      // Specchio di `TIPI_TORNEO` in gestfyp/functions/phases/calcolo.js.
      expect(giornataAPronostici(TipoGiornata.torneo), isTrue);
      expect(giornataAPronostici(TipoGiornata.ci), isTrue);
      expect(giornataAPronostici(TipoGiornata.campionato), isFalse);
      expect(giornataAPronostici(TipoGiornata.giovanile), isFalse);
    });
  });

  group('FinestraSchieramento — quale contratto si applica', () {
    test('giornata torneo: pronostici aperti, formazione no', () {
      final f = _finestra(TipoGiornata.torneo);
      expect(f.aperta, isTrue, reason: 'la finestra temporale è la stessa');
      expect(f.aPronostici, isTrue);
      expect(f.pronosticiAperti, isTrue);
      expect(f.formazioneAperta, isFalse);
    });

    test('giornata di campionato: formazione aperta, pronostici no', () {
      final f = _finestra(TipoGiornata.campionato);
      expect(f.aPronostici, isFalse);
      expect(f.formazioneAperta, isTrue);
      expect(f.pronosticiAperti, isFalse);
    });

    test('finestra chiusa: nessuno dei due è modificabile', () {
      for (final tipo in [TipoGiornata.torneo, TipoGiornata.campionato]) {
        final f = _finestra(tipo, aperta: false);
        expect(f.formazioneAperta, isFalse, reason: tipo.name);
        expect(f.pronosticiAperti, isFalse, reason: tipo.name);
      }
    });

    test('senza giornata bersaglio non si presume nessun contratto', () {
      const f = FinestraSchieramento(
        aperta: false,
        motivo: MotivoFinestraSchieramento.indisponibile,
      );
      expect(f.aPronostici, isFalse);
    });

    test('la deadline è la stessa per i due tipi: non si ricalcola', () {
      // CF-001 §2: la deadline esplicita del dataset è la fonte runtime.
      final campionato = finestraSchieramento([
        _giornata(TipoGiornata.campionato),
      ], _now);
      final torneo = finestraSchieramento([
        _giornata(TipoGiornata.torneo),
      ], _now);
      expect(torneo.termine, campionato.termine);
      expect(torneo.termine, _giornata(TipoGiornata.torneo).deadline);
    });

    test('il messaggio di chiusura parla di pronostici, non di formazione', () {
      final torneo = _finestra(TipoGiornata.torneo, aperta: false);
      final campionato = _finestra(TipoGiornata.campionato, aperta: false);
      expect(torneo.messaggio, contains('pronostici'));
      expect(torneo.messaggio, isNot(contains('formazione')));
      expect(campionato.messaggio, kLineupWaitingCalcMessage);
    });
  });

  group('Home — la card della prossima giornata', () {
    testWidgets('giornata TORNEO: il comando è «Compila i pronostici»', (
      tester,
    ) async {
      await _mostraCard(tester, _finestra(TipoGiornata.torneo));

      expect(find.text('Compila i pronostici'), findsOneWidget);
      expect(find.text('Schiera formazione'), findsNothing);
      expect(find.textContaining('Chiusura pronostici'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('next-matchday-open-pronostici')),
      );
      await tester.pumpAndSettle();
      expect(find.text('SCHEDA'), findsOneWidget);
      expect(find.text('FORMAZIONE'), findsNothing);
    });

    testWidgets('giornata torneo CHIUSA: si vedono i propri pronostici, non '
        'la formazione', (tester) async {
      await _mostraCard(tester, _finestra(TipoGiornata.torneo, aperta: false));
      expect(find.text('Vedi i tuoi pronostici'), findsOneWidget);
      expect(find.text('Vedi la tua formazione'), findsNothing);
      // La scheda non e' piu' modificabile, ma resta consultabile: vale
      // l'ultima salvata entro deadline, e chi l'ha compilata deve poterla
      // rivedere invece di finire su una formazione che non ha giocato.
      await tester.tap(
        find.byKey(const ValueKey('next-matchday-open-pronostici')),
      );
      await tester.pumpAndSettle();
      expect(find.text('SCHEDA'), findsOneWidget);
      expect(find.text('FORMAZIONE'), findsNothing);
    });

    testWidgets('chiusura decisa dall organizzazione: pronostici bloccati', (
      tester,
    ) async {
      await _mostraCard(
        tester,
        FinestraSchieramento(
          aperta: false,
          motivo: MotivoFinestraSchieramento.chiusaDaAdmin,
          giornataTarget: _giornata(TipoGiornata.torneo),
          termine: _now.add(const Duration(hours: 5)),
        ),
      );
      expect(find.text('Pronostici bloccati'), findsOneWidget);
      expect(find.text('Formazione bloccata'), findsNothing);
    });

    testWidgets('giornata di CAMPIONATO: nulla cambia', (tester) async {
      await _mostraCard(tester, _finestra(TipoGiornata.campionato));

      expect(find.text('Schiera formazione'), findsOneWidget);
      expect(find.text('Compila i pronostici'), findsNothing);
      // Audit UI del 15/10/2026, intervento 9: la scadenza della formazione
      // si legge «Si blocca sab 17/10 alle 12:00».
      expect(find.textContaining('Si blocca'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('next-matchday-open-pronostici')),
        findsNothing,
      );

      await tester.tap(find.byKey(const ValueKey('next-matchday-open-team')));
      await tester.pumpAndSettle();
      expect(find.text('FORMAZIONE'), findsOneWidget);
      expect(find.text('SCHEDA'), findsNothing);
    });

    testWidgets('giornata TORNEO a rosa incompleta: la scheda resta '
        'raggiungibile', (tester) async {
      // Il vincolo «senza rosa non si schiera» riguarda la formazione:
      // `savePronostici` non chiede la rosa, quindi togliere il pulsante qui
      // lascerebbe senza varco una scheda che si puo' compilare davvero.
      await _mostraCard(
        tester,
        _finestra(TipoGiornata.torneo),
        rosaCompleta: false,
      );

      expect(find.text('Compila i pronostici'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('next-matchday-open-pronostici')),
      );
      await tester.pumpAndSettle();
      expect(find.text('SCHEDA'), findsOneWidget);
    });

    testWidgets('giornata di CAMPIONATO a rosa incompleta: niente invito a '
        'schierare', (tester) async {
      await _mostraCard(
        tester,
        _finestra(TipoGiornata.campionato),
        rosaCompleta: false,
      );

      expect(find.text('Schiera formazione'), findsNothing);
      expect(
        find.byKey(const ValueKey('next-matchday-open-team')),
        findsNothing,
      );
    });
  });

  group('la rotta della scheda', () {
    test('è registrata nel router, di primo livello', () {
      expect(kPronosticiPath, '/pronostici');
      // Guardia di sorgente, come `lessico_vietato_test`: la card della Home
      // porta a questa rotta con `push`, e una rotta tolta per sbaglio
      // darebbe un vicolo cieco che nessun test di widget vedrebbe, perché
      // ognuno monta il proprio router finto.
      final sorgente = File(
        'lib/core/router/app_router.dart',
      ).readAsStringSync();
      expect(sorgente, contains('path: kPronosticiPath'));
      expect(sorgente, contains('PronosticiPage()'));
    });
  });

  group('Squadra — giornata a pronostici', () {
    testWidgets('la scheda Formazione rimanda ai pronostici', (tester) async {
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => Scaffold(
              body: GiornataTorneoView(
                finestra: _finestra(TipoGiornata.torneo),
              ),
            ),
          ),
          GoRoute(
            path: kPronosticiPath,
            builder: (context, state) => const Scaffold(body: Text('SCHEDA')),
          ),
        ],
      );
      await tester.pumpWidget(
        MaterialApp.router(theme: buildAppTheme(), routerConfig: router),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('team-giornata-torneo')),
        findsOneWidget,
      );
      expect(
        find.textContaining('non si schiera la formazione'),
        findsOneWidget,
      );

      await tester.tap(find.text('Vai ai pronostici'));
      await tester.pumpAndSettle();
      expect(find.text('SCHEDA'), findsOneWidget);
    });
  });
}
