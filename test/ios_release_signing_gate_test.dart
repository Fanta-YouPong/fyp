import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// FIRMA E LINGUA DEL PROGETTO iOS (#47).
///
/// Perche' questo file esiste. Il progetto Xcode compilava, ma non era
/// FIRMABILE: nessuna delle tre configurazioni del target Runner diceva a
/// quale team appartiene l'app, e l'unico posto in cui il Team ID compariva
/// era la riga di comando del workflow CORE-002, che firma in
/// *development* per far girare gli XCTest su un telefono del Test Lab.
/// Cosi' `flutter build ipa --release` non aveva modo di sapere con che
/// identita' archiviare, e nessun archive e' mai stato prodotto.
///
/// Il modo in cui questa cosa falliva era il peggiore: non un errore di
/// compilazione, ma un archive che si costruisce e viene rifiutato al
/// caricamento su App Store Connect, cioe' dopo, altrove, e a chi non ha il
/// progetto sotto mano.
///
/// Cio' che NON si puo' verificare da qui: che le capability siano attive
/// sull'App ID e che i profili esistano nel portale Apple. Sono nel portale,
/// non nel repository (`docs/release/APPLE_READINESS.md` §2). Qui si fissa
/// solo la meta' che vive nel repository, che e' quella che si puo' rompere
/// silenziosamente con una rigenerazione del progetto.
String _read(String path) =>
    File(path).readAsStringSync().replaceAll('\r\n', '\n');

/// Team ID dell'account Apple Developer del titolare. Lo stesso che il
/// workflow CORE-002 pretende dai profili installati.
const String _teamId = 'TH3W7L75QT';

/// I blocchi `XCBuildConfiguration` del target Runner.
///
/// Si riconoscono dal bundle id: `com.fantayoupong.ios` e' l'app,
/// `com.fantayoupong.ios.RunnerTests` e' il bundle dei test, che ha una firma
/// sua e non c'entra. Il bundle iOS NON e' l'applicationId Android
/// (`com.mav.fyp`): l'app si pubblica come aggiornamento della scheda App
/// Store che esisteva gia', e ne porta il bundle (#69).
/// Cercarli cosi' invece che per identificatore esadecimale significa che il
/// test sopravvive a un rimescolamento degli id da parte di Xcode.
List<String> _configurazioniRunner(String progetto) {
  final blocchi = RegExp(
    r'\n\t\t[0-9A-F]{24} /\* \w+ \*/ = \{\n\t\t\tisa = XCBuildConfiguration;.*?\n\t\t\};',
    dotAll: true,
  ).allMatches(progetto).map((m) => m.group(0)!);
  return blocchi
      .where(
        (b) => b.contains('PRODUCT_BUNDLE_IDENTIFIER = com.fantayoupong.ios;'),
      )
      .toList();
}

void main() {
  group('firma del target Runner (#47)', () {
    test('le tre configurazioni dichiarano il team e lo stile di firma', () {
      final progetto = _read('ios/Runner.xcodeproj/project.pbxproj');
      final configurazioni = _configurazioniRunner(progetto);

      // Debug, Release e Profile: se una sola resta senza team, e' quella
      // che verra' usata il giorno dell'archive.
      expect(
        configurazioni,
        hasLength(3),
        reason: 'attese Debug, Release e Profile del target Runner',
      );

      for (final configurazione in configurazioni) {
        final nome = RegExp(
          r'name = (\w+);',
        ).firstMatch(configurazione)?.group(1);
        expect(
          configurazione,
          contains('DEVELOPMENT_TEAM = $_teamId;'),
          reason: 'la configurazione $nome non dichiara il team',
        );
        expect(
          configurazione,
          contains('CODE_SIGN_STYLE = Automatic;'),
          reason: 'la configurazione $nome non dichiara lo stile di firma',
        );
      }
    });

    test('la Release non e\' inchiodata a un\'identita\' di sviluppo', () {
      final progetto = _read('ios/Runner.xcodeproj/project.pbxproj');

      // `iPhone Developer` a livello di progetto valeva anche in Release:
      // l'archive nasceva firmato per lo sviluppo e App Store Connect lo
      // rifiuta. La firma automatica risolve l'identita' giusta per ogni
      // configurazione, purche' nessuno la forzi da sopra.
      expect(
        progetto,
        isNot(
          contains('"CODE_SIGN_IDENTITY[sdk=iphoneos*]" = "iPhone Developer";'),
        ),
        reason: 'una identita di sviluppo forzata impedisce la distribuzione',
      );
    });
  });

  test('la lingua dichiarata del progetto e\' l\'italiano', () {
    final progetto = _read('ios/Runner.xcodeproj/project.pbxproj');

    // `CFBundleDevelopmentRegion` in Info.plist vale `$(DEVELOPMENT_LANGUAGE)`,
    // che viene da qui. Con `en` la scheda su App Store nasce con la lingua
    // primaria sbagliata, e le descrizioni d'uso che il revisore legge — in
    // italiano — risultano dichiarate come inglesi.
    expect(progetto, contains('developmentRegion = it;'));
    expect(progetto, isNot(contains('developmentRegion = en;')));

    final regioni = RegExp(
      r'knownRegions = \(\n(.*?)\n\t\t\t\);',
      dotAll: true,
    ).firstMatch(progetto);
    expect(regioni, isNotNull, reason: 'knownRegions non trovato');
    expect(regioni!.group(1), contains('it,'));
  });
}
