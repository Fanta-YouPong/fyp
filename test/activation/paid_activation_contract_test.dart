// CONTRATTO DEL CLIENT VERSO `claimPaidActivation`.
//
// Queste prove non montano widget e non parlano con Firebase: guardano il
// PAYLOAD e il modo in cui la callable viene raggiunta. Sono la metà client
// dell'invariante che rende sicuro tutto il riscatto — il server pretende
// `claim.firebaseUid == request.auth.uid`, e qui si verifica che il client non
// abbia nessun modo di indicare un pagamento che non sia il proprio.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/constants/backend.dart';
import 'package:fyp/core/models/activation_errors.dart';
import 'package:fyp/features/activation/paid_activation_service.dart';

/// I campi che il client NON deve MAI spedire.
///
/// Ognuno è un modo diverso di nominare il pagamento di qualcun altro, o di
/// proporre un esito che solo il server può scrivere.
const List<String> kCampiVietatiNelPayload = [
  'email',
  'claimId',
  'orderRef',
  'amount',
  'amountCents',
  'stripePriceId',
  'season',
  'firebaseUid',
  'claimedUid',
  'entitlement',
  'state',
];

String _sorgenteServizio() => File(
  'lib/features/activation/paid_activation_service.dart',
).readAsStringSync();

void main() {
  group('payload — il client non nomina il pagamento', () {
    test('la sonda manda una mappa VUOTA', () {
      const argomenti = ArgomentiAttivazione.sonda();
      expect(argomenti.payload, isEmpty);
      expect(argomenti.eSonda, isTrue);
    });

    test('l\'attivazione manda SOLO username e teamName', () {
      const argomenti = ArgomentiAttivazione.conNomi(
        username: 'Gabriele',
        teamName: 'Racchette Volanti',
      );
      expect(argomenti.payload.keys.toSet(), {'username', 'teamName'});
      expect(argomenti.payload['username'], 'Gabriele');
      expect(argomenti.payload['teamName'], 'Racchette Volanti');
    });

    // LA PROVA DI REGRESSIONE DI SICUREZZA.
    //
    // Fallisce nel momento in cui uno qualsiasi di quei campi comparisse nel
    // payload — che è esattamente il cambiamento che trasformerebbe questa
    // callable in una «attiva l'account di chi ha pagato con questa email».
    test('nessun campo di identità o di pagamento raggiunge il server', () {
      final payloads = <Map<String, dynamic>>[
        const ArgomentiAttivazione.sonda().payload,
        const ArgomentiAttivazione.conNomi(
          username: 'u',
          teamName: 't',
        ).payload,
      ];
      for (final payload in payloads) {
        for (final vietato in kCampiVietatiNelPayload) {
          expect(
            payload.containsKey(vietato),
            isFalse,
            reason:
                '"$vietato" nel payload: il client sceglierebbe il pagamento, '
                'e un campo che il client sceglie è un campo su cui può mentire',
          );
        }
      }
    });

    test('le chiavi ammesse sono dichiarate e sono solo due', () {
      expect(ArgomentiAttivazione.chiaviAmmesse, {'username', 'teamName'});
      for (final vietato in kCampiVietatiNelPayload) {
        expect(ArgomentiAttivazione.chiaviAmmesse, isNot(contains(vietato)));
      }
    });

    test(
      'il tipo non offre nessun costruttore che accetti una mappa libera',
      () {
        // È il motivo per cui `ArgomentiAttivazione` esiste invece di una
        // `Map` passata a mano: la regola è una proprietà del tipo, non una
        // raccomandazione in un commento.
        final sorgente = _sorgenteServizio();
        expect(
          sorgente.contains('ArgomentiAttivazione.sonda()'),
          isTrue,
          reason: 'la sonda deve passare dal tipo chiuso',
        );
        expect(
          RegExp(
            r'\.call<Map<String, dynamic>>\(argomenti\.payload\)',
          ).hasMatch(sorgente),
          isTrue,
          reason:
              'la callable deve ricevere SOLO `argomenti.payload`, mai una '
              'mappa costruita sul posto',
        );
      },
    );
  });

  group('come si raggiunge la callable', () {
    test('il nome è esattamente quello del backend', () {
      expect(PaidActivationService.callableName, 'claimPaidActivation');
    });

    test('la regione è quella condivisa, us-east1', () {
      // Le callable v2 non hanno fallback cross-region: una regione diversa
      // dà NOT_FOUND, non un errore parlante.
      expect(kFunctionsRegion, 'us-east1');
    });

    test('il servizio usa kFunctionsRegion e non una regione cablata', () {
      final sorgente = _sorgenteServizio();
      expect(
        sorgente.contains(
          'FirebaseFunctions.instanceFor(region: kFunctionsRegion)',
        ),
        isTrue,
      );
      // Nessun'altra regione scritta a mano: sarebbe un secondo client
      // Functions puntato altrove.
      expect(
        RegExp(r"""region:\s*['"]""").hasMatch(sorgente),
        isFalse,
        reason: 'regione cablata come stringa',
      );
    });

    test('non disattiva e non aggira App Check', () {
      final sorgente = _sorgenteServizio();
      for (final vietato in [
        'AppCheck',
        'appCheck',
        'limitedUseAppCheckTokens',
      ]) {
        expect(
          sorgente.contains(vietato),
          isFalse,
          reason:
              'il servizio non deve toccare App Check: la politica è quella '
              'delle altre callable protette',
        );
      }
    });

    test('ha un timeout esplicito', () {
      // Senza, un backend irraggiungibile lascia la UI in attesa ~70s.
      expect(
        PaidActivationService.callableTimeout,
        const Duration(seconds: 20),
      );
    });
  });

  group('risposte REGISTRATE dalla callable vera', () {
    // Catturate eseguendo `claimPaidActivation` di gestfyp `origin/main`
    // (e4befcf) sugli emulatori Firebase — auth + firestore + functions,
    // progetto `demo-fyp-smoke`, regione us-east1 — il 2026-09-06.
    //
    // PERCHÉ REGISTRARLE, e non costruirle a mano: un oggetto scritto da chi
    // scrive il client concorda sempre con il client. Queste no: sono la
    // forma che il server manda davvero, `null` e nomi di campo compresi. Se
    // B2 cambia un valore d'enum o rinomina una chiave, qui si rompe qualcosa.
    //
    // Aggiornarle richiede rieseguire la cattura contro l'emulatore, non
    // modificarle a mano perché una prova è diventata rossa.

    test('sonda {} → needs_profile', () {
      final esito = EsitoAttivazione.fromMap(const {
        'ok': true,
        'status': 'needs_profile',
        'season': '2026-27',
        'needsOnboarding': true,
      });
      expect(esito.stato, StatoAttivazione.serveProfilo);
      expect(esito.season, '2026-27');
      expect(esito.profiloCreato, isFalse);
    });

    test('{username, teamName} → activated', () {
      final esito = EsitoAttivazione.fromMap(const {
        'ok': true,
        'status': 'activated',
        'season': '2026-27',
        'needsOnboarding': true,
      });
      expect(esito.stato, StatoAttivazione.attivato);
      expect(esito.profiloCreato, isTrue);
      expect(esito.needsOnboarding, isTrue);
    });

    test('ritentativo → already_active', () {
      final esito = EsitoAttivazione.fromMap(const {
        'ok': true,
        'status': 'already_active',
        'season': '2026-27',
        'needsOnboarding': true,
      });
      expect(esito.stato, StatoAttivazione.giaAttivo);
      expect(esito.profiloCreato, isTrue);
    });

    test(
      'rifiuto → details.codice NO_PAID_CLAIM, status FAILED_PRECONDITION',
      () {
        // La forma osservata sul filo:
        //   {"error":{"details":{"codice":"NO_PAID_CLAIM"},
        //             "message":"Non risulta nessun acquisto da riscattare per
        //                        questo account.",
        //             "status":"FAILED_PRECONDITION"}}
        //
        // Il plugin Dart consegna `details` così com'è: è la mappa che
        // `activationErrorCode` legge.
        const details = {'codice': 'NO_PAID_CLAIM'};
        expect(activationErrorCode(details), ActivationErrorCodes.noPaidClaim);
        expect(
          activationErrorMessage(
            'failed-precondition',
            'Non risulta nessun acquisto da riscattare per questo account.',
            details,
          ),
          // Il testo mostrato è il NOSTRO, non quello del server: e non
          // nomina acquisti né pagamenti (#56).
          'Con questo account non risulta nessuna iscrizione da attivare.',
        );
      },
    );
  });

  group('lettura della risposta', () {
    test('traduce i tre esiti del contratto', () {
      expect(
        StatoAttivazione.daStringa('needs_profile'),
        StatoAttivazione.serveProfilo,
      );
      expect(
        StatoAttivazione.daStringa('activated'),
        StatoAttivazione.attivato,
      );
      expect(
        StatoAttivazione.daStringa('already_active'),
        StatoAttivazione.giaAttivo,
      );
    });

    test('uno stato sconosciuto resta null invece di essere indovinato', () {
      expect(StatoAttivazione.daStringa('boh'), isNull);
      expect(StatoAttivazione.daStringa(null), isNull);
    });

    test('legge season e needsOnboarding', () {
      final esito = EsitoAttivazione.fromMap(const {
        'ok': true,
        'status': 'activated',
        'season': '2026-27',
        'needsOnboarding': true,
      });
      expect(esito.stato, StatoAttivazione.attivato);
      expect(esito.season, '2026-27');
      expect(esito.needsOnboarding, isTrue);
      expect(esito.profiloCreato, isTrue);
    });

    test('needsOnboarding false è rispettato', () {
      final esito = EsitoAttivazione.fromMap(const {
        'status': 'already_active',
        'needsOnboarding': false,
      });
      expect(esito.needsOnboarding, isFalse);
      expect(esito.profiloCreato, isTrue);
    });

    test('risposta monca: needsOnboarding fail-safe a true', () {
      // Meglio far vedere l'onboarding una volta di troppo che spedire in una
      // home vuota chi non ha ancora una rosa.
      final esito = EsitoAttivazione.fromMap(const {'status': 'activated'});
      expect(esito.needsOnboarding, isTrue);
    });

    test('needs_profile non è un profilo creato', () {
      final esito = EsitoAttivazione.fromMap(const {'status': 'needs_profile'});
      expect(esito.profiloCreato, isFalse);
    });
  });
}
