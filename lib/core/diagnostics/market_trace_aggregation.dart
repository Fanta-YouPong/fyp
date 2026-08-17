import 'dart:collection';
import 'dart:convert';

/// A validated, payload-free record emitted by [MarketLoadTrace].
class MarketTraceRecord {
  const MarketTraceRecord({
    required this.runId,
    required this.sequence,
    required this.phase,
    required this.operation,
    required this.event,
    required this.elapsedMs,
    this.durationMs,
    this.totalElapsedMs,
    this.documentCount,
    this.athleteCount,
    this.temperature,
    this.source,
  });

  final String runId;
  final int sequence;
  final String phase;
  final String operation;
  final String event;
  final int elapsedMs;
  final int? durationMs;
  final int? totalElapsedMs;
  final int? documentCount;
  final int? athleteCount;
  final String? temperature;
  final String? source;

  String get operationName => '$phase.$operation';
}

/// An observed, completed span. Its duration comes directly from the trace.
class MarketTraceOperationDuration {
  const MarketTraceOperationDuration({
    required this.phase,
    required this.operation,
    required this.durationMs,
  });

  final String phase;
  final String operation;
  final int durationMs;

  String get name => '$phase.$operation';
}

/// One supplied aggregate count, retained without inferring a population total.
class MarketTraceCountObservation {
  const MarketTraceCountObservation({
    required this.sequence,
    required this.phase,
    required this.operation,
    required this.event,
    this.documentCount,
    this.athleteCount,
  });

  final int sequence;
  final String phase;
  final String operation;
  final String event;
  final int? documentCount;
  final int? athleteCount;

  String get operationName => '$phase.$operation';

  String toDisplay() {
    final counts = <String>[
      if (documentCount != null) 'documents:$documentCount',
      if (athleteCount != null) 'athletes:$athleteCount',
    ];
    return '$sequence:$operationName.$event=${counts.join(',')}';
  }
}

/// One Market load reconstructed from records carrying the same run id.
class MarketTraceRun {
  MarketTraceRun._({
    required this.runId,
    required List<MarketTraceRecord> records,
    required List<MarketTraceOperationDuration> operationDurations,
    required List<String> incompleteOperations,
    required this.totalElapsedMs,
    required List<String> coldOperations,
    required List<String> warmOperations,
    required List<String> sourceObservations,
    required List<MarketTraceCountObservation> countObservations,
  }) : records = List<MarketTraceRecord>.unmodifiable(records),
       operationDurations = List<MarketTraceOperationDuration>.unmodifiable(
         operationDurations,
       ),
       incompleteOperations = List<String>.unmodifiable(incompleteOperations),
       coldOperations = List<String>.unmodifiable(coldOperations),
       warmOperations = List<String>.unmodifiable(warmOperations),
       sourceObservations = List<String>.unmodifiable(sourceObservations),
       countObservations = List<MarketTraceCountObservation>.unmodifiable(
         countObservations,
       );

  final String runId;
  final List<MarketTraceRecord> records;
  final List<MarketTraceOperationDuration> operationDurations;
  final List<String> incompleteOperations;
  final int? totalElapsedMs;
  final List<String> coldOperations;
  final List<String> warmOperations;
  final List<String> sourceObservations;
  final List<MarketTraceCountObservation> countObservations;

  /// A load is complete only after a meaningful render reported its total and
  /// every opened span was closed by an end or error event.
  bool get isComplete => totalElapsedMs != null && incompleteOperations.isEmpty;
}

/// Deterministic, local-only summary of parsed Market trace runs.
class MarketTraceSummary {
  MarketTraceSummary._(List<MarketTraceRun> runs)
    : runs = List<MarketTraceRun>.unmodifiable(runs);

  final List<MarketTraceRun> runs;

  List<MarketTraceRun> get completedRuns =>
      List<MarketTraceRun>.unmodifiable(runs.where((run) => run.isComplete));

  List<MarketTraceRun> get incompleteRuns =>
      List<MarketTraceRun>.unmodifiable(runs.where((run) => !run.isComplete));

  int? get p50TotalElapsedMs => _nearestRank(
    completedRuns.map((run) => run.totalElapsedMs!).toList(growable: false),
    0.50,
  );

  int? get p95TotalElapsedMs => _nearestRank(
    completedRuns.map((run) => run.totalElapsedMs!).toList(growable: false),
    0.95,
  );

