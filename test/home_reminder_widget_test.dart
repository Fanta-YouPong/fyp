import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/stato_beta.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/core/utils/date_format_it.dart';
import 'package:fyp/features/home/widgets/home_reminder.dart';

/// Audit UI del 15/10/2026, intervento 4: per chi ha la rosa incompleta
/// l'invito non è più il riquadro giallo «Ultima possibilità» ma la card di
/// comando «Completa la tua rosa».
final _scadenza = DateTime.now().add(const Duration(days: 2, hours: 3));

List<FantagiornataModel> _calendario() => [
  FantagiornataModel(
    id: 'g2',
    numero: 2,
    stato: StatoGiornata.programmata,
    dataInizio: _scadenza.add(const Duration(hours: 1)),
    dataFine: _scadenza.add(const Duration(hours: 8)),
    deadline: _scadenza,
  ),
];

/// Il calendario arriva da uno stream: si pompa finché non si è posato.
Future<void> posa(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump();
}

Future<void> monta(
  WidgetTester tester, {
  bool rosaCompletata = false,
  int acquistati = 0,
  int? crediti = 350,
  bool? mercatoAperto = true,
  bool onboardingVisto = true,
  double scala = 1.0,
}) async {
  tester.view.physicalSize = const Size(1170, 2532); // 390×844 a 3x
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = scala;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: HomeReminder(
            onboardingVisto: onboardingVisto,
            rosaCompletata: rosaCompletata,
            acquistati: acquistati,
            crediti: crediti,
            mercatoAperto: mercatoAperto,
            giornateStream: Stream.value(_calendario()),
            statoBetaStream: Stream.value(StatoBeta.assente),
          ),
        ),
      ),
    ),
  );
  await posa(tester);
}

final _rosa = find.byKey(const ValueKey('home-roster-incomplete'));

void main() {
  for (final scala in const [1.0, 2.0]) {
    testWidgets('rosa vuota a 390 px e testo ${scala}x: card di comando', (
      tester,
    ) async {
      await monta(tester, scala: scala);

      expect(_rosa, findsOneWidget);
      expect(find.text('Completa la tua rosa'), findsOneWidget);
      expect(find.text('0'), findsOneWidget);
      expect(find.text('/ 25 atleti · 350 Fantapalline'), findsOneWidget);
      expect(
        find.text(
          'Entro ${formatScadenzaBreveIt(_scadenza)} per prendere punti '
          'nella giornata 2.',
        ),
        findsOneWidget,
      );
      final progresso = tester.widget<LinearProgressIndicator>(
        find.byKey(const ValueKey('completa-rosa-avanzamento')),
      );
      expect(progresso.value, 0);
      // Un solo pulsante, grande, e niente allarme.
      expect(find.text('Vai al mercato'), findsOneWidget);
      expect(find.text('Ultima possibilità'), findsNothing);
      expect(
        tester
            .getRect(find.byKey(const ValueKey('completa-rosa-mercato')))
            .right,
        lessThanOrEqualTo(390),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('avanzamento: X/25 e crediti residui', (tester) async {
    await monta(tester, acquistati: 10, crediti: 182);
    expect(find.text('10'), findsOneWidget);
    expect(find.text('/ 25 atleti · 182 Fantapalline'), findsOneWidget);
    final progresso = tester.widget<LinearProgressIndicator>(
      find.byKey(const ValueKey('completa-rosa-avanzamento')),
    );
    expect(progresso.value, closeTo(10 / 25, 1e-9));
  });

  testWidgets('crediti ignoti: non si inventano', (tester) async {
    await monta(tester, acquistati: 3, crediti: null);
    expect(find.text('/ 25 atleti'), findsOneWidget);
    expect(find.textContaining('Fantapalline'), findsNothing);
  });

  testWidgets('mercato chiuso: niente allarme, la prima rosa si crea', (
    tester,
  ) async {
    await monta(tester, mercatoAperto: false);
    expect(find.text('Ultima possibilità'), findsNothing);
    expect(
      find.text('Il mercato è chiuso, ma la prima rosa puoi crearla ora.'),
      findsOneWidget,
    );
  });

  testWidgets('stato del mercato ignoto: non si afferma nulla su di esso', (
    tester,
  ) async {
    await monta(tester, mercatoAperto: null);
    expect(_rosa, findsOneWidget);
    expect(find.textContaining('mercato è chiuso'), findsNothing);
  });

  testWidgets('durante l\'onboarding non si chiede nulla', (tester) async {
    await monta(tester, onboardingVisto: false);
    expect(_rosa, findsNothing);
  });

  testWidgets('rosa completa: nessun promemoria (lo stato della formazione '
      'sta nella card della prossima giornata)', (tester) async {
    await monta(tester, rosaCompletata: true, acquistati: 25);
    expect(_rosa, findsNothing);
    expect(find.byKey(const ValueKey('home-lineup-incomplete')), findsNothing);
  });

  test('il posto di comando è della rosa solo dopo l\'onboarding', () {
    expect(
      HomeReminder.mostraRosa(onboardingVisto: true, rosaCompletata: false),
      isTrue,
    );
    expect(
      HomeReminder.mostraRosa(onboardingVisto: false, rosaCompletata: false),
      isFalse,
    );
    expect(
      HomeReminder.mostraRosa(onboardingVisto: true, rosaCompletata: true),
      isFalse,
    );
  });

  test('formazione completa: 11 titolari e 5 in panchina, il dubbio no', () {
    expect(formazioneCompleta(null, nota: false), isNull);
    expect(formazioneCompleta(null, nota: true), isFalse);
    expect(
      formazioneCompleta((
        titolari: List.generate(11, (i) => 't$i'),
        panchina: List.generate(5, (i) => 'p$i'),
      ), nota: true),
      isTrue,
    );
    expect(
      formazioneCompleta((titolari: ['t1'], panchina: <String>[]), nota: true),
      isFalse,
    );
  });
}
