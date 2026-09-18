// L'INTERRUTTORE DEI RAPPORTI DI CRASH, nel Profilo.
//
// Crashlytics raccoglie sul legittimo interesse, e l'art. 21 dà il diritto di
// opporsi. Queste prove fissano che il modo di opporsi esista davvero, dica il
// vero sullo stato, e non menta quando il salvataggio fallisce.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/diagnostics/crash_reporting.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/features/profile/widgets/rapporti_crash_section.dart';

class _ControlloFinto implements ControlloRapportiCrash {
  _ControlloFinto({this.valore = true, this.guastoInScrittura = false});

  bool valore;
  final bool guastoInScrittura;
  final List<bool> impostazioni = <bool>[];

  @override
  Future<bool> attivi() async => valore;

  @override
  Future<void> imposta(bool attivi) async {
    impostazioni.add(attivi);
    if (guastoInScrittura) throw StateError('salvataggio fallito');
    valore = attivi;
  }
}

Future<void> _monta(WidgetTester t, Widget sezione) async {
  await t.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(body: SingleChildScrollView(child: sezione)),
    ),
  );
  await t.pump();
}

Switch _switch(WidgetTester t) => t.widget<Switch>(find.byType(Switch));

void main() {
  testWidgets('mostra la sezione, lo stato e la spiegazione', (t) async {
    await _monta(t, RapportiCrashSection(controllo: _ControlloFinto()));

    expect(find.text('Diagnostica'), findsOneWidget);
    expect(find.text('Rapporti sui crash'), findsOneWidget);
    expect(find.text('Attivi'), findsOneWidget);
    expect(find.text(kRapportiCrashSpiegazione), findsOneWidget);
    expect(_switch(t).value, isTrue);
  });

  test('la spiegazione descrive anche le segnalazioni senza blocco', () {
    // Dal #50 l'app segnala anche i dati remoti degradati, cioe' quando NON
    // si blocca: un testo che parla solo di blocchi descriverebbe meno di
    // quello che succede, e l'interruttore poggerebbe su una promessa falsa.
    expect(kRapportiCrashSpiegazione, contains("Se l'app si blocca"));
    expect(
      kRapportiCrashSpiegazione,
      contains('riceve un dato che non riesce a leggere'),
    );
    // La promessa che regge la scelta di lasciarlo acceso resta invariata.
    expect(
      kRapportiCrashSpiegazione,
      contains(
        'Non contiene il tuo nome, la tua email né quello che hai scritto',
      ),
    );
    expect(kRapportiCrashSpiegazione, contains('Vale per questo telefono'));
  });

  testWidgets('spegnere: lo switch si sposta e la scelta arriva al controllo', (
    t,
  ) async {
    final controllo = _ControlloFinto();
    await _monta(t, RapportiCrashSection(controllo: controllo));

    await t.tap(find.byType(Switch));
    await t.pump();

    expect(controllo.impostazioni, [false]);
    expect(_switch(t).value, isFalse);
    expect(find.text('Spenti'), findsOneWidget);
  });

  testWidgets('una scelta gia\' salvata «spenti» si vede all\'apertura', (
    t,
  ) async {
    await _monta(
      t,
      RapportiCrashSection(controllo: _ControlloFinto(valore: false)),
    );
    expect(_switch(t).value, isFalse);
    expect(find.text('Spenti'), findsOneWidget);
  });

  testWidgets('salvataggio fallito: lo switch torna dov\'era e lo dice', (
    t,
  ) async {
    // Uno switch che mostra «Spenti» mentre la preferenza e' rimasta
    // «accesi» sarebbe la bugia peggiore, proprio su questa voce.
    final controllo = _ControlloFinto(guastoInScrittura: true);
    await _monta(t, RapportiCrashSection(controllo: controllo));

    await t.tap(find.byType(Switch));
    await t.pump();
    await t.pump();

    expect(_switch(t).value, isTrue);
    expect(find.text('Attivi'), findsOneWidget);
    expect(
      find.text('Non siamo riusciti a salvare la scelta. Riprova.'),
      findsOneWidget,
    );
  });

  testWidgets('su web la sezione non esiste', (t) async {
    await _monta(
      t,
      RapportiCrashSection(controllo: _ControlloFinto(), web: true),
    );
    expect(find.text('Diagnostica'), findsNothing);
    expect(find.byType(Switch), findsNothing);
  });

  test('il Profilo monta la sezione fuori dal blocco del profilo caricato', () {
    // La scelta vive sul telefono: deve essere raggiungibile anche se il
    // profilo non e' ancora arrivato.
    final pagina = File(
      'lib/features/profile/profile_page.dart',
    ).readAsStringSync();
    final i = pagina.indexOf('RapportiCrashSection(');
    expect(i, greaterThan(0), reason: 'la sezione deve essere nel Profilo');
    // L'ultimo blocco condizionato che si apre prima della sezione deve essersi
    // gia' chiuso quando la sezione comincia.
    final prima = pagina.substring(0, i);
    final apertura = prima.lastIndexOf('if (user != null) ...[');
    expect(apertura, greaterThan(0));
    expect(
      prima.substring(apertura).contains(RegExp(r'\n\s+\],')),
      isTrue,
      reason: 'la sezione non deve stare dentro `if (user != null)`',
    );
  });

  test('la spiegazione non nomina pagamenti né l\'associazione', () {
    expect(
      kRapportiCrashSpiegazione,
      isNot(
        matches(
          RegExp(
            r'pagament|acquist|donazion|contribut|stripe|abbonament|youpong asd',
            caseSensitive: false,
          ),
        ),
      ),
    );
  });
}
