// CRASHLYTICS IN BETA E IN PRODUZIONE (#49, decisione del 2026-09-07).
//
// Fino a questa modifica la raccolta si accendeva solo nel flavor beta: la
// release che gli iscritti usano davvero non registrava nessun crash, e in
// produzione un'eccezione Dart non intercettata non aveva un handler globale.
//
// Queste prove fissano tre cose: CHI raccoglie (la tabella), che cosa succede
// davvero sull'istanza di Crashlytics (accesa, spenta, o non toccata), e che
// l'avvio vero chiami questa regola invece di riscriverne una propria.

import 'dart:io';
import 'dart:ui' show ErrorCallback, PlatformDispatcher;

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show NetworkImageLoadException;
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/constants/environment.dart';
import 'package:fyp/core/diagnostics/crash_reporting.dart';

/// Crashlytics finto: registra solo cio' che la regola deve chiamare.
class _CrashlyticsFinto implements FirebaseCrashlytics {
  final List<bool> raccolta = <bool>[];
  final List<Object> errori = <Object>[];

  /// Per gli errori del framework: `true` se registrato come fatale.
  final List<bool> fatali = <bool>[];

  int cancellazioniNonInviati = 0;

  @override
  Future<void> setCrashlyticsCollectionEnabled(bool enabled) async =>
      raccolta.add(enabled);

  @override
  Future<void> deleteUnsentReports() async => cancellazioniNonInviati++;

  @override
  Future<void> recordError(
    dynamic exception,
    StackTrace? stack, {
    dynamic reason,
    Iterable<Object> information = const [],
    bool? printDetails,
    bool fatal = false,
  }) async {
    errori.add(exception as Object);
  }

  @override
  Future<void> recordFlutterFatalError(
    FlutterErrorDetails flutterErrorDetails,
  ) async {
    errori.add(flutterErrorDetails.exception);
    fatali.add(true);
  }

