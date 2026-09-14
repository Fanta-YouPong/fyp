import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/theme/app_colors.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/core/theme/app_tokens.dart';
import 'package:fyp/core/widgets/command_surface.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/schieramento_window.dart';
import 'package:fyp/features/home/widgets/next_matchday_card.dart';
import 'package:go_router/go_router.dart';

final _now = DateTime(2026, 7, 17, 10);

FantagiornataModel _giornata(StatoGiornata stato) => FantagiornataModel(
  id: 'g8',
  numero: 8,
  stato: stato,
  dataInizio: _now.add(const Duration(days: 3)),
  dataFine: _now.add(const Duration(days: 3, hours: 6)),
);

/// [resto] permette di scegliere quanto manca alla deadline. Serve perché i
/// secondi compaiono solo sotto le 24 ore: un test che vuole osservare un
/// cambiamento al secondo deve stare dentro quella soglia.
FinestraSchieramento _finestra(
  StatoGiornata stato, {
  required bool open,
  Duration resto = const Duration(days: 2, hours: 3, minutes: 4, seconds: 5),
}) => FinestraSchieramento(
  aperta: open,
  motivo: open
      ? MotivoFinestraSchieramento.disponibile
      : MotivoFinestraSchieramento.attesaCalcolo,
  giornataTarget: _giornata(stato),
  termine: open ? _now.add(resto) : _now.subtract(const Duration(minutes: 1)),
);

/// Sotto le 24 ore: i secondi sono visibili.
const _restoBreve = Duration(hours: 3, minutes: 4, seconds: 5);

