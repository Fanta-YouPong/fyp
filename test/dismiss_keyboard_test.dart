import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/widgets/dismiss_keyboard.dart';

/// La chiusura della tastiera era da implementare schermata per schermata,
/// cioè da dimenticare schermata per schermata. Qui si fissa il contratto del
/// livello centrale: vale ovunque, e non ruba i tap a nessuno.
void main() {
  testWidgets('un tap fuori dal campo toglie il focus', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: DismissKeyboard(
          child: Scaffold(
            body: Column(
              children: [
                TextField(focusNode: focus),
                // Container con colore, non SizedBox: un box vuoto non
                // partecipa all'hit test e il tap finirebbe sul
                // DismissKeyboard per caso invece che passandogli attraverso.
                Container(
                  key: const Key('vuoto'),
                  height: 200,
                  width: 200,
                  color: const Color(0xFFEEEEEE),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(focus.hasFocus, isTrue);

    await tester.tap(find.byKey(const Key('vuoto')));
    await tester.pump();
    expect(focus.hasFocus, isFalse, reason: 'il tap fuori deve chiudere');
  });

  testWidgets('i tap sui pulsanti continuano ad arrivare', (tester) async {
    // Il rischio di un GestureDetector sopra l'intera app: mangiarsi i tap.
    // Nell'arena dei gesti vince il riconoscitore del figlio, ma è esattamente
    // il genere di cosa che si rompe in silenzio.
    var premuto = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: DismissKeyboard(
          child: Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => premuto++,
                child: const Text('Premi'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Premi'));
    await tester.pump();
    expect(premuto, 1);
  });

  testWidgets('cambiando rotta il focus non resta appeso', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);

    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [KeyboardDismissOnRouteChange()],
        home: Scaffold(
          body: Builder(
            builder: (context) => Column(
              children: [
                TextField(focusNode: focus),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const Scaffold(body: Text('altra')),
                    ),
                  ),
                  child: const Text('Vai'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(focus.hasFocus, isTrue);

    await tester.tap(find.text('Vai'));
    await tester.pumpAndSettle();

    // Senza l'observer la tastiera resterebbe aperta sopra la pagina nuova,
    // che qui non ha nemmeno un campo di testo.
    expect(focus.hasFocus, isFalse);
    expect(find.text('altra'), findsOneWidget);
  });
}
