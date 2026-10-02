import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/features/market/market_regulation_page.dart';

/// Il «Regolamento» mostrato dopo la prima conferma della rosa (#105).
///
/// L'utente lo «accetta» prima di schierare: se descrive regole diverse da
/// quelle che il motore calcola, accetta regole che non vengono applicate.
/// Le fonti sono il Regolamento 2026/27 (§2 mercato di riparazione, §9
/// coefficienti dei campionati) e CF-001 §2 (le deadline esplicite del
/// calendario sono la fonte runtime; `finestraSchieramento()` ricade su un
/// anticipo fisso solo quando il calendario non ne indica una).
Future<String> _testoPagina(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(theme: buildAppTheme(), home: const MarketRegulationPage()),
  );
  await tester.pumpAndSettle();
  return tester
      .widgetList<Text>(find.byType(Text))
      .map((t) => t.data ?? '')
      .join('\n');
}

void main() {
  testWidgets('la deadline è quella della giornata, non una durata fissa', (
    tester,
  ) async {
    final testo = await _testoPagina(tester);

    expect(testo, isNot(contains('15 minuti')));
    expect(testo, isNot(contains('primo match')));
    expect(testo, isNot(matches(RegExp(r'\d+\s*(minut|or[ae]\b)'))));
    expect(testo, contains('deadline'));
  });

  testWidgets('il coefficiente dipende dal campionato, non dalla categoria', (
    tester,
  ) async {
    final testo = await _testoPagina(tester);

    expect(testo, isNot(contains('coefficienti legati alla loro categoria')));
    expect(testo, contains('coefficiente del campionato'));
  });

  testWidgets('il mercato in stagione è una sola finestra di riparazione', (
    tester,
  ) async {
    final testo = await _testoPagina(tester);

    expect(testo, isNot(contains('finestre di mercato dedicate')));
    expect(testo, contains('mercato di riparazione'));
  });

  test('nessun testo in lib/ cita le regole superate o il §8.7', () {
    // Criterio di #105: `rg -n '§8\.7|coefficienti legati alla loro
    // categoria|primo match ufficiale' lib` → 0 risultati. Commenti compresi:
    // un commento che cita un paragrafo inesistente è la prossima stringa.
    final vietato = RegExp(
      r'§8\.7|coefficienti legati alla loro categoria|primo match ufficiale',
    );
    final colpevoli = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final righe = f.readAsLinesSync();
      for (var i = 0; i < righe.length; i++) {
        if (vietato.hasMatch(righe[i])) colpevoli.add('${f.path}:${i + 1}');
      }
    }
    expect(colpevoli, isEmpty);
  });
}
