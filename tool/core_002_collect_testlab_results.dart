import 'dart:convert';
import 'dart:io';

import 'package:fyp/core/diagnostics/market_trace_aggregation.dart';

const _marker = '[market-trace] ';
const _defaultMaxFileBytes = 32 * 1024 * 1024;
const _defaultMaxLineBytes = 256 * 1024;
const _maxManifestBytes = 1024 * 1024;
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
  List<ExecutionManifestRow>? executions,
  int maxFileBytes = _defaultMaxFileBytes,
  int maxLineBytes = _defaultMaxLineBytes,
}) async {
  if (expectedRuns <= 0) {
    throw ArgumentError.value(expectedRuns, 'expectedRuns');
  }
  if (maxFileBytes <= 0 || maxLineBytes <= 0) {
    throw ArgumentError('Stream limits must be positive.');
  }
  final root = Directory(rootPath);
  if (!await root.exists()) {
    throw const FormatException('Result directory is missing.');
  }
  final rootCanonical = await root.resolveSymbolicLinks();
  final executionDirectories = executions == null
      ? null
      : await _resolveExecutionDirectories(
          rootCanonical,
          executions,
          expectedRuns,
        );

  final recordsByIdentity = <String, _RawRecord>{};
  final files = await Directory(rootCanonical)
      .list(recursive: true, followLinks: false)
      .where((entity) => entity is File)
      .cast<File>()
      .toList();
  files.sort((left, right) => left.path.compareTo(right.path));
  for (final file in files) {
    final stat = await file.stat();
    if (stat.size > maxFileBytes) {
      throw const FormatException('Result file exceeds safety limit.');
    }
    final fileRecords = await _streamTextRecords(
      file,
      maxFileBytes,
      maxLineBytes,
    );
    if (fileRecords == null) continue;
    _ExecutionDirectory? owningExecution;
    if (fileRecords.isNotEmpty && executionDirectories != null) {
      final fileCanonical = await file.resolveSymbolicLinks();
      final matches = executionDirectories
          .where(
            (execution) => _isWithin(fileCanonical, execution.canonicalPath),
          )
          .toList();
      if (matches.length != 1) {
        throw const FormatException(
          'Marker-bearing file is outside its manifest result directory.',
        );
      }
      owningExecution = matches.single;
    }
    final identitiesInFile = <String>{};
    for (final record in fileRecords) {
      final identity = '${record.runId}\u0000${record.sequence}';
      if (!identitiesInFile.add(identity)) {
        throw FormatException(
          'Duplicate market trace sequence within ${file.path}.',
        );
      }
      final previous = recordsByIdentity[identity];
      if (previous == null) {
        recordsByIdentity[identity] = record;
      } else if (previous.encoded != record.encoded) {
        throw FormatException(
          'Conflicting market trace sequence for ${record.runId}.',
        );
      }
      owningExecution?.runIds.add(record.runId);
    }
  }
  if (executionDirectories != null) {
    final claimedRunIds = <String>{};
    for (final execution in executionDirectories) {
      if (execution.runIds.length != 1) {
        throw FormatException(
          'Manifest result directory ${execution.row.resultsDir} must contain exactly one run.',
        );
      }
      if (!claimedRunIds.add(execution.runIds.single)) {
        throw const FormatException(
          'A runId is claimed by multiple manifest rows.',
        );
      }
    }
    if (claimedRunIds.length != expectedRuns) {
      throw FormatException(
        'Expected $expectedRuns manifest-bound runs, found ${claimedRunIds.length}.',
      );
    }
  }
  final records = recordsByIdentity.values.toList();
  if (records.isEmpty) {
    throw const FormatException('No market trace records found.');
  }

  records.sort((left, right) {
    final runOrder = left.runId.compareTo(right.runId);
    return runOrder != 0 ? runOrder : left.sequence.compareTo(right.sequence);
  });
  String? currentRunId;
  var expectedSequence = 1;
  for (final record in records) {
    if (record.runId != currentRunId) {
      currentRunId = record.runId;
      expectedSequence = 1;
    }
    if (record.sequence != expectedSequence) {
      throw FormatException(
        'Trace run ${record.runId} must have contiguous sequences from 1.',
      );
    }
    expectedSequence++;
    if (record.value['event'] == 'error' || record.value['state'] == 'error') {
      throw FormatException('Error record found in trace run ${record.runId}.');
    }
  }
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
    final hasAuthoritativeCold = raw.any(
      (record) =>
          record.value['phase'] == 'query' &&
          record.value['operation'] == 'firestoreCatalog' &&
          record.value['temperature'] == 'cold',
    );
    final hasWarmObservation = raw.any(
      (record) => record.value['temperature'] == 'warm',
    );
    if (!hasAuthoritativeCold ||
        hasWarmObservation ||
        run.warmOperations.isNotEmpty) {
      throw FormatException('Trace run ${run.runId} is not exclusively cold.');
    }
  }
  return '${canonicalLines.join('\n')}\n';
}

