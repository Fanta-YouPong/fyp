import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/diagnostics/market_load_trace.dart';

class _FakeClock {
  var _micros = 0;
  var calls = 0;

  int call() {
    calls++;
    return _micros;
  }

  void advance(Duration duration) {
    _micros += duration.inMicroseconds;
  }
}

Map<String, dynamic> _record(String line) {
  return jsonDecode(line.substring('[market-trace] '.length))
      as Map<String, dynamic>;
}

void main() {
  test(
    'disabled activation writes nothing and does not create a run or read time',
    () {
      final records = <String>[];
      final clock = _FakeClock();
      final trace = MarketLoadTrace.fromEnvironment(
        enabled: false,
        nowMicros: clock.call,
        writeLine: records.add,
      );

      trace
          .start(MarketTracePhase.query, MarketTraceOperation.catalog)
          .end(athleteCount: 1400, source: MarketTraceSource.server);

      expect(trace.runId, isNull);
      expect(records, isEmpty);
      expect(clock.calls, 0);
    },
  );

  test('default activation writes no records without the true define', () {
    final records = <String>[];
    final clock = _FakeClock();
    final trace = MarketLoadTrace.fromEnvironment(
      nowMicros: clock.call,
      writeLine: records.add,
    );

    trace.start(MarketTracePhase.query, MarketTraceOperation.catalog);

    expect(records, isEmpty);
    expect(clock.calls, 0);
  });

  test('enabled span writes ordered fixed-schema start and end records', () {
    final records = <String>[];
    final clock = _FakeClock();
    final trace = MarketLoadTrace.enabledForTest(
      runId: 'run-1',
      nowMicros: clock.call,
      writeLine: records.add,
    );

    final span = trace.start(
      MarketTracePhase.query,
      MarketTraceOperation.catalog,
    );
    clock.advance(const Duration(milliseconds: 12));
    span.end(athleteCount: 1400, source: MarketTraceSource.server);

    expect(records, hasLength(2));
    expect(records, everyElement(startsWith('[market-trace] ')));
    final start = _record(records.first);
    final end = _record(records.last);
    const approvedKeys = {
      'schemaVersion',
      'runId',
      'sequence',
      'phase',
      'operation',
      'event',
      'elapsedMs',
      'durationMs',
      'totalElapsedMs',
      'documentCount',
      'athleteCount',
      'temperature',
      'source',
      'state',
      'errorCategory',
    };

    expect(start.keys.every(approvedKeys.contains), isTrue);
    expect(end.keys.every(approvedKeys.contains), isTrue);
    expect(start, {
      'schemaVersion': 1,
      'runId': 'run-1',
      'sequence': 1,
      'phase': 'query',
      'operation': 'catalog',
      'event': 'start',
      'elapsedMs': 0,
    });
    expect(end['sequence'], 2);
    expect(end['event'], 'end');
    expect(end['elapsedMs'], 12);
    expect(end['durationMs'], 12);
    expect(end['athleteCount'], 1400);
    expect(end['source'], 'server');
  });

  test('error records use a fixed category and monotonic duration', () {
    final records = <String>[];
    final clock = _FakeClock();
    final trace = MarketLoadTrace.enabledForTest(
      runId: 'run-1',
      nowMicros: clock.call,
      writeLine: records.add,
    );

    final span = trace.start(
      MarketTracePhase.query,
      MarketTraceOperation.userRoster,
    );
    clock.advance(const Duration(milliseconds: 7));
    span.error(MarketTraceErrorCategory.unavailable);

    final error = _record(records.last);
    expect(error['event'], 'error');
    expect(error['elapsedMs'], 7);
    expect(error['durationMs'], 7);
    expect(error['errorCategory'], 'unavailable');
    expect(jsonEncode(error), isNot(contains('user@example.com')));
    expect(jsonEncode(error), isNot(contains('raw exception message')));
  });
}
