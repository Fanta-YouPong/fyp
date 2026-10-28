import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/core/utils/date_format_it.dart';
import 'package:fyp/features/leaderboard/leaderboard_page.dart';
import 'package:fyp/features/leaderboard/services/leaderboard_service.dart';

/// Audit UI del 15/10/2026, intervento 7: la propria riga resta fissata in
/// basso finché non la si raggiunge scorrendo, un tocco porta lì, e il filtro
/// di giornata scrive la data per esteso invece di «10/10».
const _mio = 'u11';

Future<FakeFirebaseFirestore> _db({int squadre = 64, int mioRank = 11}) async {
  final db = FakeFirebaseFirestore();
  await db.collection('fantagiornate').doc('g1').set({
    'numero': 1,
    'stato': 'calcolata',
    'dataInizio': Timestamp.fromDate(DateTime(2026, 10, 10, 15)),
  });
  final entries = db
      .collection('classifiche')
      .doc('generale')
      .collection('entries');
  for (var i = 1; i <= squadre; i++) {
    final uid = i == mioRank ? _mio : 'u$i-altro';
    await entries.doc(uid).set({
      'rank': i,
      'punti': 200 - i,
      'username': 'Allenatore $i',
      'teamName': i == mioRank ? 'Smash Club' : 'Squadra $i',
    });
  }
  return db;
}

Future<void> _monta(
  WidgetTester tester,
  FakeFirebaseFirestore db, {
  double scala = 1.0,
  bool reduced = false,
}) async {
  tester.view.physicalSize = const Size(1170, 2532); // 390×844 a 3x
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = scala;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
        child: child!,
      ),
      home: LeaderboardPage(
        service: LeaderboardService(firestore: db),
        currentUserId: _mio,
      ),
    ),
  );
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

final _fissata = find.byKey(const ValueKey('classifica-riga-fissata'));

void main() {
  testWidgets('reduced motion reaches own row without a scroll animation', (
    tester,
  ) async {
    await _monta(tester, await _db(), reduced: true);
    await tester.tap(
      find.descendant(of: _fissata, matching: find.text('Smash Club')),
    );
    await tester.pump();
    await tester.pump();
    final list = tester.widget<ListView>(
      find.byKey(const ValueKey('classifica-elenco')),
    );
    expect(list.controller!.position.isScrollingNotifier.value, isFalse);
    expect(_fissata, findsNothing);
  });

  test('la data del filtro si scrive per esteso', () {
    expect(formatGiornoMeseIt(DateTime(2026, 10, 10)), 'sab 10 ott');
    expect(formatGiornoMeseIt(DateTime(2026, 1, 5)), 'lun 5 gen');
  });

  for (final scala in const [1.0, 2.0]) {
    group('a 390 px e testo ${scala}x', () {
      testWidgets('il filtro di giornata dice «Giornata 1 · sab 10 ott»', (
        tester,
      ) async {
        await _monta(tester, await _db(), scala: scala);
        expect(find.text('Giornata 1 · sab 10 ott'), findsOneWidget);
        expect(find.textContaining('10/10'), findsNothing);
        // La fascia dei filtri cresce con le chip: al 200% non le taglia.
        final fascia = tester.getRect(
          find.byKey(const ValueKey('classifica-filtri')),
        );
        final chip = tester.getRect(find.text('Generale'));
        expect(chip.top, greaterThanOrEqualTo(fascia.top));
        expect(chip.bottom, lessThanOrEqualTo(fascia.bottom));
        expect(tester.takeException(), isNull);
      });

      testWidgets('la propria riga è fissata in basso finché non si vede', (
        tester,
      ) async {
        // All'11° posto su 64 la riga vera è sotto la piega anche al 100%.
        await _monta(tester, await _db(), scala: scala);
        expect(_fissata, findsOneWidget);
        expect(
          find.descendant(of: _fissata, matching: find.text('Smash Club')),
          findsOneWidget,
        );
        expect(
          find.text('La tua posizione · tocca per raggiungerla'),
          findsOneWidget,
        );
        final fondo = tester.getRect(_fissata);
        expect(fondo.bottom, lessThanOrEqualTo(844));
        expect(tester.takeException(), isNull);
      });

      testWidgets('un tocco porta alla riga vera e la copia sparisce', (
        tester,
      ) async {
        await _monta(tester, await _db(), scala: scala);
        await tester.tap(
          find.descendant(of: _fissata, matching: find.text('Smash Club')),
        );
        await tester.pumpAndSettle();

        expect(_fissata, findsNothing);
        final vera = find.descendant(
          of: find.byKey(const ValueKey('classifica-elenco')),
          matching: find.text('Smash Club'),
        );
        expect(vera.hitTestable(), findsOneWidget);
      });

      testWidgets('scorrendo fino alla propria riga la copia sparisce, e '
          'torna quando la si supera', (tester) async {
        await _monta(tester, await _db(), scala: scala);
        final elenco = find.byKey(const ValueKey('classifica-elenco'));
        final vera = find.descendant(
          of: elenco,
          matching: find.text('Smash Club'),
        );
        for (var i = 0; i < 80 && _fissata.evaluate().isNotEmpty; i++) {
          await tester.drag(elenco, const Offset(0, -40));
          await tester.pump();
        }
        expect(_fissata, findsNothing);
        expect(vera.hitTestable(), findsOneWidget);

        // Oltre: la riga esce in alto e la copia torna in fondo.
        for (var i = 0; i < 80 && _fissata.evaluate().isEmpty; i++) {
          await tester.drag(elenco, const Offset(0, -120));
          await tester.pump();
        }
        expect(_fissata, findsOneWidget);
      });
    });
  }

  testWidgets('in testa alla classifica la riga non si ripete in fondo', (
    tester,
  ) async {
    await _monta(tester, await _db(squadre: 5, mioRank: 2));
    expect(_fissata, findsNothing);
    expect(find.text('Smash Club'), findsOneWidget);
  });
}