Future<List<_RawRecord>?> _streamTextRecords(
  File file,
  int maxFileBytes,
  int maxLineBytes,
) async {
  final records = <_RawRecord>[];
  final line = <int>[];
  final handle = await file.open();
  var bytesRead = 0;
  try {
    while (true) {
      final chunk = await handle.read(64 * 1024);
      if (chunk.isEmpty) break;
      bytesRead += chunk.length;
      if (bytesRead > maxFileBytes) {
        throw const FormatException('Result file exceeds safety limit.');
      }
      for (final byte in chunk) {
        if (byte == 0) return null;
        if (byte == 10) {
          final record = _parseLine(line);
          if (record != null) records.add(record);
          line.clear();
          continue;
        }
        if (line.length >= maxLineBytes) {
          throw const FormatException('Result log line exceeds safety limit.');
        }
        line.add(byte);
      }
    }
    if (line.isNotEmpty) {
      final record = _parseLine(line);
      if (record != null) records.add(record);
    }
  } on _BinaryTextException {
    return null;
  } finally {
    await handle.close();
  }
  return records;
}

_RawRecord? _parseLine(List<int> bytes) {
  if (bytes.isNotEmpty && bytes.last == 13) {
    bytes = bytes.sublist(0, bytes.length - 1);
  }
  late final String text;
  try {
    text = utf8.decode(bytes);
  } on FormatException {
    throw const _BinaryTextException();
  }
  final markerIndex = text.indexOf(_marker);
  if (markerIndex < 0) return null;
  final encoded = text.substring(markerIndex + _marker.length).trim();
  final decoded = jsonDecode(encoded);
  if (decoded is! Map) {
    throw const FormatException('Market trace record must be an object.');
  }
  final value = decoded.cast<String, dynamic>();
  final runId = value['runId'];
  final sequence = value['sequence'];
  if (runId is! String || runId.isEmpty || sequence is! int) {
    throw const FormatException('Market trace identity is invalid.');
  }
  return _RawRecord(runId, sequence, encoded, value);
}

List<ExecutionManifestRow> validateExecutionsManifest(
  String content, {
  required int expectedRuns,
}) {
  if (expectedRuns <= 0) {
    throw ArgumentError.value(expectedRuns, 'expectedRuns');
  }
  final lines = const LineSplitter()
      .convert(content)
      .where((line) => line.isNotEmpty)
      .toList();
  if (lines.isEmpty || lines.first != 'sample\texitCode\tresultsDir') {
    throw const FormatException('Invalid execution manifest header.');
  }
  final rows = <ExecutionManifestRow>[];
  final samples = <String>{};
  final resultDirectories = <String>{};
  for (final line in lines.skip(1)) {
    final fields = line.split('\t');
    if (fields.length != 3 || fields.any((field) => field.trim().isEmpty)) {
      throw const FormatException('Invalid execution manifest row.');
    }
    _safeRelativeSegments(fields[2]);
    final exitCode = int.tryParse(fields[1]);
    if (exitCode != 0) {
      throw const FormatException('Execution manifest contains a failed run.');
    }
    if (!samples.add(fields[0]) || !resultDirectories.add(fields[2])) {
      throw const FormatException('Execution manifest contains duplicates.');
    }
    rows.add(ExecutionManifestRow(fields[0], exitCode!, fields[2]));
  }
  if (rows.length != expectedRuns) {
    throw FormatException(
      'Expected $expectedRuns manifest rows, found ${rows.length}.',
    );
  }
  return rows;
}