  /// Renders a stable, spreadsheet-friendly local export with no raw traces.
  String toCsv() {
    final rows = <List<String>>[
      <String>[
        'runId',
        'status',
        'totalElapsedMs',
        'operationDurationsMs',
        'coldObservations',
        'warmObservations',
        'sourceObservations',
        'countObservations',
        'incompleteOperations',
      ],
      for (final run in runs)
        <String>[
          run.runId,
          run.isComplete ? 'complete' : 'incomplete',
          _display(run.totalElapsedMs),
          run.operationDurations
              .map((span) => '${span.name}=${span.durationMs}')
              .join(';'),
          run.coldOperations.join(';'),
          run.warmOperations.join(';'),
          run.sourceObservations.join(';'),
          _displayCountObservations(run.countObservations),
          run.incompleteOperations.join(';'),
        ],
    ];
    return '${rows.map((row) => row.map(_csvCell).join(',')).join('\n')}\n';
  }

  /// Renders a stable human-readable local export with no raw trace payload.
  String toMarkdown() {
    final buffer = StringBuffer()
      ..writeln('# Market trace summary')
      ..writeln()
      ..writeln('| Metric | Value |')
      ..writeln('| --- | --- |')
      ..writeln('| Completed runs | ${completedRuns.length} |')
      ..writeln('| Incomplete runs | ${incompleteRuns.length} |')
      ..writeln('| P50 total elapsed ms | ${_display(p50TotalElapsedMs)} |')
      ..writeln('| P95 total elapsed ms | ${_display(p95TotalElapsedMs)} |')
      ..writeln()
      ..writeln('## Runs')
      ..writeln()
      ..writeln(
        '| Run | Status | Total ms | Operation durations ms | Cold | Warm | Sources | Count observations | Incomplete operations |',
      )
      ..writeln('| --- | --- | ---: | --- | --- | --- | --- | --- | --- |');
    for (final run in runs) {
      buffer.writeln(
        '| ${_markdownCell(run.runId)} | ${run.isComplete ? 'complete' : 'incomplete'} | ${_display(run.totalElapsedMs)} | ${_markdownCell(run.operationDurations.map((span) => '${span.name}=${span.durationMs}').join(';'))} | ${_markdownCell(run.coldOperations.join(';'))} | ${_markdownCell(run.warmOperations.join(';'))} | ${_markdownCell(run.sourceObservations.join(';'))} | ${_markdownCell(_displayCountObservations(run.countObservations))} | ${_markdownCell(run.incompleteOperations.join(';'))} |',
      );
    }
    return buffer.toString();
  }
}

/// Parses raw Flutter/logcat lines and aggregates them without I/O.
class MarketTraceAggregator {
  const MarketTraceAggregator._();