Future<void> _showCard(
  WidgetTester tester,
  FinestraSchieramento finestra, {
  DateTime Function()? now,
  Stream<void>? tickerStream,
  ValueChanged<FantagiornataModel>? onViewLineup,
  bool rosaCompleta = true,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(
        body: Center(
          child: NextMatchdayCard(
            finestra: finestra,
            now: now ?? () => _now,
            tickerStream: tickerStream ?? const Stream<void>.empty(),
            onViewLineup: onViewLineup,
            rosaCompleta: rosaCompleta,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _showRoutedCard(
  WidgetTester tester,
  FinestraSchieramento finestra,
) async {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        pageBuilder: (context, state) => NoTransitionPage<void>(
          key: state.pageKey,
          child: Scaffold(
            body: Center(
              child: NextMatchdayCard(
                finestra: finestra,
                now: () => _now,
                tickerStream: const Stream<void>.empty(),
              ),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/calendar',
        pageBuilder: (context, state) => NoTransitionPage<void>(
          key: state.pageKey,
          child: const Scaffold(body: Text('calendar-destination')),
        ),
      ),
      GoRoute(
        path: '/team',
        pageBuilder: (context, state) => NoTransitionPage<void>(
          key: state.pageKey,
          child: const Scaffold(body: Text('team-destination')),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    MaterialApp.router(routerConfig: router, theme: buildAppTheme()),
  );
  await tester.pump();
}

ElevatedButton _button(WidgetTester tester, Key key) =>
    tester.widget<ElevatedButton>(find.byKey(key));

void main() {
  testWidgets('giornata programmata a 3 giorni: si schiera subito', (
    tester,
  ) async {
    // Comportamento cambiato il 21/07/2026. Prima questa card diceva
    // "FORMAZIONI NON ANCORA APERTE" e rimandava al calendario: l'utente non
    // poteva fare nulla per giorni, in attesa che un amministratore aprisse
    // la giornata. Ora la deadline e' l'unico vincolo.
    final programmata = _giornata(StatoGiornata.programmata);
    final finestra = finestraSchieramento([programmata], _now);

    await _showRoutedCard(tester, finestra);

    expect(
      find.byKey(const ValueKey('next-matchday-open-team')),
      findsOneWidget,
    );
    expect(find.text('Schiera formazione'), findsOneWidget);
    expect(find.text('FORMAZIONI NON ANCORA APERTE'), findsNothing);
    expect(find.text('VEDI CALENDARIO'), findsNothing);
    expect(
      find.text('La tua formazione è in gioco · risultati in arrivo'),
      findsNothing,
    );
    expect(find.text('GIORNATA IN CORSO'), findsNothing);

    const key = ValueKey('next-matchday-open-team');
    expect(_button(tester, key).onPressed, isNotNull);
    await tester.tap(find.byKey(key));
    await tester.pump();
    expect(find.text('team-destination'), findsOneWidget);
  });

  testWidgets('giornata aperta propone di schierare la formazione', (
    tester,
  ) async {
    await _showRoutedCard(tester, _finestra(StatoGiornata.aperta, open: true));

    const key = ValueKey('next-matchday-open-team');
    expect(find.byKey(key), findsOneWidget);
    expect(find.text('Schiera formazione'), findsOneWidget);
    expect(_button(tester, key).onPressed, isNotNull);

    await tester.tap(find.byKey(key));
    await tester.pump();
    expect(find.text('team-destination'), findsOneWidget);
  });

  testWidgets('giornata chiusa propone la formazione bloccata', (tester) async {
    final finestra = _finestra(StatoGiornata.chiusa, open: false);
    FantagiornataModel? viewedLineup;
    await _showCard(
      tester,
      finestra,
      onViewLineup: (giornata) => viewedLineup = giornata,
    );

    const key = ValueKey('next-matchday-view-lineup');
    expect(find.byKey(key), findsOneWidget);
    expect(find.text('Vedi la tua formazione'), findsOneWidget);
    expect(_button(tester, key).onPressed, isNotNull);

    await tester.tap(find.byKey(key));
    await tester.pump();
    expect(viewedLineup, same(finestra.giornataTarget));
  });

  testWidgets('giornata non ancora aperta: conta verso l\'apertura', (
    tester,
  ) async {
    // Il difetto della beta del 25/07: la card invitava a schierare la
    // giornata 2 due ore prima che le formazioni aprissero, mentre il
    // calendario la mostrava ancora "In programma".
    final apertura = _now.add(const Duration(hours: 2));
    final finestra = FinestraSchieramento(
      aperta: false,
      motivo: MotivoFinestraSchieramento.nonAncoraAperta,
      giornataTarget: _giornata(StatoGiornata.programmata),
      termine: _now.add(const Duration(days: 3)),
      apertura: apertura,
    );

    await _showCard(tester, finestra);

    expect(find.text('SI APRE TRA'), findsOneWidget);
    expect(find.text('IN PROGRAMMA'), findsOneWidget);
    expect(find.text('Formazione bloccata'), findsNothing);
    // Nessun invito a schierare: la finestra e' chiusa.
    expect(find.byKey(const ValueKey('next-matchday-open-team')), findsNothing);
    expect(find.text('Vedi la tua formazione'), findsOneWidget);
    // Il countdown e' quello verso l'apertura (2 ore), non verso la deadline.
    expect(find.text('02'), findsOneWidget);
    expect(find.textContaining('si aprono'), findsOneWidget);
  });

  testWidgets('senza giornata mostra lo stato vuoto collegato al calendario', (
    tester,
  ) async {
    await _showRoutedCard(tester, const FinestraSchieramento(aperta: true));

    expect(
      find.text('Calendario in arrivo. Tocca per vedere le giornate.'),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('next-matchday-calendar')),
      findsOneWidget,
    );
    expect(find.byType(ElevatedButton), findsNothing);

    await tester.tap(find.byKey(const ValueKey('next-matchday-calendar')));
    await tester.pump();
    expect(find.text('calendar-destination'), findsOneWidget);
  });

  testWidgets('il countdown cambia soltanto dopo un tick controllato', (
    tester,
  ) async {
    var currentTime = _now;
    final ticks = StreamController<void>(sync: true);
    addTearDown(ticks.close);

    await _showCard(
      tester,
      // Sotto le 24 ore: senza, i secondi non ci sarebbero e non si potrebbe
      // osservare un cambiamento al secondo.
      _finestra(StatoGiornata.aperta, open: true, resto: _restoBreve),
      now: () => currentTime,
      tickerStream: ticks.stream,
    );

    expect(find.text('03'), findsOneWidget);
    expect(find.text('04'), findsOneWidget);
    expect(find.text('05'), findsOneWidget);

    currentTime = _now.add(const Duration(hours: 1, minutes: 1, seconds: 1));
    expect(find.text('03'), findsOneWidget);
    expect(find.text('04'), findsOneWidget);
    expect(find.text('05'), findsOneWidget);

    ticks.add(null);
    await tester.pump();

    expect(find.text('02'), findsOneWidget);
    expect(find.text('03'), findsOneWidget);
    expect(find.text('04'), findsOneWidget);
    expect(find.text('05'), findsNothing);
  });

  testWidgets('i secondi compaiono solo sotto le 24 ore', (tester) async {
    // Con giorni davanti, una cifra che cambia ogni secondo non aiuta a
    // decidere nulla: l'occhio la insegue e fa sembrare urgente ciò che non
    // lo è.
    await _showCard(
      tester,
      _finestra(StatoGiornata.aperta, open: true),
      now: () => _now,
    );
    expect(find.text('SEC'), findsNothing);
    expect(find.text('GIORNI'), findsOneWidget);

    await _showCard(
      tester,
      _finestra(StatoGiornata.aperta, open: true, resto: _restoBreve),
      now: () => _now,
    );
    expect(find.text('SEC'), findsOneWidget);
    expect(find.text('GIORNI'), findsNothing);
  });

  testWidgets('a 24 ore esatte i secondi sono ancora nascosti', (tester) async {
    // La soglia è chiusa a sinistra: a 24:00:00 mancano ancora giorni interi.
    await _showCard(
      tester,
      _finestra(
        StatoGiornata.aperta,
        open: true,
        resto: const Duration(hours: 24),
      ),
      now: () => _now,
    );
    expect(find.text('SEC'), findsNothing);

    await _showCard(
      tester,
      _finestra(
        StatoGiornata.aperta,
        open: true,
        resto: const Duration(hours: 23, minutes: 59, seconds: 59),
      ),
      now: () => _now,
    );
    expect(find.text('SEC'), findsOneWidget);
  });

  testWidgets(
    'alla deadline rimuove lo schieramento anche con finestra stale',
    (tester) async {
      var currentTime = _now;
      final ticks = StreamController<void>(sync: true);
      addTearDown(ticks.close);
      final finestra = _finestra(StatoGiornata.aperta, open: true);

      await _showCard(
        tester,
        finestra,
        now: () => currentTime,
        tickerStream: ticks.stream,
      );
      expect(
        find.byKey(const ValueKey('next-matchday-open-team')),
        findsOneWidget,
      );

      currentTime = finestra.termine!;
      ticks.add(null);
      await tester.pump();

      expect(
        find.byKey(const ValueKey('next-matchday-open-team')),
        findsNothing,
      );
      expect(find.text('Schiera formazione'), findsNothing);
      expect(
        find.byKey(const ValueKey('next-matchday-view-lineup')),
        findsOneWidget,
      );
      // La finestra ricevuta e' stale (diceva "aperta"): la card se ne
      // accorge dal proprio orologio e mostra l'attesa del calcolo.
      expect(find.text('Punteggi in calcolo'), findsOneWidget);
    },
  );

  testWidgets('al repump ascolta il nuovo ticker e ignora quello precedente', (
    tester,
  ) async {
    var currentTime = _now;
    final oldTicks = StreamController<void>.broadcast(sync: true);
    final newTicks = StreamController<void>.broadcast(sync: true);
    addTearDown(oldTicks.close);
    addTearDown(newTicks.close);
    final finestra = _finestra(
      StatoGiornata.aperta,
      open: true,
      resto: _restoBreve,
    );

    await _showCard(
      tester,
      finestra,
      now: () => currentTime,
      tickerStream: oldTicks.stream,
    );
    expect(find.text('05'), findsOneWidget);

    await _showCard(
      tester,
      finestra,
      now: () => currentTime,
      tickerStream: newTicks.stream,
    );
    currentTime = _now.add(const Duration(seconds: 1));

    oldTicks.add(null);
    await tester.pump();
    expect(find.text('05'), findsOneWidget);
    expect(find.text('04'), findsOneWidget);

    newTicks.add(null);
    await tester.pump();
    expect(find.text('05'), findsNothing);
    expect(find.text('04'), findsNWidgets(2));
  });

  for (final size in const [Size(320, 568), Size(1280, 800)]) {
    testWidgets(
      'countdown resta leggibile nel viewport ${size.width.toInt()}',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final states = <FinestraSchieramento>[
          _finestra(StatoGiornata.programmata, open: true),
          _finestra(StatoGiornata.aperta, open: true),
          _finestra(StatoGiornata.chiusa, open: false),
          const FinestraSchieramento(aperta: true),
        ];
        for (final finestra in states) {
          await _showCard(tester, finestra);
          expect(
            tester.takeException(),
            isNull,
            reason: 'stato ${finestra.giornataTarget?.stato.name ?? 'no-data'}',
          );
        }
        await _showCard(tester, _finestra(StatoGiornata.aperta, open: true));

        final cta = find.byKey(const ValueKey('next-matchday-open-team'));
        final countdown = find.ancestor(
          of: find.text('GIORNI'),
          matching: find.byType(LayoutBuilder),
        );
        // La card di comando e' la SUPERFICIE DI COMANDO condivisa, non un
        // Container qualsiasi tinto di navy: cercarla per decorazione
        // significava riscrivere qui la regola dell'unico blocco scuro.
        final decoratedCard = find.ancestor(
          of: cta,
          matching: find.byType(CommandSurface),
        );
        expect(cta, findsOneWidget);
        expect(countdown, findsOneWidget);
        expect(decoratedCard, findsOneWidget);

        // Superficie NAVY PIATTA: niente gradiente, niente ombra.
        final navy = tester.widget<Ink>(
          find.descendant(of: decoratedCard, matching: find.byType(Ink)).first,
        );
        final deco = navy.decoration! as BoxDecoration;
        expect(deco.color, AppColors.brandDark);
        expect(deco.gradient, isNull);
        expect(deco.boxShadow, anyOf(isNull, isEmpty));
        expect(find.byType(FittedBox), findsNothing);
        expect(
          find.descendant(of: countdown, matching: find.byType(Transform)),
          findsNothing,
        );
        // Il bottone non attraversa un viewport desktop: la card e' vincolata
        // alla larghezza di contenuto `medium` e il padding della superficie
        // di comando e' quello di pagina (18, come nel design approvato: era
        // `AppSpacing.xl`, cioe' 24 senza una fonte).
        expect(
          tester.getSize(cta).width,
          lessThanOrEqualTo(
            AppLayout.contentMaxWidthMedium - 2 * AppLayout.pagePadding,
          ),
        );
        expect(tester.getSize(decoratedCard).height, lessThanOrEqualTo(360));
        expect(tester.takeException(), isNull);
      },
    );
  }

  group('rosa incompleta: il comando non compete col promemoria', () {
    testWidgets('niente invito a schierare, ma il countdown resta', (
      tester,
    ) async {
      // Senza rosa non si schiera: /team mostrerebbe _RosterIncompletoView e
      // rimanderebbe al Mercato. Un secondo invito primario qui annullerebbe
      // quello vero, che sta nel promemoria della Home.
      await _showCard(
        tester,
        _finestra(StatoGiornata.programmata, open: true),
        rosaCompleta: false,
      );

      expect(find.text('Schiera formazione'), findsNothing);
      expect(
        find.byKey(const ValueKey('next-matchday-open-team')),
        findsNothing,
      );
      // L'informazione resta: la giornata e quanto manca.
      expect(find.textContaining('8'), findsWidgets);
      expect(find.byType(CommandSurface), findsOneWidget);
    });

    testWidgets("a rosa completa l'invito torna", (tester) async {
      await _showCard(tester, _finestra(StatoGiornata.programmata, open: true));

      expect(find.text('Schiera formazione'), findsOneWidget);
    });

    testWidgets('a finestra chiusa resta «Vedi la tua formazione»', (
      tester,
    ) async {
      // Non e' un invito ad agire: e' una consultazione, e non compete.
      await _showCard(
        tester,
        _finestra(StatoGiornata.calcolata, open: false),
        rosaCompleta: false,
      );

      expect(find.text('Vedi la tua formazione'), findsOneWidget);
    });
  });
}
