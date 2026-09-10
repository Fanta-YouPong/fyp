// LA LINGUA DEI WIDGET DI SISTEMA (#55).
//
// L'app e' interamente in italiano, ma le stringhe che NON scriviamo noi
// arrivano da `GlobalMaterialLocalizations`: il tooltip «Back» della freccia
// indietro, i mesi e i pulsanti del date picker, le etichette semantiche che
// TalkBack e VoiceOver leggono ad alta voce.
//
// Senza i delegate quelle restano in inglese, e il risultato non e' «un'app in
// inglese»: e' un'app in italiano che a tratti parla inglese. Per chi guarda e'
// una sciatteria; per chi ascolta uno screen reader e' il momento in cui
// l'interfaccia diventa incomprensibile.
//
// PERCHE' NON SI MONTA `FypApp`. La radice dell'app costruisce Firebase, il
// router, la sentinella di sessione e il prefetch: montarla in un test
// richiederebbe di far finta di mezzo sistema per verificare tre righe di
// configurazione. Qui si verifica la CONFIGURAZIONE — le stesse tre righe che
// `main.dart` passa a `MaterialApp.router` — e che con quella configurazione
// la lingua risolta sia l'italiano.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

/// Le tre righe di `main.dart`, in un posto dove si possono provare.
///
/// Se qualcuno le cambia li' senza cambiarle qui, il test resta verde e non
/// serve a niente: per questo il primo gruppo di asserzioni guarda il FILE.
const Locale kLinguaApp = Locale('it');

const List<LocalizationsDelegate<dynamic>> kDelegatiApp = [
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];

void main() {
  group('la configurazione dichiarata in main.dart', () {
    // Il test non puo' montare `MaterialApp.router` di `main.dart`, quindi
    // guarda il sorgente: e' l'unico modo di accorgersi se qualcuno toglie
    // una riga durante un refactoring del tema o del builder.
    late String main;

    setUpAll(() {
      main = File('lib/main.dart').readAsStringSync().replaceAll('\r\n', '\n');
    });

    test('la lingua e fissa e non ereditata dal dispositivo', () {
      // FISSA di proposito: i testi dell'app sono costanti italiane nel
      // codice, non traduzioni. Ereditare la lingua del dispositivo avrebbe
      // prodotto la stessa incoerenza al contrario — pulsanti di sistema in
      // spagnolo sopra testi italiani.
      expect(main, contains("locale: const Locale('it')"));
      expect(main, contains("supportedLocales: const [Locale('it')]"));
    });

    test('i tre delegate sono tutti registrati', () {
      // Tre, non uno: Material copre i widget Material, Widgets le etichette
      // semantiche di base, Cupertino i controlli che iOS mostra dentro un
      // date picker adattivo.
      expect(main, contains('GlobalMaterialLocalizations.delegate'));
      expect(main, contains('GlobalWidgetsLocalizations.delegate'));
      expect(main, contains('GlobalCupertinoLocalizations.delegate'));
    });
  });

  group('con quella configurazione, la lingua risolta', () {
    testWidgets('e l\'italiano anche su un dispositivo inglese', (t) async {
      // Il dispositivo dice `en`: e' il caso che conta, perche' e' quello in
      // cui prima l'app parlava inglese.
      t.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
      addTearDown(t.platformDispatcher.clearLocalesTestValue);

      Locale? risolta;
      await t.pumpWidget(
        MaterialApp(
          locale: kLinguaApp,
          supportedLocales: const [kLinguaApp],
          localizationsDelegates: kDelegatiApp,
          home: Builder(
            builder: (context) {
              risolta = Localizations.localeOf(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(risolta, const Locale('it'));
    });

    testWidgets('e i testi di sistema arrivano in italiano', (t) async {
      // L'asserzione che conta davvero: non «la locale e it», ma «la stringa
      // che l'utente legge e italiana». Senza i delegate questa dice «Back».
      late MaterialLocalizations testi;
      await t.pumpWidget(
        MaterialApp(
          locale: kLinguaApp,
          supportedLocales: const [kLinguaApp],
          localizationsDelegates: kDelegatiApp,
          home: Builder(
            builder: (context) {
              testi = MaterialLocalizations.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(testi.backButtonTooltip, 'Indietro');
      expect(testi.cancelButtonLabel, isNot('Cancel'));
      expect(testi.okButtonLabel, isNotEmpty);
    });

    testWidgets('il date picker non e in inglese', (t) async {
      // Il date picker e' il posto in cui l'assenza dei delegate si vedeva a
      // occhio nudo: mesi e giorni della settimana in inglese dentro
      // un'interfaccia italiana.
      late MaterialLocalizations testi;
      await t.pumpWidget(
        MaterialApp(
          locale: kLinguaApp,
          supportedLocales: const [kLinguaApp],
          localizationsDelegates: kDelegatiApp,
          home: Builder(
            builder: (context) {
              testi = MaterialLocalizations.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(
        testi.formatMonthYear(DateTime(2026, 10, 10)),
        contains('ottobre'),
      );
      expect(testi.datePickerHelpText, isNot(contains('Select')));
    });
  });
}
