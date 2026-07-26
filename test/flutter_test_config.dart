import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

/// Configurazione applicata a TUTTI i file di test (Flutter la carica da
/// `test/flutter_test_config.dart`).
///
/// Un `tester.tap()` che non colpisce nulla, di default, stampa soltanto un
/// warning: il test resta verde pur non avendo provato niente. È già successo
/// in `top_players_page_test.dart`, dove il foglietto dei filtri non si
/// chiudeva e il tap successivo finiva su un widget diverso da quello inteso;
/// tutte le asserzioni passavano per il motivo sbagliato.
///
/// Qui il warning diventa un errore, per l'intera suite: se un tap manca il
/// bersaglio il test fallisce e lo si scopre subito.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  WidgetController.hitTestWarningShouldBeFatal = true;
  await testMain();
}