  static const _marker = '[market-trace] ';
  static const _approvedKeys = <String>{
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
  static const _phases = <String>{
    'auth',
    'entitlement',
    'query',
    'indices',
    'mapping',
    'bloc',
    'rendering',
  };
  static const _operations = <String>{
    'route',
    'session',
    'gate',
    'appMode',
    'loadMarketDraft',
    'userRoster',
    'catalog',
    'rosterCompleted',
    'firestoreUser',
    'firestoreRosterPlayers',
    'firestoreCatalog',
    'rosterIdSelection',
    'playerDeserialization',
    'catalogDeserialization',
    'rosterCompletedMapping',
    'blocTransition',
    'pageEntry',
    'meaningfulRender',
  };
  static const _events = <String>{'start', 'end', 'error', 'snapshot'};
  static const _temperatures = <String>{'cold', 'warm'};
  static const _sources = <String>{'cache', 'server'};
  static const _states = <String>{
    'authenticated',
    'notAuthenticated',
    'notPresentInPath',
    'normal',
    'readOnly',
    'maintenance',
    'emergencyLock',
    'unknown',
    'notExposedByClientSdk',
    'loading',
    'initial',
    'alreadyCompleted',
    'error',
    'loadError',
  };
  static const _errorCategories = <String>{
    'unknown',
    'timeout',
    'unavailable',
    'permissionDenied',
    'unauthenticated',
    'cancelled',
    'invalidArgument',
    'deadlineExceeded',
    'notFound',
    'alreadyExists',
    'resourceExhausted',
    'failedPrecondition',
    'aborted',
    'outOfRange',
    'unimplemented',
    'internal',
    'dataLoss',
  };

  static MarketTraceSummary aggregate(Iterable<String> lines) {
    final byRun = SplayTreeMap<String, List<MarketTraceRecord>>();
    var lineNumber = 0;
    for (final line in lines) {
      lineNumber++;
      final markerIndex = line.indexOf(_marker);
      if (markerIndex < 0) continue;
      final record = _parseRecord(
        line.substring(markerIndex + _marker.length),
        lineNumber,
      );
      byRun.putIfAbsent(record.runId, () => <MarketTraceRecord>[]).add(record);
    }

    final runs = <MarketTraceRun>[];
    for (final entry in byRun.entries) {
      final records = entry.value
        ..sort((left, right) => left.sequence.compareTo(right.sequence));
      for (var index = 1; index < records.length; index++) {
        if (records[index - 1].sequence == records[index].sequence) {
          throw FormatException('Duplicate sequence for run ${entry.key}');
        }
      }
      runs.add(_aggregateRun(entry.key, records));
    }
    return MarketTraceSummary._(runs);
  }

  static MarketTraceRecord _parseRecord(String encoded, int lineNumber) {
    Object? decoded;
    try {
      decoded = jsonDecode(encoded);
    } on FormatException {
      throw FormatException('Invalid market trace JSON at line $lineNumber');
    }
    if (decoded is! Map<String, dynamic>) {
      throw FormatException(
        'Market trace must be an object at line $lineNumber',
      );
    }
    final value = decoded;
    for (final key in value.keys) {
      if (!_approvedKeys.contains(key)) {
        throw FormatException(
          'Unapproved market trace key at line $lineNumber',
        );
      }
    }
    final schemaVersion = _requiredInt(value, 'schemaVersion', lineNumber);
    if (schemaVersion != 1) {
      throw FormatException(
        'Unsupported market trace schema at line $lineNumber',
      );
    }
    final runId = _requiredString(value, 'runId', lineNumber);
    if (runId.isEmpty) {
      throw FormatException('Empty run id at line $lineNumber');
    }
    final sequence = _requiredNonNegativeInt(value, 'sequence', lineNumber);
    if (sequence == 0) {
      throw FormatException('Invalid sequence at line $lineNumber');
    }
    final phase = _closedRequired(value, 'phase', _phases, lineNumber);
    final operation = _closedRequired(
      value,
      'operation',
      _operations,
      lineNumber,
    );
    final event = _closedRequired(value, 'event', _events, lineNumber);
    final elapsedMs = _requiredNonNegativeInt(value, 'elapsedMs', lineNumber);
    final durationMs = _optionalNonNegativeInt(value, 'durationMs', lineNumber);
    final totalElapsedMs = _optionalNonNegativeInt(
      value,
      'totalElapsedMs',
      lineNumber,
    );
    final documentCount = _optionalNonNegativeInt(
      value,
      'documentCount',
      lineNumber,
    );
    final athleteCount = _optionalNonNegativeInt(
      value,
      'athleteCount',
      lineNumber,
    );
    final temperature = _optionalClosed(
      value,
      'temperature',
      _temperatures,
      lineNumber,
    );
    final source = _optionalClosed(value, 'source', _sources, lineNumber);
    _optionalClosed(value, 'state', _states, lineNumber);
    final errorCategory = _optionalClosed(
      value,
      'errorCategory',
      _errorCategories,
      lineNumber,
    );
    _validateEventShape(
      event: event,
      durationMs: durationMs,
      totalElapsedMs: totalElapsedMs,
      documentCount: documentCount,
      athleteCount: athleteCount,
      errorCategory: errorCategory,
      lineNumber: lineNumber,
    );
    if (totalElapsedMs != null &&
        (event != 'snapshot' ||
            phase != 'rendering' ||
            operation != 'meaningfulRender')) {
      throw FormatException(
        'Invalid total duration observation at line $lineNumber',
      );
    }
    return MarketTraceRecord(
      runId: runId,
      sequence: sequence,
      phase: phase,
      operation: operation,
      event: event,
      elapsedMs: elapsedMs,
      durationMs: durationMs,
      totalElapsedMs: totalElapsedMs,
      documentCount: documentCount,
      athleteCount: athleteCount,
      temperature: temperature,
      source: source,
    );
  }

  static void _validateEventShape({
    required String event,
    required int? durationMs,
    required int? totalElapsedMs,
    required int? documentCount,
    required int? athleteCount,
    required String? errorCategory,
    required int lineNumber,
  }) {
    final hasCounts = documentCount != null || athleteCount != null;
    if (event == 'start' &&
        (durationMs != null ||
            totalElapsedMs != null ||
            hasCounts ||
            errorCategory != null)) {
      throw FormatException('Invalid start record at line $lineNumber');
    }
    if (event == 'end' &&
        (durationMs == null ||
            totalElapsedMs != null ||
            errorCategory != null)) {
      throw FormatException('Invalid end record at line $lineNumber');
    }
    if (event == 'error' &&
        (durationMs == null ||
            totalElapsedMs != null ||
            errorCategory == null)) {
      throw FormatException('Invalid error record at line $lineNumber');
    }
    if (event == 'snapshot' && (durationMs != null || errorCategory != null)) {
      throw FormatException('Invalid snapshot record at line $lineNumber');
    }
  }

  static MarketTraceRun _aggregateRun(
    String runId,
    List<MarketTraceRecord> records,
  ) {
    final openSpans = <String, Queue<MarketTraceRecord>>{};
    final durations = <MarketTraceOperationDuration>[];
    final cold = <String>[];
    final warm = <String>[];
    final sources = <String>[];
    final countObservations = <MarketTraceCountObservation>[];
    int? totalElapsedMs;

    for (final record in records) {
      final name = record.operationName;
      if (record.temperature == 'cold') {
        _addUnique(cold, name);
      }
      if (record.temperature == 'warm') {
        _addUnique(warm, name);
      }
      if (record.source != null) {
        _addUnique(sources, '$name=${record.source}');
      }
      if (record.documentCount != null || record.athleteCount != null) {
        countObservations.add(
          MarketTraceCountObservation(
            sequence: record.sequence,
            phase: record.phase,
            operation: record.operation,
            event: record.event,
            documentCount: record.documentCount,
            athleteCount: record.athleteCount,
          ),
        );
      }
      if (record.totalElapsedMs != null) totalElapsedMs = record.totalElapsedMs;

      final queue = openSpans.putIfAbsent(name, Queue<MarketTraceRecord>.new);
      if (record.event == 'start') {
        queue.add(record);
      } else if (record.event == 'end' || record.event == 'error') {
        if (queue.isEmpty) {
          throw FormatException(
            'Unmatched ${record.event} for $name in run $runId',
          );
        }
        queue.removeFirst();
        durations.add(
          MarketTraceOperationDuration(
            phase: record.phase,
            operation: record.operation,
            durationMs: record.durationMs!,
          ),
        );
      }
    }
    final unmatchedStarts =
        openSpans.values.expand((queue) => queue).toList(growable: false)
          ..sort((left, right) => left.sequence.compareTo(right.sequence));
    final incomplete = unmatchedStarts
        .map((record) => record.operationName)
        .toList(growable: false);
    return MarketTraceRun._(
      runId: runId,
      records: records,
      operationDurations: durations,
      incompleteOperations: incomplete,
      totalElapsedMs: totalElapsedMs,
      coldOperations: cold,
      warmOperations: warm,
      sourceObservations: sources,
      countObservations: countObservations,
    );
  }

  static int _requiredInt(
    Map<String, dynamic> value,
    String key,
    int lineNumber,
  ) {
    final result = value[key];
    if (result is! int) {
      throw FormatException('Invalid $key at line $lineNumber');
    }
    return result;
  }

  static int _requiredNonNegativeInt(
    Map<String, dynamic> value,
    String key,
    int lineNumber,
  ) {
    final result = _requiredInt(value, key, lineNumber);
    if (result < 0) throw FormatException('Negative $key at line $lineNumber');
    return result;
  }

  static int? _optionalNonNegativeInt(
    Map<String, dynamic> value,
    String key,
    int lineNumber,
  ) {
    if (!value.containsKey(key)) {
      return null;
    }
    return _requiredNonNegativeInt(value, key, lineNumber);
  }

  static String _requiredString(
    Map<String, dynamic> value,
    String key,
    int lineNumber,
  ) {
    final result = value[key];
    if (result is! String) {
      throw FormatException('Invalid $key at line $lineNumber');
    }
    return result;
  }

  static String _closedRequired(
    Map<String, dynamic> value,
    String key,
    Set<String> allowed,
    int lineNumber,
  ) {
    final result = _requiredString(value, key, lineNumber);
    if (!allowed.contains(result)) {
      throw FormatException('Unknown $key at line $lineNumber');
    }
    return result;
  }

  static String? _optionalClosed(
    Map<String, dynamic> value,
    String key,
    Set<String> allowed,
    int lineNumber,
  ) {
    if (!value.containsKey(key)) return null;
    return _closedRequired(value, key, allowed, lineNumber);
  }
}

int? _nearestRank(List<int> values, double percentile) {
  if (values.isEmpty) return null;
  final sorted = List<int>.of(values)..sort();
  final index = (percentile * sorted.length).ceil() - 1;
  return sorted[index];
}

void _addUnique(List<String> values, String value) {
  if (!values.contains(value)) values.add(value);
}

String _display(int? value) => value?.toString() ?? 'unavailable';

String _displayCountObservations(
  List<MarketTraceCountObservation> observations,
) => observations.isEmpty
    ? 'unavailable'
    : observations.map((observation) => observation.toDisplay()).join(';');

String _csvCell(String value) => '"${value.replaceAll('"', '""')}"';

String _markdownCell(String value) =>
    value.replaceAll('\\', '\\\\').replaceAll('|', '\\|').replaceAll('\n', ' ');
