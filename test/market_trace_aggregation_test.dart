import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/diagnostics/market_trace_aggregation.dart';

String trace(Map<String, Object> values) =>
    'I/flutter (123): [market-trace] ${jsonEncode(values)}';

Map<String, Object> record({
  required String runId,
  required int sequence,
  required String phase,
  required String operation,
  required String event,
  required int elapsedMs,
  int? durationMs,
  int? totalElapsedMs,
  int? documentCount,
  int? athleteCount,
  String? temperature,
  String? source,
  String? state,
  String? errorCategory,
}) {
  return <String, Object>{
    'schemaVersion': 1,
    'runId': runId,
    'sequence': sequence,
    'phase': phase,
    'operation': operation,
    'event': event,
    'elapsedMs': elapsedMs,
    if (durationMs != null) 'durationMs': durationMs,
    if (totalElapsedMs != null) 'totalElapsedMs': totalElapsedMs,
    if (documentCount != null) 'documentCount': documentCount,
    if (athleteCount != null) 'athleteCount': athleteCount,
    if (temperature != null) 'temperature': temperature,
    if (source != null) 'source': source,
    if (state != null) 'state': state,
    if (errorCategory != null) 'errorCategory': errorCategory,
  };
}

List<String> completeRun(String runId, int totalElapsedMs) => <String>[
  trace(
    record(
      runId: runId,
      sequence: 1,
      phase: 'bloc',
      operation: 'loadMarketDraft',
      event: 'start',
      elapsedMs: 0,
    ),
  ),
  trace(
    record(
      runId: runId,
      sequence: 2,
      phase: 'query',
      operation: 'catalog',
      event: 'start',
      elapsedMs: 1,
    ),
  ),
  trace(
    record(
      runId: runId,
      sequence: 3,
      phase: 'query',
      operation: 'catalog',
      event: 'end',
      elapsedMs: totalElapsedMs - 2,
      durationMs: totalElapsedMs - 2,
      documentCount: 1,
      athleteCount: 2,
      temperature: 'cold',
      source: 'server',
    ),
  ),
  trace(
    record(
      runId: runId,
      sequence: 4,
      phase: 'bloc',
      operation: 'loadMarketDraft',
      event: 'end',
      elapsedMs: totalElapsedMs - 1,
      durationMs: totalElapsedMs - 1,
    ),
  ),
  trace(
    record(
      runId: runId,
      sequence: 5,
      phase: 'rendering',
      operation: 'meaningfulRender',
      event: 'snapshot',
      elapsedMs: totalElapsedMs,
      totalElapsedMs: totalElapsedMs,
      state: 'initial',
    ),
  ),
];

