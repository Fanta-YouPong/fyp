import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import '../tool/core_002_collect_testlab_results.dart';

const _phases = <String>[
  'auth',
  'entitlement',
  'query',
  'indices',
  'mapping',
  'bloc',
  'rendering',
];

String _line({
  required String run,
  required int sequence,
  required String phase,
  String operation = 'route',
  String event = 'snapshot',
  String? state,
  String? temperature,
  int? totalElapsedMs,
}) {
  final value = <String, Object?>{
    'schemaVersion': 1,
    'runId': run,
    'sequence': sequence,
    'phase': phase,
    'operation': operation,
    'event': event,
    'elapsedMs': sequence,
    if (state != null) 'state': state,
    if (temperature != null) 'temperature': temperature,
    if (totalElapsedMs != null) 'totalElapsedMs': totalElapsedMs,
  };
  return '[market-trace] ${jsonEncode(value)}';
}

List<String> _validRun(String run, {String state = 'initial'}) => <String>[
  for (var index = 0; index < _phases.length; index++)
    _line(run: run, sequence: index + 1, phase: _phases[index]),
  _line(
    run: run,
    sequence: 8,
    phase: 'query',
    operation: 'firestoreCatalog',
    temperature: 'cold',
  ),
  _line(
    run: run,
    sequence: 9,
    phase: 'rendering',
    operation: 'meaningfulRender',
    state: state,
    totalElapsedMs: 100,
  ),
];

void main() {
  test('collects marker-only records sorted by run and sequence', () async {
    final root = await Directory.systemTemp.createTemp('core-002-results-');
    addTearDown(() => root.delete(recursive: true));
    final nested = Directory('${root.path}${Platform.pathSeparator}nested')
      ..createSync();
    File('${nested.path}${Platform.pathSeparator}b.log').writeAsStringSync(
      ['private unrelated log', ..._validRun('run-b')].join('\n'),
    );
    File(
      '${root.path}${Platform.pathSeparator}a.txt',
    ).writeAsStringSync(_validRun('run-a').reversed.join('\n'));

    final output = await collectTestLabResults(root.path, expectedRuns: 2);

    expect(output.split('\n').where((line) => line.isNotEmpty).length, 18);
    expect(output, isNot(contains('private unrelated log')));
    expect(output.split('\n').first, contains('"runId":"run-a"'));
    expect(output.split('\n')[9], contains('"runId":"run-b"'));
  });

  test('rejects empty input and unexpected run counts', () async {
    final root = await Directory.systemTemp.createTemp('core-002-results-');
    addTearDown(() => root.delete(recursive: true));
    await expectLater(
      collectTestLabResults(root.path, expectedRuns: 1),
      throwsFormatException,
    );
    File(
      '${root.path}${Platform.pathSeparator}trace.log',
    ).writeAsStringSync(_validRun('one').join('\n'));
    await expectLater(
      collectTestLabResults(root.path, expectedRuns: 20),
      throwsFormatException,
    );
  });

  test('rejects invalid meaningful render count or state', () async {
    for (final records in <List<String>>[
      [..._validRun('one'), _validRun('one').last],
      _validRun('one', state: 'error'),
    ]) {
      final root = await Directory.systemTemp.createTemp('core-002-results-');
      addTearDown(() => root.delete(recursive: true));
      File(
        '${root.path}${Platform.pathSeparator}trace.log',
      ).writeAsStringSync(records.join('\n'));
      await expectLater(
        collectTestLabResults(root.path, expectedRuns: 1),
        throwsFormatException,
      );
    }
  });

  test('rejects missing phases, warm-only data, and unmatched spans', () async {
    final cases = <List<String>>[
      _validRun(
        'one',
      ).where((line) => !line.contains('"phase":"auth"')).toList(),
      _validRun('one')
          .map(
            (line) =>
                line.replaceAll('"temperature":"cold"', '"temperature":"warm"'),
          )
          .toList(),
      [
        ..._validRun('one'),
        _line(
          run: 'one',
          sequence: 10,
          phase: 'query',
          operation: 'catalog',
          event: 'start',
        ),
      ],
    ];
    for (final records in cases) {
      final root = await Directory.systemTemp.createTemp('core-002-results-');
      addTearDown(() => root.delete(recursive: true));
      File(
        '${root.path}${Platform.pathSeparator}trace.log',
      ).writeAsStringSync(records.join('\n'));
      await expectLater(
        collectTestLabResults(root.path, expectedRuns: 1),
        throwsFormatException,
      );
    }
  });

  test('rejects duplicate or conflicting sequences', () async {
    final root = await Directory.systemTemp.createTemp('core-002-results-');
    addTearDown(() => root.delete(recursive: true));
    final records = _validRun('one');
    File(
      '${root.path}${Platform.pathSeparator}trace.log',
    ).writeAsStringSync([...records, records.first].join('\n'));
    await expectLater(
      collectTestLabResults(root.path, expectedRuns: 1),
      throwsFormatException,
    );
  });
}
