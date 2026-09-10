// UN SOLO CLIENT ANDROID PER FILE (#52).
//
// `android/app/google-services.json` conteneva TRE app Android:
//
//   com.mav.fyp                 questa app
//   com.mav.gestfyp             il backoffice, che e' un altro repository
//   com.youpong.fantayoupong    la vecchia app
//
// Il plugin Google Services sceglie l'entry che combacia con l'applicationId,
// quindi l'app funzionava. Ma il file finisce DENTRO l'APK, e con lui ci
// finivano l'api key, il client id e il numero di progetto delle altre due:
// configurazione di sistemi che non c'entrano niente, spedita a chiunque
// scompatti il pacchetto.
//
// Non e' una vulnerabilita' — sono valori pubblici per costruzione — ma e'
// superficie regalata, ed e' il genere di cosa che nessuno nota perche' non
// rompe nulla. Questo test la fa notare.
//
// PERCHE' UN TEST DART E NON UN CONTROLLO NELLA CI. Perche' cosi' gira anche
// in locale, dentro `flutter test`, prima del push: un gate che vive solo nel
// workflow lo si scopre quando la CI e' gia' rossa.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// I due file di configurazione Firebase e il pacchetto che ognuno serve.
///
/// Il flavor beta ha il SUO file in `src/beta/`, perche' punta a un progetto
/// Firebase separato (`fanta-youpong-beta`). Il plugin li risolve per flavor:
/// il file in `android/app/` vale per prod.
const Map<String, String> _attesi = {
  'android/app/google-services.json': 'com.mav.fyp',
  'android/app/src/beta/google-services.json': 'com.mav.fyp.beta',
};

List<String> _pacchetti(Map<String, dynamic> config) => [
  for (final client in (config['client'] as List<dynamic>))
    ((client as Map<String, dynamic>)['client_info']
            as Map<String, dynamic>)['android_client_info']['package_name']
        as String,
];

void main() {
  group('configurazione Firebase Android', () {
    for (final voce in _attesi.entries) {
      final percorso = voce.key;
      final atteso = voce.value;

      test('$percorso serve solo $atteso', () {
        final file = File(percorso);
        expect(
          file.existsSync(),
          isTrue,
          reason: 'senza questo file il plugin Google Services fallisce',
        );

        final config =
            jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        final pacchetti = _pacchetti(config);

        expect(
          pacchetti,
          [atteso],
          reason:
              'un client in piu\' spedisce la configurazione di un altro '
              'sistema dentro il pacchetto di questo',
        );
      });
    }

    test('i due file puntano a progetti Firebase DIVERSI', () {
      // Se puntassero allo stesso, la beta scriverebbe nei dati di
      // produzione: e' il difetto che i due flavor esistono per impedire.
      String progetto(String percorso) =>
          ((jsonDecode(File(percorso).readAsStringSync())
                      as Map<String, dynamic>)['project_info']
                  as Map<String, dynamic>)['project_id']
              as String;

      final prod = progetto('android/app/google-services.json');
      final beta = progetto('android/app/src/beta/google-services.json');

      expect(prod, 'fanta-youpong');
      expect(beta, 'fanta-youpong-beta');
      expect(prod, isNot(beta));
    });
  });

  // `certificate_hash` NON e' ancora verificato qui, e la ragione va scritta
  // invece di essere dedotta da un test assente.
  //
  // Serve l'impronta SHA-256 dell'upload key E quella di Play App Signing,
  // che esistono solo dopo il primo caricamento su Play Console: pretenderlo
  // oggi renderebbe rossa la CI per una cosa che nessuno puo' ancora
  // produrre. Serve a Play Integrity e ad App Check (#21, #22), non alla
  // firma dell'AAB.
  //
  // Quando quelle impronte esisteranno, il test da aggiungere e' questo:
  //
  //   test('il client prod dichiara il certificate_hash', () { ... });
  //
  // e va aggiunto insieme al valore, non prima.
}
