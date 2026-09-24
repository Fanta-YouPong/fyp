import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/services/scores_repository.dart';
import 'package:fyp/features/home/last_matchday_page.dart';

/// Score d'ufficio con un punteggio DIVERSO da 44.
///
/// La differenza è il punto del test: finché il valore d'esempio è 44, una
/// stringa hard-coded e un dato letto dallo score sono indistinguibili.
Future<FakeFirebaseFirestore> _firestoreConUfficio(
  num punti, {
  String? motivo,
}) async {
  final db = FakeFirebaseFirestore();
  await db.collection('users').doc('u1').collection('scores').doc('g01').set({
    'punteggioCalcolato': 44,
    'correzioneAdmin': punti - 44,
    'correzioneMotivo': 'reclamo accolto',
    'punteggioFinale': punti,
    'punti': punti,
    'ufficio': true,
    if (motivo != null) 'ufficioMotivo': motivo,
    'dettaglio': <Map<String, dynamic>>[],
    'executionId': 'e1',
    'calcolatoAt': DateTime(2026, 7, 20),
  });
  return db;
}

Widget _app(FakeFirebaseFirestore db) => MaterialApp(
  home: LastMatchdayPage(
    uid: 'u1',
    giornataId: 'g01',
    repository: ScoresRepository(firestore: db),
    firestore: db,
  ),
);

void main() {
  // Il difetto: la card d'ufficio diceva "sono stati assegnati 44 punti" come
  // stringa fissa. Con una correzione amministrativa il totale mostrato in
  // cima e il testo qui sotto si contraddicevano nella stessa schermata.
  testWidgets('la card d\'ufficio mostra il punteggio reale, non 44', (
    tester,
  ) async {
    await tester.pumpWidget(_app(await _firestoreConUfficio(50)));
    await tester.pumpAndSettle();

    expect(find.textContaining('assegnati 50 punti'), findsOneWidget);
    expect(
      find.textContaining('assegnati 44 punti'),
      findsNothing,
      reason: 'il 44 non deve essere scritto nel testo',
    );
  });

  testWidgets('con il punteggio d\'ufficio ordinario dice 44', (tester) async {
    await tester.pumpWidget(_app(await _firestoreConUfficio(44)));
    await tester.pumpAndSettle();

    // Controprova: la correzione non ha rotto il caso normale.
    expect(find.textContaining('assegnati 44 punti'), findsOneWidget);
  });

  testWidgets('nessun dettaglio per atleta nel caso d\'ufficio', (
    tester,
  ) async {
    await tester.pumpWidget(_app(await _firestoreConUfficio(44)));
    await tester.pumpAndSettle();

    expect(find.textContaining('senza dettaglio per atleta'), findsOneWidget);
  });

  // #105: la card citava un «regolamento §8.7» che non esiste e dava per
  // scontato il motivo. Il motivo si legge dallo score.
  testWidgets("la card d'ufficio dice il motivo scritto dal motore", (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(await _firestoreConUfficio(44, motivo: 'iscrizioneTardiva')),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('completata dopo la deadline di questa giornata'),
      findsOneWidget,
    );
    expect(find.textContaining('Nessuna formazione'), findsNothing);
    expect(find.textContaining('§'), findsNothing);
  });

  testWidgets('senza motivo la card non inventa una causa', (tester) async {
    await tester.pumpWidget(_app(await _firestoreConUfficio(44)));
    await tester.pumpAndSettle();

    expect(find.textContaining('assegnati 44 punti'), findsOneWidget);
    expect(find.textContaining('formazione'), findsNothing);
    expect(find.textContaining('§'), findsNothing);
  });
}
