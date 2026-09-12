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
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/constants/environment.dart';
import 'package:fyp/core/diagnostics/crash_reporting.dart';

/// Crashlytics finto: registra solo cio' che la regola deve chiamare.
class _CrashlyticsFinto implements FirebaseCrashlytics {
  final List<bool> raccolta = <bool>[];
  final List<Object> errori = <Object>[];

  @override
  Future<void> setCrashlyticsCollectionEnabled(bool enabled) async =>
      raccolta.add(enabled);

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
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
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
    });

    tearDown(() {
      // Il framework di test pretende FlutterError.onError com'era.
      FlutterError.onError = flutterPrima;
      PlatformDispatcher.instance.onError = piattaformaPrima;
    });

    test('produzione: accesa, e i due handler portano gli errori', () async {
      final finto = _CrashlyticsFinto();
      await configuraCrashReporting(
        env: kEnvProd,
        web: false,
        debug: false,
        crashlytics: finto,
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

    test('debug: SPENTA esplicitamente, handler non toccati', () async {
      // Lo spegnimento e' esplicito perche' l'impostazione e' persistente:
      // una build profile installata prima l'avrebbe lasciata accesa.
      final finto = _CrashlyticsFinto();
      await configuraCrashReporting(
        env: kEnvProd,
        web: false,
        debug: true,
        crashlytics: finto,
      );
      expect(finto.raccolta, [false]);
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
      );
      expect(finto.raccolta, isEmpty, reason: 'il plugin su web non esiste');
      expect(FlutterError.onError, same(flutterPrima));
    });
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
  });
}