class ExecutionManifestRow {
  const ExecutionManifestRow(this.sample, this.exitCode, this.resultsDir);

  final String sample;
  final int exitCode;
  final String resultsDir;
}

class _ExecutionDirectory {
  _ExecutionDirectory(this.row, this.canonicalPath);

  final ExecutionManifestRow row;
  final String canonicalPath;
  final Set<String> runIds = <String>{};
}

Future<List<_ExecutionDirectory>> _resolveExecutionDirectories(
  String rootCanonical,
  List<ExecutionManifestRow> executions,
  int expectedRuns,
) async {
  if (executions.length != expectedRuns) {
    throw FormatException(
      'Expected $expectedRuns manifest rows, found ${executions.length}.',
    );
  }
  final resolved = <_ExecutionDirectory>[];
  final canonicalPaths = <String>{};
  for (final row in executions) {
    final segments = _safeRelativeSegments(row.resultsDir);
    final relative = segments.join(Platform.pathSeparator);
    final directory = Directory(
      '$rootCanonical${Platform.pathSeparator}$relative',
    );
    if (!await directory.exists()) {
      throw FormatException(
        'Manifest result directory ${row.resultsDir} does not exist.',
      );
    }
    final canonical = await directory.resolveSymbolicLinks();
    if (!_isWithin(canonical, rootCanonical)) {
      throw const FormatException(
        'Manifest result directory escapes the input root.',
      );
    }
    if (!canonicalPaths.add(_normalized(canonical))) {
      throw const FormatException(
        'Manifest result directories resolve to the same location.',
      );
    }
    for (final previous in resolved) {
      if (_isWithin(canonical, previous.canonicalPath) ||
          _isWithin(previous.canonicalPath, canonical)) {
        throw const FormatException(
          'Manifest result directories must not overlap.',
        );
      }
    }
    resolved.add(_ExecutionDirectory(row, canonical));
  }
  return resolved;
}

List<String> _safeRelativeSegments(String path) {
  final normalized = path.replaceAll('\\', '/');
  if (normalized.startsWith('/') ||
      RegExp(r'^[A-Za-z]:').hasMatch(normalized)) {
    throw const FormatException(
      'Manifest resultsDir must be a safe relative path.',
    );
  }
  final segments = normalized.split('/');
  if (segments.isEmpty ||
      segments.any(
        (segment) => segment.isEmpty || segment == '.' || segment == '..',
      )) {
    throw const FormatException(
      'Manifest resultsDir must be a safe relative path.',
    );
  }
  return segments;
}

class _BinaryTextException implements Exception {
  const _BinaryTextException();
}

Future<void> writeCollectedTestLabResults({
  required String inputRoot,
  required String outputPath,
  required int expectedRuns,
  required List<ExecutionManifestRow> executions,
}) async {
  final root = Directory(inputRoot);
  if (!await root.exists()) {
    throw const FormatException('Result directory is missing.');
  }
  final rootCanonical = await root.resolveSymbolicLinks();
  final outputCanonical = await _canonicalNewFilePath(outputPath);
  if (_isWithin(outputCanonical, rootCanonical)) {
    throw ArgumentError('Output must be outside the input result tree.');
  }
  final output = File(outputCanonical);
  if (await output.exists() || await Link(outputCanonical).exists()) {
    throw StateError('Output already exists; refusing to overwrite it.');
  }

  final collected = await collectTestLabResults(
    rootCanonical,
    expectedRuns: expectedRuns,
    executions: executions,
  );
  var createdByInvocation = false;
  RandomAccessFile? handle;
  try {
    await output.create(exclusive: true);
    createdByInvocation = true;
    handle = await output.open(mode: FileMode.writeOnly);
    await handle.writeString(collected);
    await handle.flush();
    await handle.close();
    handle = null;
  } catch (_) {
    await handle?.close();
    if (createdByInvocation && await output.exists()) {
      await output.delete();
    }
    rethrow;
  }
}

