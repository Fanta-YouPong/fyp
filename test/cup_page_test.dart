import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/features/cups/cup_page.dart';
import 'package:fyp/features/cups/cup_result.dart'
    show CupUpdating, cupPageSize;
import 'package:fyp/features/cups/cup_standings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const rows = [
    CupEntry('a', 'Spin', 'alice', 80, 1),
    CupEntry('b', 'Top', 'bob', 80, 1),
    CupEntry('c', 'Pong', 'carlo', 78, 2),
  ];

  testWidgets('la classifica scarta le pagine di una revisione superata', (
    tester,
  ) async {
    final first = List.generate(
      cupPageSize,
      (i) => CupEntry('s$i', 'Squadra $i', '', 100 - i.toDouble(), i + 1),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: CupStandingsPage(
          result: const CupResult(false, 3, 5, [], [], 'b'),
          load: (after) async {
            if (after == null) return first;
            expect(after.id, 's49');
            throw const CupUpdating();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Squadra 0'), findsOneWidget);
    final list = find.byType(Scrollable);
    final more = find.text('Carica altre squadre');
    await tester.scrollUntilVisible(more, 500, scrollable: list);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.text('Squadra 0'), findsNothing);
    expect(find.textContaining('Risultati aggiornati'), findsOneWidget);
  });

  testWidgets('una rettifica invalida le righe anche durante una lettura', (
    tester,
  ) async {
    final revision = StreamController<bool>();
    final pending = Completer<List<CupEntry>>();
    addTearDown(revision.close);
    await tester.pumpWidget(
      MaterialApp(
        home: CupStandingsPage(
          result: const CupResult(false, 3, 5, [], [], 'b'),
          load: (_) => pending.future,
          isCurrent: revision.stream,
        ),
      ),
    );
    revision.add(false);
    await tester.pump();
    pending.complete(rows);
    await tester.pumpAndSettle();
    expect(find.text('Spin'), findsNothing);
    expect(find.textContaining('Risultati aggiornati'), findsOneWidget);
  });

  testWidgets('aggiornamenti durante una lettura usano una sola coda', (
    tester,
  ) async {
    final changes = StreamController<void>();
    addTearDown(changes.close);
    final reads = <Completer<CupResult>>[];
    await tester.pumpWidget(
      MaterialApp(
        home: CupPage(
          changes: changes.stream,
          load: () {
            final read = Completer<CupResult>();
            reads.add(read);
            return read.future;
          },
        ),
      ),
    );
    changes.add(null);
    changes.add(null);
    await tester.pump();
    expect(reads, hasLength(1));
    reads.first.complete(const CupResult(false, 3, 5, [], rows, 'b'));
    await tester.pump();
    expect(reads, hasLength(2));
    reads.last.complete(const CupResult(false, 4, 5, [], rows, 'b'));
    await tester.pumpAndSettle();
    expect(find.text('4 di 5 giornate pubblicate'), findsOneWidget);
  });

  testWidgets('la pagina aperta recepisce la pubblicazione ufficiale', (
    tester,
  ) async {
    final changes = StreamController<void>();
    addTearDown(changes.close);
    var current = const CupResult(false, 4, 5, [], rows, 'b');
    await tester.pumpWidget(
      MaterialApp(
        home: CupPage(changes: changes.stream, load: () async => current),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Coppa in corso'), findsOneWidget);
    current = const CupResult(true, 5, 5, ['a', 'b'], rows, 'b');
    changes.add(null);
    await tester.pumpAndSettle();
    expect(find.text('Coppa conclusa'), findsOneWidget);
  });

  testWidgets('la sequenza si può saltare su uno schermo stretto', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.binding.setSurfaceSize(const Size(320, 690));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: CupPage(
          load: () async => const CupResult(true, 5, 5, ['a', 'b'], rows, 'b'),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('Rivedi la premiazione'), findsNothing);
    await tester.ensureVisible(find.text('Salta'));
    await tester.tap(find.text('Salta'));
    await tester.pumpAndSettle();
    expect(find.text('Salta'), findsNothing);
    expect(find.text('Coppa d’Inverno'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a coppa aperta il podio resta nascosto', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CupPage(
          load: () async => const CupResult(false, 3, 5, [], rows, 'b'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Coppa in corso'), findsOneWidget);
    expect(find.text('Spin'), findsNothing);
  });

  testWidgets('movimento ridotto e vincitori ex aequo', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: CupPage(
          load: () async => const CupResult(true, 5, 5, ['a', 'b'], rows, 'b'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hai vinto a pari merito!'), findsOneWidget);
    expect(find.text('Spin'), findsOneWidget);
    expect(find.text('Top'), findsOneWidget);
    await tester.ensureVisible(find.text('Classifica completa'));
    await tester.tap(find.text('Classifica completa'));
    await tester.pumpAndSettle();
    expect(find.text('Classifica completa'), findsOneWidget);
    expect(find.text('Pong'), findsOneWidget);
  });

  testWidgets('una chiusura incoerente non proclama vincitori', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CupPage(
          load: () async => const CupResult(true, 5, 5, ['a'], rows, 'b'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Premiazione in verifica'), findsOneWidget);
    expect(find.text('Spin'), findsNothing);
  });
  for (final width in [320.0, 430.0, 768.0, 1440.0]) {
    testWidgets('posizione fuori podio e testo 200% a ${width.toInt()} px', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 850));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: const TextScaler.linear(2),
            ),
            child: child!,
          ),
          home: CupPage(
            load: () async => const CupResult(
              true,
              5,
              5,
              ['a', 'b'],
              [
                ...rows,
                CupEntry(
                  'me',
                  'Tennistavolo Fanta Squadra',
                  'fantagiocatore',
                  63.5,
                  12,
                ),
              ],
              'me',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('La tua posizione'), findsOneWidget);
      expect(find.text('12° · 63,5 pt'), findsOneWidget);
      expect(find.text('Tennistavolo Fanta Squadra'), findsNothing);
      expect(find.textContaining('Rivedi'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
