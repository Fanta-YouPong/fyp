import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/features/team/models/rimossi_dalla_rosa.dart';
import 'package:fyp/features/team/services/avviso_rimossi_store.dart';
import 'package:fyp/features/team/widgets/avviso_rimossi_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// #126 — la schermata che avvisa dei titolari tolti dalla formazione perché
/// non sono più nella rosa. Si mostra una volta per evento su questo
/// dispositivo: il «già visto» sta in `shared_preferences`, mai su Firestore.
const _avviso = AvvisoRimossi(
  titolari: ['ROSSI Mario'],
  panchina: ['BIANCHI Luca', 'VERDI Anna'],
  chiave: 'at:42',
);

/// Monta un pulsante che apre l'avviso e scrive in [esito] cosa ha scelto
/// l'utente (null finché il future non è finito).
Future<void> _monta(
  WidgetTester tester, {
  required List<bool?> esito,
  AvvisoRimossi avviso = _avviso,
  bool puoiCompletare = true,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              esito.add(
                await mostraAvvisoRimossiSeNuovo(
                  context,
                  uid: 'u1',
                  avviso: avviso,
                  puoiCompletare: puoiCompletare,
                  store: const SharedPrefsAvvisoRimossiStore(),
                ),
              );
            },
            child: const Text('apri'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('apri'));
  await tester.pumpAndSettle();
}

/// Store che trattiene la lettura del «già visto» finché il test non la
/// sblocca: è la finestra in cui la pagina può sparire.
class _StoreTrattenuto implements AvvisoRimossiStore {
  final lettura = Completer<bool>();
  final segnati = <String>[];

  @override
  Future<bool> giaVisto(String uid, String chiave) => lettura.future;

  @override
  Future<void> segnaVisto(String uid, String chiave) async =>
      segnati.add(chiave);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('elenca i nomi divisi fra titolari e panchina, con il motivo', (
    tester,
  ) async {
    final esito = <bool?>[];
    await _monta(tester, esito: esito);

    expect(find.text('Formazione aggiornata'), findsOneWidget);
    expect(
      find.text(
        'Questi atleti non sono più nella tua rosa, quindi sono stati tolti '
        'dalla formazione.',
      ),
      findsOneWidget,
    );
    expect(find.text('Titolari'), findsOneWidget);
    expect(find.text('Panchina'), findsOneWidget);
    expect(find.text('ROSSI Mario'), findsOneWidget);
    expect(find.text('BIANCHI Luca'), findsOneWidget);
    expect(find.text('VERDI Anna'), findsOneWidget);
    expect(find.text('Completa la formazione'), findsOneWidget);

    await tester.tap(find.text('Completa la formazione'));
    await tester.pumpAndSettle();
    expect(esito, [true]);
    expect(find.text('Formazione aggiornata'), findsNothing);
  });

  testWidgets('una volta visto non si ripete per lo stesso evento', (
    tester,
  ) async {
    final esito = <bool?>[];
    await _monta(tester, esito: esito);
    await tester.tap(find.text('Più tardi'));
    await tester.pumpAndSettle();
    expect(esito, [false]);

    await tester.tap(find.text('apri'));
    await tester.pumpAndSettle();
    expect(find.text('Formazione aggiornata'), findsNothing);
    expect(esito, [false, false]);

    // Il segno è locale e legato all'utente e all'evento.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys().single, contains('u1'));
  });

  testWidgets('un evento nuovo si mostra di nuovo', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      '${SharedPrefsAvvisoRimossiStore.prefisso}u1': 'at:1',
    });
    final esito = <bool?>[];
    await _monta(tester, esito: esito);
    expect(find.text('Formazione aggiornata'), findsOneWidget);
  });

  testWidgets('un solo atleta: accordo al singolare, solo la sua sezione', (
    tester,
  ) async {
    final esito = <bool?>[];
    await _monta(
      tester,
      esito: esito,
      avviso: const AvvisoRimossi(
        titolari: ['ROSSI Mario'],
        panchina: [],
        chiave: 'ids:x',
      ),
    );
    expect(
      find.text(
        'Questo atleta non è più nella tua rosa, quindi è stato tolto dalla '
        'formazione.',
      ),
      findsOneWidget,
    );
    expect(find.text('Titolari'), findsOneWidget);
    expect(find.text('Panchina'), findsNothing);
  });

  testWidgets('a finestra chiusa non promette un editor che non si apre', (
    tester,
  ) async {
    final esito = <bool?>[];
    await _monta(tester, esito: esito, puoiCompletare: false);
    expect(find.text('Completa la formazione'), findsNothing);
    expect(
      find.text(
        'Potrai completare la formazione quando si riaprirà la finestra di '
        'schieramento.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Ho capito'));
    await tester.pumpAndSettle();
    expect(esito, [false]);
  });

  testWidgets("pagina sparita prima del dialog: l'evento non risulta visto", (
    tester,
  ) async {
    final store = _StoreTrattenuto();
    final esito = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => esito.add(
              await mostraAvvisoRimossiSeNuovo(
                context,
                uid: 'u1',
                avviso: _avviso,
                puoiCompletare: true,
                store: store,
              ),
            ),
            child: const Text('apri'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('apri'));
    await tester.pump();

    // La pagina se ne va mentre si legge il «già visto».
    await tester.pumpWidget(const SizedBox());
    store.lettura.complete(false);
    await tester.pumpAndSettle();

    expect(esito, [false]);
    expect(store.segnati, isEmpty);
  });
}