Map<String, Object?> _sortedMap(Map<String, dynamic> value) {
  final keys = value.keys.toList()..sort();
  return <String, Object?>{for (final key in keys) key: value[key]};
}

class _RawRecord {
  const _RawRecord(this.runId, this.sequence, this.encoded, this.value);
  final String runId;
  final int sequence;
  final String encoded;
  final Map<String, dynamic> value;
}

Future<String> _canonicalNewFilePath(String path) async {
  final absolute = File(path).absolute;
  final parent = absolute.parent;
  if (!await parent.exists()) {
    throw StateError('Output parent directory does not exist.');
  }
  final canonicalParent = await parent.resolveSymbolicLinks();
  return '$canonicalParent${Platform.pathSeparator}${absolute.uri.pathSegments.last}';
}

bool _isWithin(String child, String parent) {
  final normalizedChild = _normalized(child);
  var normalizedParent = _normalized(parent);
  if (!normalizedParent.endsWith(Platform.pathSeparator)) {
    normalizedParent += Platform.pathSeparator;
  }
  return normalizedChild.startsWith(normalizedParent);
}

String _normalized(String value) {
  var result = File(value).absolute.path;
  if (Platform.isWindows) result = result.toLowerCase();
  return result;
}

Future<int> runCollectorCli(
  List<String> arguments, {
  void Function(String message)? writeError,
}) async {
  final void Function(String) report =
      writeError ??
      (String message) {
        stderr.writeln(message);
      };
  String? rootPath;
  String? outputPath;
  String? manifestPath;
  int? expectedRuns;

  if (arguments.isNotEmpty && !arguments.first.startsWith('--')) {
    rootPath = arguments.first;
  }
  var index = 1;
  while (index < arguments.length) {
    if (index + 1 >= arguments.length) return _collectorUsage(report);
    final value = arguments[index + 1];
    switch (arguments[index]) {
      case '--expected-runs':
        expectedRuns = int.tryParse(value);
      case '--output':
        outputPath = value;
      case '--executions-manifest':
        manifestPath = value;
      default:
        return _collectorUsage(report);
    }
    index += 2;
  }
  if (expectedRuns == null || expectedRuns <= 0) {
    report('--expected-runs must be a positive integer.');
    return 64;
  }
  if (rootPath == null || outputPath == null || manifestPath == null) {
    return _collectorUsage(report);
  }

  try {
    final manifest = File(manifestPath);
    if (!await manifest.exists() ||
        (await manifest.length()) > _maxManifestBytes) {
      throw const FormatException(
        'Execution manifest is missing or too large.',
      );
    }
    final executions = validateExecutionsManifest(
      await manifest.readAsString(),
      expectedRuns: expectedRuns,
    );
    await writeCollectedTestLabResults(
      inputRoot: rootPath,
      outputPath: outputPath,
      expectedRuns: expectedRuns,
      executions: executions,
    );
    return 0;
  } catch (error) {
    report('CORE-002 Test Lab collection failed (${error.runtimeType}).');
    return 1;
  }
}

int _collectorUsage(void Function(String message) report) {
  report(
    'Usage: dart run tool/core_002_collect_testlab_results.dart <result-directory> '
    '--expected-runs <positive-count> --output <new-marker-log> '
    '--executions-manifest <manifest.tsv>. The output must not already exist.',
  );
  return 64;
}

Future<void> main(List<String> arguments) async {
  exitCode = await runCollectorCli(arguments);
}