  @override
  Future<void> recordFlutterError(
    FlutterErrorDetails flutterErrorDetails, {
    bool fatal = false,
  }) async {
    errori.add(flutterErrorDetails.exception);
    fatali.add(fatal);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// La scelta dell'utente, in memoria.
class _PreferenzaFinta implements PreferenzaRapportiCrash {
  _PreferenzaFinta({this.spenti = false, this.guasta = false});

  bool spenti;
  final bool guasta;
  final List<bool> scritture = <bool>[];

  @override
  Future<bool> leggiSpenti() async {
    if (guasta) throw StateError('shared_preferences non risponde');
    return spenti;
  }

  @override
  Future<void> scriviSpenti(bool valore) async {
    scritture.add(valore);
    spenti = valore;
  }
}

void main() {
  group('chi raccoglie', () {
    test('beta e produzione, in profile e release: si', () {
      for (final env in [kEnvBeta, kEnvProd]) {
        expect(
          crashlyticsDaAttivare(env: env, web: false, debug: false),
          isTrue,
          reason: env,
        );
      }
    });

    test('la produzione raccoglie: e\' il punto di #49', () {
      expect(
        crashlyticsDaAttivare(env: kEnvProd, web: false, debug: false),
        isTrue,
      );
    });

    test('in debug no, in nessun ambiente', () {
      for (final env in [kEnvBeta, kEnvProd]) {
        expect(
          crashlyticsDaAttivare(env: env, web: false, debug: true),
          isFalse,
          reason: env,
        );
      }
    });

    test('su web no, in nessun ambiente', () {
      for (final env in [kEnvBeta, kEnvProd]) {
        for (final debug in [false, true]) {
          expect(
            crashlyticsDaAttivare(env: env, web: true, debug: debug),
            isFalse,
            reason: '$env debug=$debug',
          );
        }
      }
    });

    test('chi li ha spenti non raccoglie, in nessun ambiente', () {
      for (final env in [kEnvBeta, kEnvProd]) {
        expect(
          crashlyticsDaAttivare(
            env: env,
            web: false,
            debug: false,
            spentiDallUtente: true,
          ),
          isFalse,
          reason: env,
        );
      }
    });

    test('un ambiente imprevisto non raccoglie', () {
      for (final env in ['', 'staging', 'PROD', 'Beta']) {
        expect(
          crashlyticsDaAttivare(env: env, web: false, debug: false),
          isFalse,
          reason: env,
        );
      }
    });
  });

  group('cosa arriva a Crashlytics', () {
    late FlutterExceptionHandler? flutterPrima;
    late ErrorCallback? piattaformaPrima;

    setUp(() {
      flutterPrima = FlutterError.onError;
      piattaformaPrima = PlatformDispatcher.instance.onError;
      azzeraCrashReportingPerProve();
    });

    tearDown(() {
      // Il framework di test pretende FlutterError.onError com'era.
      FlutterError.onError = flutterPrima;
      PlatformDispatcher.instance.onError = piattaformaPrima;
      azzeraCrashReportingPerProve();
    });

    test('produzione: accesa, e i due handler portano gli errori', () async {
      final finto = _CrashlyticsFinto();
      await configuraCrashReporting(
        env: kEnvProd,
        web: false,
        debug: false,
        crashlytics: finto,
        preferenza: _PreferenzaFinta(),
      );
      expect(finto.raccolta, [true]);

      final errore = StateError('crash del framework');
      FlutterError.onError!(FlutterErrorDetails(exception: errore));
      final asincrono = ArgumentError('Future senza catch');
      final gestito = PlatformDispatcher.instance.onError!(
        asincrono,
        StackTrace.current,
      );

      expect(gestito, isTrue, reason: 'altrimenti il motore lo rilancia');
      expect(finto.errori, [errore, asincrono]);
    });

    test(
      "un'immagine che non carica è NON fatale; il resto resta fatale",
      () async {
        final finto = _CrashlyticsFinto();
        await configuraCrashReporting(
          env: kEnvProd,
          web: false,
          debug: false,
          crashlytics: finto,
          preferenza: _PreferenzaFinta(),
        );

        // Le tre forme viste in Crashlytics sulla 2.0.1, tutte avatar DiceBear.
        final immagini = <Object>[
          NetworkImageLoadException(
            statusCode: 429,
            uri: Uri.parse('https://api.dicebear.com/9.x/avataaars/png'),
          ),
          const SocketException('Network is unreachable'),
          const HttpException('Connection reset by peer'),
        ];
        for (final e in immagini) {
          FlutterError.onError!(
            FlutterErrorDetails(exception: e, library: libreriaImmagini),
          );
        }
        // La stessa eccezione di rete fuori dal caricamento di un'immagine
        // non si declassa: lì nessuno ha deciso che sia innocua.
        const fuori = HttpException('Connection reset by peer');
        FlutterError.onError!(
          const FlutterErrorDetails(
            exception: fuori,
            library: 'widgets library',
          ),
        );

        expect(finto.errori, [...immagini, fuori]);
        expect(finto.fatali, [false, false, false, true]);
      },
    );

    test('debug: SPENTA esplicitamente, handler non toccati', () async {
      // Lo spegnimento e' esplicito perche' l'impostazione e' persistente:
      // una build profile installata prima l'avrebbe lasciata accesa.
      final finto = _CrashlyticsFinto();
      await configuraCrashReporting(
        env: kEnvProd,
        web: false,
        debug: true,
        crashlytics: finto,
        preferenza: _PreferenzaFinta(),
      );
      expect(finto.raccolta, [false]);
      expect(finto.cancellazioniNonInviati, 1);
      expect(FlutterError.onError, same(flutterPrima));
      expect(PlatformDispatcher.instance.onError, same(piattaformaPrima));
    });

    test('web: non tocca niente, nemmeno lo spegnimento', () async {
      final finto = _CrashlyticsFinto();
      await configuraCrashReporting(
        env: kEnvProd,
        web: true,
        debug: false,
        crashlytics: finto,
        preferenza: _PreferenzaFinta(),
      );
      expect(finto.raccolta, isEmpty, reason: 'il plugin su web non esiste');
      expect(FlutterError.onError, same(flutterPrima));
    });
  });

  group('l\'interruttore dell\'utente', () {
    late FlutterExceptionHandler? flutterPrima;
    late ErrorCallback? piattaformaPrima;

    setUp(() {
      flutterPrima = FlutterError.onError;
      piattaformaPrima = PlatformDispatcher.instance.onError;
      azzeraCrashReportingPerProve();
    });

    tearDown(() {
      FlutterError.onError = flutterPrima;
      PlatformDispatcher.instance.onError = piattaformaPrima;
      azzeraCrashReportingPerProve();
    });

    test('spenti all\'avvio: raccolta spenta, rapporti in coda cancellati, '
        'nessun handler', () async {
      final finto = _CrashlyticsFinto();
      await configuraCrashReporting(
        env: kEnvProd,
        web: false,
        debug: false,
        crashlytics: finto,
        preferenza: _PreferenzaFinta(spenti: true),
      );
      expect(finto.raccolta, [false]);
      expect(
        finto.cancellazioniNonInviati,
        1,
        reason: 'i crash scritti su disco prima non devono partire mai',
      );
      expect(FlutterError.onError, same(flutterPrima));
      expect(PlatformDispatcher.instance.onError, same(piattaformaPrima));
    });

    test('preferenza illeggibile: NON si raccoglie', () async {
      // Un rapporto inviato non torna indietro: nel dubbio vince
      // l'opposizione, non la raccolta.
      final finto = _CrashlyticsFinto();
      await configuraCrashReporting(
        env: kEnvProd,
        web: false,
        debug: false,
        crashlytics: finto,
        preferenza: _PreferenzaFinta(guasta: true),
      );
      expect(finto.raccolta, [false]);
    });

    test(
      'spegnere a caldo: salva PRIMA, poi smette subito di inviare',
      () async {
        final finto = _CrashlyticsFinto();
        final pref = _PreferenzaFinta();
        await configuraCrashReporting(
          env: kEnvProd,
          web: false,
          debug: false,
          crashlytics: finto,
          preferenza: pref,
        );
        expect(finto.raccolta, [true]);

        await impostaRapportiCrash(false);

        expect(pref.scritture, [true], reason: 'salvato «spenti»');
        expect(finto.raccolta, [true, false]);
        expect(finto.cancellazioniNonInviati, 1);

        // Gli handler restano installati ma non inviano piu' niente.
        final gestito = PlatformDispatcher.instance.onError!(
          StateError('dopo lo spegnimento'),
          StackTrace.current,
        );
        expect(gestito, isFalse, reason: 'l\'errore torna al motore');
        expect(finto.errori, isEmpty);
      },
    );

    test(
      'riaccendere a caldo: torna a inviare, handler non duplicati',
      () async {
        final finto = _CrashlyticsFinto();
        final pref = _PreferenzaFinta(spenti: true);
        await configuraCrashReporting(
          env: kEnvProd,
          web: false,
          debug: false,
          crashlytics: finto,
          preferenza: pref,
        );
        await impostaRapportiCrash(true);
        final dopoPrimaAccensione = PlatformDispatcher.instance.onError;
        await impostaRapportiCrash(false);
        await impostaRapportiCrash(true);

        expect(pref.scritture, [false, true, false]);
        expect(
          PlatformDispatcher.instance.onError,
          same(dopoPrimaAccensione),
          reason: 'gli handler si installano una volta sola',
        );
        final errore = StateError('di nuovo acceso');
        PlatformDispatcher.instance.onError!(errore, StackTrace.current);
        expect(finto.errori, [errore]);
      },
    );

    test(
      'in debug l\'interruttore salva la scelta ma non accende niente',
      () async {
        final finto = _CrashlyticsFinto();
        final pref = _PreferenzaFinta(spenti: true);
        await configuraCrashReporting(
          env: kEnvProd,
          web: false,
          debug: true,
          crashlytics: finto,
          preferenza: pref,
        );
        await impostaRapportiCrash(true);
        expect(pref.scritture, [false]);
        expect(finto.raccolta, [false, false]);
      },
    );

    test(
      'il controllo predefinito legge «accesi» dove non c\'è una scelta',
      () async {
        final controllo = ControlloRapportiCrashPredefinito(
          preferenza: _PreferenzaFinta(),
        );
        expect(await controllo.attivi(), isTrue);
      },
    );
  });

  group('l\'avvio vero usa questa regola', () {
    String codice(String path) => File(path)
        .readAsStringSync()
        .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '')
        .replaceAll(RegExp(r'//[^\n]*'), '');

    test(
      'main.dart chiama configuraCrashReporting con l\'ambiente risolto',
      () {
        final main = codice('lib/main.dart');
        expect(main.contains('configuraCrashReporting(env: env)'), isTrue);
        // Nessuna seconda regola scritta sul posto.
        expect(main.contains('setCrashlyticsCollectionEnabled'), isFalse);
        expect(main.contains('FlutterError.onError'), isFalse);
      },
    );

    test('la raccolta resta spenta di default nei file di piattaforma', () {
      // E' il codice ad accenderla: senza queste due righe, su Apple
      // l'assenza della chiave vorrebbe dire raccolta accesa anche in debug.
      final manifest = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();
      expect(
        RegExp(
          r'firebase_crashlytics_collection_enabled"\s*android:value="false"',
        ).hasMatch(manifest),
        isTrue,
      );
      final plist = File('ios/Runner/Info.plist').readAsStringSync();
      expect(
        RegExp(
          r'<key>FirebaseCrashlyticsCollectionEnabled</key>\s*<false/>',
        ).hasMatch(plist),
        isTrue,
      );
    });

    test('il manifesto della privacy iOS dichiara i dati di crash (#14)', () {
      // Da #82 la raccolta e' accesa in produzione: un manifesto che non la
      // dichiara contraddice cio' che l'app fa, e le etichette privacy di App
      // Store Connect si compilano a partire da qui. Nessun identificativo
      // utente viene associato ai rapporti (niente setUserIdentifier), quindi
      // i dati non sono legati all'identita'.
      final manifesto = File(
        'ios/Runner/PrivacyInfo.xcprivacy',
      ).readAsStringSync();
      for (final tipo in [
        'NSPrivacyCollectedDataTypeCrashData',
        'NSPrivacyCollectedDataTypeOtherDiagnosticData',
      ]) {
        expect(
          RegExp(
            '<string>$tipo</string>\\s*'
            '<key>NSPrivacyCollectedDataTypeLinked</key>\\s*<false/>\\s*'
            '<key>NSPrivacyCollectedDataTypeTracking</key>\\s*<false/>',
          ).hasMatch(manifesto),
          isTrue,
          reason: '$tipo non dichiarato, o dichiarato legato/tracciante',
        );
      }
      final conIdUtente = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .where((f) => codice(f.path).contains('setUserIdentifier'));
      expect(
        conIdUtente.map((f) => f.path),
        isEmpty,
        reason: 'con un id utente i dati di crash diventano LEGATI',
      );
    });
  });
}
