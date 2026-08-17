import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/main.dart' show FantaYouPongApp;
import 'package:integration_test/integration_test.dart';

import 'support/firebase_options_beta_ios.dart';

const _traceMarker = '[market-trace] ';
const _emailEnvironmentKey = 'FYP_CORE_002_EMAIL';
const _passwordEnvironmentKey = 'FYP_CORE_002_PASSWORD';
const _expectedBetaUserId = 'beta-test-user-4';
const _firebaseOperationTimeout = Duration(seconds: 30);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('records one cold Market load through the production UI', (
    tester,
  ) async {
    const traceEnabled = bool.fromEnvironment('FYP_MARKET_TRACE');
    if (!traceEnabled) {
      throw StateError('CORE-002 market tracing must be enabled.');
    }

    final email = Platform.environment[_emailEnvironmentKey];
    final password = Platform.environment[_passwordEnvironmentKey];
    if (email == null ||
        email.trim().isEmpty ||
        password == null ||
        password.trim().isEmpty) {
      throw StateError('Required CORE-002 credentials are missing.');
    }

    final originalDebugPrint = debugPrint;
    final traceLines = <String>[];
    debugPrint = (message, {wrapWidth}) {
      originalDebugPrint(message, wrapWidth: wrapWidth);
      if (message == null) return;
      for (final line in const LineSplitter().convert(message)) {
        final markerIndex = line.indexOf(_traceMarker);
        if (markerIndex >= 0) {
          traceLines.add(line.substring(markerIndex));
        }
      }
    };

    FirebaseApp? firebaseApp;
    try {
      firebaseApp =
          await Firebase.initializeApp(
            options: core002BetaIosFirebaseOptions(),
          ).timeout(
            _firebaseOperationTimeout,
            onTimeout: () => throw TimeoutException(
              'CORE-002 Firebase initialization timed out.',
            ),
          );
      if (firebaseApp.options.projectId != core002BetaProjectId) {
        throw StateError('Unexpected Firebase project for CORE-002.');
      }

      final auth = FirebaseAuth.instanceFor(app: firebaseApp);
      final credential = await auth
          .signInWithEmailAndPassword(email: email, password: password)
          .timeout(
            _firebaseOperationTimeout,
            onTimeout: () => throw TimeoutException(
              'CORE-002 Firebase authentication timed out.',
            ),
          );
      if (credential.user?.uid != _expectedBetaUserId) {
        throw StateError('Unexpected CORE-002 beta test account.');
      }

      await tester.pumpWidget(const FantaYouPongApp());
      final market = find.text('Mercato');
      await _pumpUntil(
        tester,
        () => market.hitTestable().evaluate().isNotEmpty,
        description: 'the real Mercato destination to become hit-testable',
      );
      await tester.tap(market.hitTestable().first);
      await tester.pump();

      await _pumpUntil(tester, () {
        final records = _decodeTraceRecords(traceLines);
        _rejectFailedOrWarmTrace(records);
        final meaningful = _meaningfulRenders(records);
        if (meaningful.length > 1) {
          throw StateError('More than one meaningful Market render found.');
        }
        return meaningful.length == 1;
      }, description: 'one meaningful Market render');

      await tester.pump(const Duration(milliseconds: 250));
      final records = _decodeTraceRecords(traceLines);
      _validateCompletedColdTrace(records);
    } finally {
      debugPrint = originalDebugPrint;
      try {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      } finally {
        if (firebaseApp != null) {
          try {
            await FirebaseAuth.instanceFor(app: firebaseApp).signOut();
          } finally {
            await firebaseApp.delete();
          }
        }
      }
    }
  });
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  required String description,
  Duration timeout = const Duration(seconds: 30),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    if (condition()) return;
    await tester.pump(const Duration(milliseconds: 100));
  }
  throw TimeoutException('Timed out waiting for $description.');
}

List<Map<String, dynamic>> _decodeTraceRecords(List<String> lines) {
  return lines
      .map((line) {
        final decoded = jsonDecode(line.substring(_traceMarker.length));
        if (decoded is! Map) {
          throw const FormatException(
            'CORE-002 trace record is not an object.',
          );
        }
        return decoded.cast<String, dynamic>();
      })
      .toList(growable: false);
}

void _rejectFailedOrWarmTrace(List<Map<String, dynamic>> records) {
  if (records.any(
    (record) => record['event'] == 'error' || record['state'] == 'error',
  )) {
    throw StateError('CORE-002 Market trace contains an error.');
  }
  if (records.any((record) => record['temperature'] == 'warm')) {
    throw StateError('CORE-002 Market trace is not process-cold.');
  }
}

List<Map<String, dynamic>> _meaningfulRenders(
  List<Map<String, dynamic>> records,
) => records
    .where(
      (record) =>
          record['phase'] == 'rendering' &&
          record['operation'] == 'meaningfulRender',
    )
    .toList(growable: false);

void _validateCompletedColdTrace(List<Map<String, dynamic>> records) {
  _rejectFailedOrWarmTrace(records);
  final meaningful = _meaningfulRenders(records);
  if (meaningful.length != 1 ||
      meaningful.single['event'] != 'snapshot' ||
      !const {
        'initial',
        'alreadyCompleted',
      }.contains(meaningful.single['state'])) {
    throw StateError('CORE-002 Market trace has no valid terminal render.');
  }
  final hasColdCatalog = records.any(
    (record) =>
        record['phase'] == 'query' &&
        record['operation'] == 'firestoreCatalog' &&
        record['temperature'] == 'cold',
  );
  if (!hasColdCatalog) {
    throw StateError('CORE-002 Market trace has no cold catalog query.');
  }
}
