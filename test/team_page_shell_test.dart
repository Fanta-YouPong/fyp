import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/widgets/skeletons.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/features/team/bloc/lineup_state.dart';
import 'package:fyp/features/team/models/lineup_draft.dart';
import 'package:fyp/features/team/team_page.dart';
import 'package:fyp/features/team/widgets/formation_content_selector.dart';
import 'package:fyp/features/team/widgets/team_section_switch.dart';

void main() {
  test('saved lineup selects Formation and absent lineup selects Roster', () {
    expect(initialTeamSection(hasSavedLineup: true), TeamSection.formation);
    expect(initialTeamSection(hasSavedLineup: false), TeamSection.roster);
  });

  test('an explicit section is preserved across later lineup emissions', () {
    expect(
      resolveTeamSection(selected: TeamSection.roster, hasSavedLineup: true),
      TeamSection.roster,
    );
  });

  testWidgets('section switch exposes Formation and Roster at all times', (
    tester,
  ) async {
    var selected = TeamSection.roster;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => TeamSectionSwitch(
            selected: selected,
            onSelected: (value) => setState(() => selected = value),
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('team-section-switch')), findsOneWidget);
    expect(find.text('Formazione'), findsOneWidget);
    expect(find.text('Rosa'), findsOneWidget);

    final formationSemantics = tester.getSemantics(
      find.byKey(const Key('team-section-formation')),
    );
    final rosterSemantics = tester.getSemantics(
      find.byKey(const Key('team-section-roster')),
    );
    expect(formationSemantics.flagsCollection.isButton, isTrue);
    expect(formationSemantics.flagsCollection.isSelected, Tristate.isFalse);
    expect(rosterSemantics.flagsCollection.isButton, isTrue);
    expect(rosterSemantics.flagsCollection.isSelected, Tristate.isTrue);

    await tester.tap(find.byKey(const Key('team-section-formation')));
    await tester.pump();
    expect(selected, TeamSection.formation);
  });

  testWidgets('formation selector defaults to current and lists newest first', (
    tester,
  ) async {
    final giornate = [
      const FantagiornataModel(
        id: 'g01',
        numero: 1,
        stato: StatoGiornata.calcolata,
      ),
      const FantagiornataModel(
        id: 'g03',
        numero: 3,
        stato: StatoGiornata.calcolata,
      ),
      const FantagiornataModel(
        id: 'g02',
        numero: 2,
        stato: StatoGiornata.calcolata,
      ),
    ];
    FormationContent selected = const CurrentFormationContent();

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: FormationContentSelector(
              selected: selected,
              giornate: giornate,
              onSelected: (value) => setState(() => selected = value),
            ),
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('formation-content-selector')), findsOneWidget);
    expect(find.text('Formazione corrente'), findsOneWidget);

    await tester.tap(find.byKey(const Key('formation-content-selector')));
    await tester.pumpAndSettle();
    final g3 = tester.getTopLeft(find.text('Giornata 3').last).dy;
    final g2 = tester.getTopLeft(find.text('Giornata 2').last).dy;
    final g1 = tester.getTopLeft(find.text('Giornata 1').last).dy;
    expect(g3, lessThan(g2));
    expect(g2, lessThan(g1));

    await tester.tap(find.text('Giornata 2').last);
    await tester.pumpAndSettle();
    expect(selected, const MatchdayFormationContent('g02'));
  });

  group('TeamPageShell', () {
    Widget shell({
      required LineupState state,
      required Future<List<FantagiornataModel>> Function() loadGiornate,
      String? initialGiornataId,
      bool editorMode = false,
      VoidCallback? onRetryLineup,
      Widget Function(BuildContext, String, List<FantagiornataModel>)?
      historicalBuilder,
    }) {
      return MaterialApp(
        home: Scaffold(
          body: TeamPageShell(
            lineupState: state,
            editorMode: editorMode,
            initialGiornataId: initialGiornataId,
            loadGiornate: loadGiornate,
            onRetryLineup: onRetryLineup ?? () {},
            currentFormationBuilder: (_, active) => Text(
              'Corrente ${active.draft.titolari.map((p) => p.nome).join(',')}'
              '|${active.draft.panchina.map((p) => p.nome).join(',')}',
            ),
            rosterBuilder: (_, active) =>
                Text('Rosa ${active.draft.roster.length}'),
            historicalFormationBuilder:
                historicalBuilder ?? (_, gid, __) => Text('Storico $gid'),
          ),
        ),
      );
    }

    testWidgets('keeps switch visible for lineup loading and error', (
      tester,
    ) async {
      await tester.pumpWidget(
        shell(state: const LineupLoading(), loadGiornate: () async => const []),
      );
      expect(find.byKey(const Key('team-section-switch')), findsOneWidget);
      // Scheletro, non spinner: la rosa e' un elenco, e mostrarne la forma
      // tiene ferma la pagina invece di sostituirla con un cerchio.
      expect(find.byType(SkeletonList), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(
        tester
            .getSemantics(find.byKey(const Key('team-section-formation')))
            .flagsCollection
            .isEnabled,
        Tristate.isFalse,
      );

      var retried = false;
      await tester.pumpWidget(
        shell(
          state: const LineupError('boom'),
          loadGiornate: () async => const [],
          onRetryLineup: () => retried = true,
        ),
      );
      expect(find.byKey(const Key('team-section-switch')), findsOneWidget);
      expect(
        find.text('Impossibile caricare la squadra. Riprova.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Riprova'));
      expect(retried, isTrue);
    });

    testWidgets('loading taps cannot override saved-lineup initial Formation', (
      tester,
    ) async {
      LineupState state = const LineupLoading();
      late StateSetter setHarnessState;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            setHarnessState = setState;
            return shell(state: state, loadGiornate: () async => const []);
          },
        ),
      );

      await tester.tap(find.byKey(const Key('team-section-formation')));
      setHarnessState(() {
        state = LineupActive(draft: LineupDraft(titolari: [_player('saved')]));
      });
      await tester.pumpAndSettle();

      // Il selettore non esiste piu': si verifica che sia resa la
      // formazione corrente, non che ne compaia l'etichetta.
      expect(find.textContaining('Corrente '), findsOneWidget);
    });

    testWidgets('loading taps cannot override absent-lineup initial Roster', (
      tester,
    ) async {
      LineupState state = const LineupLoading();
      late StateSetter setHarnessState;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            setHarnessState = setState;
            return shell(state: state, loadGiornate: () async => const []);
          },
        ),
      );

      await tester.tap(find.byKey(const Key('team-section-formation')));
      setHarnessState(() => state = const LineupActive(draft: LineupDraft()));
      await tester.pump();

      expect(find.text('Rosa 0'), findsOneWidget);
      expect(find.text('Formazione corrente'), findsNothing);
    });

    testWidgets('lineup error hides technical detail behind friendly copy', (
      tester,
    ) async {
      await tester.pumpWidget(
        shell(
          state: const LineupError(
            '[cloud_firestore/permission-denied] FirebaseException: boom',
          ),
          loadGiornate: () async => const [],
        ),
      );

      expect(
        find.text('Impossibile caricare la squadra. Riprova.'),
        findsOneWidget,
      );
      expect(find.textContaining('FirebaseException'), findsNothing);
      expect(find.textContaining('permission-denied'), findsNothing);
      expect(find.text('Riprova'), findsOneWidget);
    });

    testWidgets('latches initial section across successive active states', (
      tester,
    ) async {
      var state = const LineupActive(draft: LineupDraft());
      var loads = 0;
      Future<List<FantagiornataModel>> loader() async {
        loads++;
        return const [];
      }

      late StateSetter setHarnessState;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            setHarnessState = setState;
            return shell(state: state, loadGiornate: loader);
          },
        ),
      );
      await tester.pump();
      expect(find.text('Rosa 0'), findsOneWidget);
      expect(loads, 0);

      setHarnessState(() {
        state = LineupActive(draft: LineupDraft(titolari: [_player('saved')]));
      });
      await tester.pump();
      expect(find.text('Rosa 0'), findsOneWidget);
      expect(find.text('Formazione corrente'), findsNothing);
      expect(loads, 0);

      await tester.tap(find.byKey(const Key('team-section-formation')));
      await tester.pumpAndSettle();
      expect(loads, 1);

      setHarnessState(() {
        state = LineupActive(draft: LineupDraft(titolari: [_player('newer')]));
      });
      await tester.pump();
      expect(loads, 1);
    });

    testWidgets('editor mode hides section switch', (tester) async {
      await tester.pumpWidget(
        shell(
          state: LineupActive(draft: LineupDraft(titolari: [_player('saved')])),
          editorMode: true,
          loadGiornate: () async => const [],
        ),
      );
      expect(find.byKey(const Key('team-section-switch')), findsNothing);
    });

    testWidgets('calculated-day error is retryable and recovers', (
      tester,
    ) async {
      var loads = 0;
      Future<List<FantagiornataModel>> loader() async {
        loads++;
        if (loads == 1) throw Exception('offline');
        return const [
          FantagiornataModel(
            id: 'g02',
            numero: 2,
            stato: StatoGiornata.calcolata,
          ),
        ];
      }

      await tester.pumpWidget(
        shell(
          state: LineupActive(draft: LineupDraft(titolari: [_player('saved')])),
          loadGiornate: loader,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('team-section-switch')), findsOneWidget);
      expect(find.text('Impossibile caricare le giornate.'), findsOneWidget);

      await tester.tap(find.text('Riprova'));
      await tester.pumpAndSettle();
      expect(loads, 2);
      expect(find.textContaining('Corrente '), findsOneWidget);
    });

    testWidgets(
      'historical selection renders once and current omits reserves',
      (tester) async {
        final reserve = _player('reserve');
        // La formazione corrente non elenca le riserve.
        await tester.pumpWidget(
          shell(
            state: LineupActive(
              draft: LineupDraft(
                roster: [_player('starter'), reserve],
                titolari: [_player('starter')],
              ),
            ),
            loadGiornate: () async => const [
              FantagiornataModel(
                id: 'g02',
                numero: 2,
                stato: StatoGiornata.calcolata,
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Preserve'), findsNothing);
        expect(find.textContaining('Corrente '), findsOneWidget);

        // La giornata storica non si sceglie piu' da un menu nella sezione:
        // ci si arriva dal collegamento della Home, che entra qui con la
        // giornata gia' decisa. Resa una volta sola, senza selettore.
        await tester.pumpWidget(
          shell(
            state: LineupActive(
              draft: LineupDraft(
                roster: [_player('starter'), reserve],
                titolari: [_player('starter')],
              ),
            ),
            initialGiornataId: 'g02',
            loadGiornate: () async => const [
              FantagiornataModel(
                id: 'g02',
                numero: 2,
                stato: StatoGiornata.calcolata,
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Storico g02'), findsOneWidget);
        expect(
          find.byKey(const Key('formation-content-selector')),
          findsNothing,
        );
      },
    );

    testWidgets('valid deep link opens its exact calculated matchday', (
      tester,
    ) async {
      await tester.pumpWidget(
        shell(
          state: const LineupActive(draft: LineupDraft()),
          initialGiornataId: 'g03',
          loadGiornate: () async => const [
            FantagiornataModel(
              id: 'g02',
              numero: 2,
              stato: StatoGiornata.calcolata,
            ),
            FantagiornataModel(
              id: 'g03',
              numero: 3,
              stato: StatoGiornata.calcolata,
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Storico g03'), findsOneWidget);
      // 'Giornata 3' era l'etichetta del selettore, che non c'e' piu':
      // il deep link porta direttamente alla giornata giusta.
      expect(find.byKey(const Key('formation-content-selector')), findsNothing);
    });

    testWidgets(
      'invalid deep link falls back to current Formation when empty',
      (tester) async {
        await tester.pumpWidget(
          shell(
            state: const LineupActive(draft: LineupDraft()),
            initialGiornataId: 'missing',
            loadGiornate: () async => const [
              FantagiornataModel(
                id: 'g03',
                numero: 3,
                stato: StatoGiornata.calcolata,
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Corrente |'), findsOneWidget);
        expect(find.textContaining('Storico'), findsNothing);
      },
    );

    testWidgets('non-calculated deep link falls back to current Formation', (
      tester,
    ) async {
      await tester.pumpWidget(
        shell(
          state: LineupActive(draft: LineupDraft(titolari: [_player('saved')])),
          initialGiornataId: 'g04',
          loadGiornate: () async => const [
            FantagiornataModel(
              id: 'g04',
              numero: 4,
              stato: StatoGiornata.programmata,
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Corrente Psaved|'), findsOneWidget);
      expect(find.textContaining('Storico'), findsNothing);
    });

    testWidgets('delayed deep link does not override a manual section choice', (
      tester,
    ) async {
      final giornate = Completer<List<FantagiornataModel>>();
      await tester.pumpWidget(
        shell(
          state: LineupActive(draft: LineupDraft(titolari: [_player('saved')])),
          initialGiornataId: 'g03',
          loadGiornate: () => giornate.future,
        ),
      );

      await tester.tap(find.byKey(const Key('team-section-roster')));
      await tester.pump();
      expect(find.text('Rosa 0'), findsOneWidget);
      await tester.tap(find.byKey(const Key('team-section-formation')));
      await tester.pump();

      giornate.complete(const [
        FantagiornataModel(
          id: 'g03',
          numero: 3,
          stato: StatoGiornata.calcolata,
        ),
      ]);
      await tester.pumpAndSettle();

      expect(find.text('Corrente Psaved|'), findsOneWidget);
      expect(find.text('Storico g03'), findsNothing);
    });
  });
}

PlayerModel _player(String id) => PlayerModel(
  id: id,
  nome: 'P$id',
  categoria: 1,
  rank: 1,
  prezzo: 1,
  punteggioMedio: 6,
  sesso: 'M',
  dataNascita: DateTime(2000),
  avatarUrl: '',
);