void main() {
  test(
    'ignores unrelated logcat lines and sorts records by run and sequence',
    () {
      final summary = MarketTraceAggregator.aggregate(<String>[
        'I/flutter (123): unrelated event',
        ...completeRun('run-b', 40).reversed,
        ...completeRun('run-a', 20).reversed,
      ]);

      expect(summary.runs.map((run) => run.runId), <String>['run-a', 'run-b']);
      expect(summary.runs.first.records.map((record) => record.sequence), <int>[
        1,
        2,
        3,
        4,
        5,
      ]);
    },
  );

  test('uses completed real measurements for nearest-rank P50 and P95', () {
    final lines = <String>[
      for (final value in <int>[10, 20, 30, 40, 50])
        ...completeRun('run-$value', value),
    ];

    final summary = MarketTraceAggregator.aggregate(lines);

    expect(summary.completedRuns, hasLength(5));
    expect(summary.p50TotalElapsedMs, 30);
    expect(summary.p95TotalElapsedMs, 50);
  });

  test(
    'reports unmatched catalog starts as incomplete without inventing a total',
    () {
      final summary = MarketTraceAggregator.aggregate(<String>[
        trace(
          record(
            runId: 'partial',
            sequence: 1,
            phase: 'query',
            operation: 'catalog',
            event: 'start',
            elapsedMs: 0,
          ),
        ),
        trace(
          record(
            runId: 'partial',
            sequence: 2,
            phase: 'rendering',
            operation: 'meaningfulRender',
            event: 'snapshot',
            elapsedMs: 18,
            state: 'initial',
          ),
        ),
      ]);

      final run = summary.runs.single;
      expect(run.isComplete, isFalse);
      expect(run.totalElapsedMs, isNull);
      expect(run.incompleteOperations, <String>['query.catalog']);
      expect(run.countObservations, isEmpty);
      expect(
        summary.toCsv(),
        contains(
          '"partial","incomplete","unavailable","","","","","unavailable","query.catalog"',
        ),
      );
    },
  );

  test(
    'matches repeated roster chunks in start order and errors close spans',
    () {
      final summary = MarketTraceAggregator.aggregate(<String>[
        trace(
          record(
            runId: 'chunks',
            sequence: 1,
            phase: 'query',
            operation: 'firestoreRosterPlayers',
            event: 'start',
            elapsedMs: 0,
          ),
        ),
        trace(
          record(
            runId: 'chunks',
            sequence: 2,
            phase: 'query',
            operation: 'firestoreRosterPlayers',
            event: 'start',
            elapsedMs: 1,
          ),
        ),
        trace(
          record(
            runId: 'chunks',
            sequence: 3,
            phase: 'query',
            operation: 'firestoreRosterPlayers',
            event: 'end',
            elapsedMs: 4,
            durationMs: 4,
            documentCount: 10,
            temperature: 'warm',
            source: 'cache',
          ),
        ),
        trace(
          record(
            runId: 'chunks',
            sequence: 4,
            phase: 'query',
            operation: 'firestoreRosterPlayers',
            event: 'error',
            elapsedMs: 8,
            durationMs: 7,
            errorCategory: 'unavailable',
          ),
        ),
        trace(
          record(
            runId: 'chunks',
            sequence: 5,
            phase: 'rendering',
            operation: 'meaningfulRender',
            event: 'snapshot',
            elapsedMs: 9,
            totalElapsedMs: 9,
            state: 'initial',
          ),
        ),
      ]);

      final run = summary.runs.single;
      expect(run.isComplete, isTrue);
      expect(run.operationDurations.map((span) => span.durationMs), <int>[
        4,
        7,
      ]);
      expect(run.incompleteOperations, isEmpty);
      expect(run.warmOperations, <String>['query.firestoreRosterPlayers']);
      expect(run.sourceObservations, <String>[
        'query.firestoreRosterPlayers=cache',
      ]);
    },
  );

  test('rejects malformed matching records and unknown keys', () {
    final cases = <Map<String, Object>>[
      <String, Object>{
        ...record(
          runId: 'bad',
          sequence: 1,
          phase: 'query',
          operation: 'catalog',
          event: 'start',
          elapsedMs: 0,
        ),
        'durationMs': -1,
      },
      <String, Object>{
        ...record(
          runId: 'bad',
          sequence: 1,
          phase: 'query',
          operation: 'catalog',
          event: 'start',
          elapsedMs: 0,
        ),
        'payload': 'private',
      },
      record(
        runId: 'bad',
        sequence: 1,
        phase: 'not-a-phase',
        operation: 'catalog',
        event: 'start',
        elapsedMs: 0,
      ),
    ];

    for (final value in cases) {
      expect(
        () => MarketTraceAggregator.aggregate(<String>[trace(value)]),
        throwsFormatException,
      );
    }
  });

  test(
    'preserves multi-layer count observations without summing populations',
    () {
      final summary = MarketTraceAggregator.aggregate(<String>[
        trace(
          record(
            runId: 'counts',
            sequence: 1,
            phase: 'bloc',
            operation: 'loadMarketDraft',
            event: 'start',
            elapsedMs: 0,
          ),
        ),
        trace(
          record(
            runId: 'counts',
            sequence: 2,
            phase: 'query',
            operation: 'userRoster',
            event: 'start',
            elapsedMs: 1,
          ),
        ),
        trace(
          record(
            runId: 'counts',
            sequence: 3,
            phase: 'query',
            operation: 'userRoster',
            event: 'end',
            elapsedMs: 3,
            durationMs: 2,
            athleteCount: 3,
          ),
        ),
        trace(
          record(
            runId: 'counts',
            sequence: 4,
            phase: 'mapping',
            operation: 'rosterIdSelection',
            event: 'start',
            elapsedMs: 4,
          ),
        ),
        trace(
          record(
            runId: 'counts',
            sequence: 5,
            phase: 'mapping',
            operation: 'rosterIdSelection',
            event: 'end',
            elapsedMs: 5,
            durationMs: 1,
            athleteCount: 3,
          ),
        ),
        trace(
          record(
            runId: 'counts',
            sequence: 6,
            phase: 'query',
            operation: 'firestoreRosterPlayers',
            event: 'start',
            elapsedMs: 6,
          ),
        ),
        trace(
          record(
            runId: 'counts',
            sequence: 7,
            phase: 'query',
            operation: 'firestoreRosterPlayers',
            event: 'end',
            elapsedMs: 8,
            durationMs: 2,
            documentCount: 3,
            athleteCount: 3,
          ),
        ),
        trace(
          record(
            runId: 'counts',
            sequence: 8,
            phase: 'mapping',
            operation: 'playerDeserialization',
            event: 'start',
            elapsedMs: 9,
          ),
        ),
        trace(
          record(
            runId: 'counts',
            sequence: 9,
            phase: 'mapping',
            operation: 'playerDeserialization',
            event: 'end',
            elapsedMs: 10,
            durationMs: 1,
            athleteCount: 3,
          ),
        ),
        trace(
          record(
            runId: 'counts',
            sequence: 10,
            phase: 'bloc',
            operation: 'loadMarketDraft',
            event: 'end',
            elapsedMs: 11,
            durationMs: 11,
            athleteCount: 3,
          ),
        ),
        trace(
          record(
            runId: 'counts',
            sequence: 11,
            phase: 'rendering',
            operation: 'meaningfulRender',
            event: 'snapshot',
            elapsedMs: 12,
            totalElapsedMs: 12,
            athleteCount: 3,
            state: 'initial',
          ),
        ),
      ]);

      expect(
        summary.toCsv(),
        '''"runId","status","totalElapsedMs","operationDurationsMs","coldObservations","warmObservations","sourceObservations","countObservations","incompleteOperations"
"counts","complete","12","query.userRoster=2;mapping.rosterIdSelection=1;query.firestoreRosterPlayers=2;mapping.playerDeserialization=1;bloc.loadMarketDraft=11","","","","3:query.userRoster.end=athletes:3;5:mapping.rosterIdSelection.end=athletes:3;7:query.firestoreRosterPlayers.end=documents:3,athletes:3;9:mapping.playerDeserialization.end=athletes:3;10:bloc.loadMarketDraft.end=athletes:3;11:rendering.meaningfulRender.snapshot=athletes:3",""
''',
      );
      expect(summary.toMarkdown(), '''# Market trace summary

| Metric | Value |
| --- | --- |
| Completed runs | 1 |
| Incomplete runs | 0 |
| P50 total elapsed ms | 12 |
| P95 total elapsed ms | 12 |

## Runs

| Run | Status | Total ms | Operation durations ms | Cold | Warm | Sources | Count observations | Incomplete operations |
| --- | --- | ---: | --- | --- | --- | --- | --- | --- |
| counts | complete | 12 | query.userRoster=2;mapping.rosterIdSelection=1;query.firestoreRosterPlayers=2;mapping.playerDeserialization=1;bloc.loadMarketDraft=11 |  |  |  | 3:query.userRoster.end=athletes:3;5:mapping.rosterIdSelection.end=athletes:3;7:query.firestoreRosterPlayers.end=documents:3,athletes:3;9:mapping.playerDeserialization.end=athletes:3;10:bloc.loadMarketDraft.end=athletes:3;11:rendering.meaningfulRender.snapshot=athletes:3 |  |
''');
    },
  );

  test('renders unavailable percentiles and deterministic empty output', () {
    final summary = MarketTraceAggregator.aggregate(const <String>[]);

    expect(summary.p50TotalElapsedMs, isNull);
    expect(summary.p95TotalElapsedMs, isNull);
    expect(summary.toCsv(), startsWith('"runId","status"'));
    expect(
      summary.toMarkdown(),
      contains('P50 total elapsed ms | unavailable'),
    );
  });
}
