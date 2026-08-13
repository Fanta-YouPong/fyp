import 'dart:convert';
import 'dart:io';

import 'package:fyp/core/diagnostics/market_trace_aggregation.dart';

const _marker = '[market-trace] ';
const _requiredPhases = <String>{
  'auth',
  'entitlement',
  'query',
  'indices',
  'mapping',
  'bloc',
  'rendering',
};

Future<String> collectTestLabResults(
  String rootPath, {
  required int expectedRuns,
}) async {
  if (expectedRuns <= 0) {
    throw ArgumentError.value(expectedRuns, 'expectedRuns');
  }
  final root = Directory(rootPath);
  if (!await root.exists()) {
    throw const FormatException('Result directory is missing.');
  }

  final records = <_RawRecord>[];
  final files = await root
      .list(recursive: true, followLinks: false)
      .where((entity) => entity is File)
      .cast<File>()
      .toList();
  files.sort((left, right) => left.path.compareTo(right.path));
  for (final file in files) {
    final text = utf8.decode(await file.readAsBytes(), allowMalformed: true);
    for (final line in const LineSplitter().convert(text)) {
      final markerIndex = line.indexOf(_marker);
      if (markerIndex < 0) continue;
      final encoded = line.substring(markerIndex + _marker.length).trim();
      final decoded = jsonDecode(encoded);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Market trace record must be an object.');
      }
      final runId = decoded['runId'];
      final sequence = decoded['sequence'];
      if (runId is! String || sequence is! int) {
        throw const FormatException('Market trace identity is invalid.');
      }
      records.add(_RawRecord(runId, sequence, decoded));
    }
  }
  if (records.isEmpty) {
    throw const FormatException('No market trace records found.');
  }

  records.sort((left, right) {
    final runOrder = left.runId.compareTo(right.runId);
    return runOrder != 0 ? runOrder : left.sequence.compareTo(right.sequence);
  });
  final canonicalLines = records
      .map((record) => '$_marker${jsonEncode(_sortedMap(record.value))}')
      .toList(growable: false);
  final summary = MarketTraceAggregator.aggregate(canonicalLines);
  if (summary.runs.length != expectedRuns) {
    throw FormatException(
      'Expected $expectedRuns runs, found ${summary.runs.length}.',
    );
  }

  for (final run in summary.runs) {
    if (!run.isComplete || run.incompleteOperations.isNotEmpty) {
      throw FormatException('Incomplete trace run ${run.runId}.');
    }
    final raw = records.where((record) => record.runId == run.runId).toList();
    final phases = raw
        .map((record) => record.value['phase'])
        .whereType<String>()
        .toSet();
    if (!phases.containsAll(_requiredPhases)) {
      throw FormatException('Missing trace phase in run ${run.runId}.');
    }
    final meaningful = raw
        .where((record) => record.value['operation'] == 'meaningfulRender')
        .toList();
    if (meaningful.length != 1 ||
        meaningful.single.value['event'] != 'snapshot' ||
        !const {
          'initial',
          'alreadyCompleted',
        }.contains(meaningful.single.value['state'])) {
      throw FormatException('Invalid meaningful render in run ${run.runId}.');
    }
    if (run.coldOperations.isEmpty || run.warmOperations.isNotEmpty) {
      throw FormatException('Trace run ${run.runId} is not exclusively cold.');
    }
  }
  return '${canonicalLines.join('\n')}\n';
}

Map<String, Object?> _sortedMap(Map<String, dynamic> value) {
  final keys = value.keys.toList()..sort();
  return <String, Object?>{for (final key in keys) key: value[key]};
}

class _RawRecord {
  const _RawRecord(this.runId, this.sequence, this.value);
  final String runId;
  final int sequence;
  final Map<String, dynamic> value;
}

Future<void> main(List<String> arguments) async {
  if (arguments.length != 5 ||
      arguments[1] != '--expected-runs' ||
      arguments[3] != '--output') {
    stderr.writeln(
      'Usage: dart run tool/core_002_collect_testlab_results.dart <result-directory> --expected-runs <count> --output <marker-log>',
    );
    exitCode = 64;
    return;
  }
  final expectedRuns = int.tryParse(arguments[2]);
  if (expectedRuns == null) {
    stderr.writeln('Invalid --expected-runs value.');
    exitCode = 64;
    return;
  }
  final output = File(arguments[4]);
  try {
    final collected = await collectTestLabResults(
      arguments[0],
      expectedRuns: expectedRuns,
    );
    await output.writeAsString(collected, flush: true);
  } catch (error) {
    if (await output.exists()) await output.delete();
    stderr.writeln(
      'CORE-002 Test Lab collection failed: ${error.runtimeType}.',
    );
    exitCode = 1;
  }
}
