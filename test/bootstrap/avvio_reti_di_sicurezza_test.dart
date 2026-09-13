import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/models/user_model.dart';
import 'package:fyp/core/router/auth_notifier.dart';
import 'package:fyp/features/bootstrap/app_prefetch.dart';
import 'package:fyp/features/bootstrap/combined_readiness.dart';
import 'package:fyp/features/bootstrap/startup.dart';

/// Prontezza pilotabile a mano.
class _Pronto extends ChangeNotifier implements AppReadiness {
  _Pronto(this._initialized);

  bool _initialized;

  @override
  bool get initialized => _initialized;

  void diventaPronto() {
    _initialized = true;
    notifyListeners();
  }

  @override
  Future<void> retryResolution() async {}
}

/// Lettore che non risponde mai: il caso peggiore del precaricamento.
class _LettoreFermo implements PrefetchReader {
  @override
  Future<UserModel?> profile(String uid) => Completer<UserModel?>().future;

  @override
  Future<List<PlayerModel>> rosterPlayers(List<String> ids) =>
      Completer<List<PlayerModel>>().future;

  @override
  Future<List<FantagiornataModel>> giornate() =>
      Completer<List<FantagiornataModel>>().future;

  @override
  Future<({List<String> titolari, List<String> panchina})?> savedLineup(
    String uid,
  ) => Completer<({List<String> titolari, List<String> panchina})?>().future;

  @override
  Future<void> warmMarketCatalogue() => Completer<void>().future;
}

void main() {
  group('tempo massimo di App Check', () {
    // `testWidgets` per avere l'orologio finto del binding senza aggiungere
    // una dipendenza usata solo qui.
    testWidgets('un\'attivazione che non torna non trattiene l\'avvio', (
      tester,
    ) async {
      // È la rete di sicurezza più importante dell'avvio: senza, `runApp` non
      // viene mai raggiunto e il dispositivo resta sullo splash NATIVO —
      // senza messaggio, senza «Riprova», e senza che il tempo massimo del
      // gate possa intervenire, perché quel gate non esiste ancora.
      var conclusa = false;
      attivaAppCheckSenzaBloccare(
        () => Completer<void>().future,
      ).then((_) => conclusa = true);

      await tester.pump(appCheckTimeout - const Duration(milliseconds: 1));
      expect(conclusa, isFalse, reason: 'prima della scadenza attende');

      await tester.pump(const Duration(milliseconds: 2));
      expect(conclusa, isTrue, reason: 'scaduto il tempo si prosegue');
    });

    test('un\'attivazione che fallisce non fa abortire l\'avvio', () async {
      await expectLater(
        attivaAppCheckSenzaBloccare(
          () async => throw StateError('App Attest non disponibile'),
        ),
        completes,
      );
    });

    testWidgets('quando va bene, non aggiunge alcuna attesa', (tester) async {
      var conclusa = false;
      attivaAppCheckSenzaBloccare(() async {}).then((_) => conclusa = true);
      await tester.pump();
      expect(conclusa, isTrue);
    });
  });

  group('cosa trattiene la schermata d\'avvio', () {
    test('un precaricamento che non finisce NON la trattiene', () async {
      // È la decisione centrale del lavoro: il precaricamento è
      // un'ottimizzazione, e i dati che carica sono delle SCHERMATE, non
      // dell'avvio. Dentro l'attesa teneva l'app coperta fino al proprio
      // budget su rete lenta.
      final prefetch = AppPrefetch(
        uidStream: Stream<String?>.value('u1'),
        reader: _LettoreFermo(),
        budget: const Duration(seconds: 30),
      );
      addTearDown(prefetch.dispose);

      final auth = _Pronto(true);
      final aggiornamento = _Pronto(true);
      addTearDown(auth.dispose);
      addTearDown(aggiornamento.dispose);

      // La stessa composizione di main.dart: autenticazione e versione, non
      // il precaricamento.
      final readiness = CombinedReadiness([auth, aggiornamento]);
      addTearDown(readiness.dispose);

      await Future<void>.delayed(Duration.zero);

      expect(
        prefetch.initialized,
        isFalse,
        reason: 'il precaricamento è davvero ancora in corso',
      );
      expect(
        readiness.initialized,
        isTrue,
        reason: 'e l\'app si scopre lo stesso',
      );
    });

    test('l\'autenticazione invece la trattiene', () {
      // Senza sapere chi sei la prima rotta sarebbe sbagliata, e si vedrebbe
      // /login lampeggiare a chi è già autenticato.
      final auth = _Pronto(false);
      final aggiornamento = _Pronto(true);
      addTearDown(auth.dispose);
      addTearDown(aggiornamento.dispose);

      final readiness = CombinedReadiness([auth, aggiornamento]);
      addTearDown(readiness.dispose);

      expect(readiness.initialized, isFalse);
      auth.diventaPronto();
      expect(readiness.initialized, isTrue);
    });

    test('anche il requisito di versione la trattiene', () {
      // Sono letture LOCALI, e senza di esse il muro dell'aggiornamento
      // comparirebbe sopra una Home già scoperta.
      final auth = _Pronto(true);
      final aggiornamento = _Pronto(false);
      addTearDown(auth.dispose);
      addTearDown(aggiornamento.dispose);

      final readiness = CombinedReadiness([auth, aggiornamento]);
      addTearDown(readiness.dispose);

      expect(readiness.initialized, isFalse);
      aggiornamento.diventaPronto();
      expect(readiness.initialized, isTrue);
    });
  });
}
