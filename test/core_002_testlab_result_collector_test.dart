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
  int? durationMs,
  String? errorCategory,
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
    if (durationMs != null) 'durationMs': durationMs,
    if (errorCategory != null) 'errorCategory': errorCategory,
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

String _withSequence(String line, int sequence) {
  final value = (jsonDecode(line.substring('[market-trace] '.length)) as Map)
      .cast<String, Object?>();
  value['sequence'] = sequence;
  value['elapsedMs'] = sequence;
  return '[market-trace] ${jsonEncode(value)}';
}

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

  test('deduplicates identical records repeated across text logs', () async {
    final root = await Directory.systemTemp.createTemp('core-002-results-');
    addTearDown(() => root.delete(recursive: true));
    final records = _validRun('one');
    File(
      '${root.path}${Platform.pathSeparator}one.log',
    ).writeAsStringSync(records.join('\n'));
    File(
      '${root.path}${Platform.pathSeparator}two.txt',
    ).writeAsStringSync(records.join('\n'));

    final output = await collectTestLabResults(root.path, expectedRuns: 1);

    expect(output.trim().split('\n'), hasLength(records.length));
  });

  test('rejects conflicting duplicate sequences', () async {
    final root = await Directory.systemTemp.createTemp('core-002-results-');
    addTearDown(() => root.delete(recursive: true));
    final records = _validRun('one');
    final conflict = records.first.replaceFirst(
      '"elapsedMs":1',
      '"elapsedMs":99',
    );
    File(
      '${root.path}${Platform.pathSeparator}trace.log',
    ).writeAsStringSync([...records, conflict].join('\n'));

    await expectLater(
      collectTestLabResults(root.path, expectedRuns: 1),
      throwsFormatException,
    );
  });

  test('rejects a run whose first sequence is greater than one', () async {
    final root = await Directory.systemTemp.createTemp('core-002-results-');
    addTearDown(() => root.delete(recursive: true));
    final validRecords = _validRun('one');
    final records = <String>[
      for (var index = 0; index < validRecords.length; index++)
        _withSequence(validRecords[index], index + 2),
    ];
    File(
      '${root.path}${Platform.pathSeparator}trace.log',
    ).writeAsStringSync(records.join('\n'));

    await expectLater(
      collectTestLabResults(root.path, expectedRuns: 1),
      throwsFormatException,
    );
  });

  test('rejects a run with a missing middle sequence', () async {
    final root = await Directory.systemTemp.createTemp('core-002-results-');
    addTearDown(() => root.delete(recursive: true));
    final records = <String>[
      ..._validRun('one').where((line) => !line.contains('"sequence":5')),
      _line(run: 'one', sequence: 10, phase: 'mapping'),
    ];
    File(
      '${root.path}${Platform.pathSeparator}trace.log',
    ).writeAsStringSync(records.join('\n'));

    await expectLater(
      collectTestLabResults(root.path, expectedRuns: 1),
      throwsFormatException,
    );
  });

  test(
    'rejects a missing final nonterminal sequence before meaningful render',
    () async {
      final root = await Directory.systemTemp.createTemp('core-002-results-');
      addTearDown(() => root.delete(recursive: true));
      final validRecords = _validRun('one');
      final contiguousRecords = <String>[
        ...validRecords.take(8),
        _line(run: 'one', sequence: 9, phase: 'rendering'),
        _withSequence(validRecords.last, 10),
      ];
      final records = contiguousRecords
          .where((line) => !line.contains('"sequence":9'))
          .toList();
      File(
        '${root.path}${Platform.pathSeparator}trace.log',
      ).writeAsStringSync(records.join('\n'));

      await expectLater(
        collectTestLabResults(root.path, expectedRuns: 1),
        throwsFormatException,
      );
    },
  );

  test(
    'requires cold query.firestoreCatalog and rejects error records',
    () async {
      final arbitraryCold = _validRun('one')
          .map(
            (line) => line.replaceAll(
              '"operation":"firestoreCatalog"',
              '"operation":"catalog"',
            ),
          )
          .toList();
      final withErrorEvent = <String>[
        ..._validRun('one'),
        _line(
          run: 'one',
          sequence: 10,
          phase: 'query',
          operation: 'catalog',
          event: 'start',
        ),
        _line(
          run: 'one',
          sequence: 11,
          phase: 'query',
          operation: 'catalog',
          event: 'error',
          durationMs: 1,
          errorCategory: 'unknown',
        ),
      ];
      final withErrorState = <String>[
        ..._validRun('one'),
        _line(
          run: 'one',
          sequence: 10,
          phase: 'bloc',
          operation: 'blocTransition',
          state: 'error',
        ),
      ];
      for (final records in [arbitraryCold, withErrorEvent, withErrorState]) {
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
    },
  );

  test('skips binary but rejects oversized files and text lines', () async {
    final root = await Directory.systemTemp.createTemp('core-002-results-');
    addTearDown(() => root.delete(recursive: true));
    final valid = _validRun('one').join('\n');
    File(
      '${root.path}${Platform.pathSeparator}valid.log',
    ).writeAsStringSync(valid);
    File(
      '${root.path}${Platform.pathSeparator}binary.bin',
    ).writeAsBytesSync([0, ...utf8.encode(valid)]);
    final output = await collectTestLabResults(
      root.path,
      expectedRuns: 1,
      maxFileBytes: 4096,
      maxLineBytes: 512,
    );
    expect(output.trim().split('\n'), hasLength(_validRun('one').length));

    final large = File('${root.path}${Platform.pathSeparator}large.dat')
      ..writeAsStringSync('x' * 8192);
    await expectLater(
      collectTestLabResults(
        root.path,
        expectedRuns: 1,
        maxFileBytes: 4096,
        maxLineBytes: 512,
      ),
      throwsFormatException,
    );
    large.deleteSync();

    File(
      '${root.path}${Platform.pathSeparator}long.log',
    ).writeAsStringSync('${'x' * 513}\n');
    await expectLater(
      collectTestLabResults(
        root.path,
        expectedRuns: 1,
        maxFileBytes: 4096,
        maxLineBytes: 512,
      ),
      throwsFormatException,
    );
  });

  test(
    'rejects malformed marker JSON instead of treating it as binary',
    () async {
      final root = await Directory.systemTemp.createTemp('core-002-results-');
      addTearDown(() => root.delete(recursive: true));
      File(
        '${root.path}${Platform.pathSeparator}valid.log',
      ).writeAsStringSync(_validRun('one').join('\n'));
      File(
        '${root.path}${Platform.pathSeparator}malformed.log',
      ).writeAsStringSync('[market-trace] {not-json}');

      await expectLater(
        collectTestLabResults(root.path, expectedRuns: 1),
        throwsFormatException,
      );
    },
  );

  test('execution manifest requires exact successful unique rows', () {
    const valid =
        'sample\texitCode\tresultsDir\n'
        '1\t0\texecution-001\n'
        '2\t0\texecution-002\n';
    expect(validateExecutionsManifest(valid, expectedRuns: 2), hasLength(2));

    for (final invalid in <String>[
      'wrong\texitCode\tresultsDir\n1\t0\ta\n',
      'sample\texitCode\tresultsDir\n1\t0\ta\n',
      'sample\texitCode\tresultsDir\n1\t1\ta\n2\t0\tb\n',
      'sample\texitCode\tresultsDir\n1\t0\ta\n1\t0\tb\n',
      'sample\texitCode\tresultsDir\n1\t0\ta\n2\t0\ta\n',
      'sample\texitCode\tresultsDir\n1\t0\t../escape\n2\t0\tb\n',
      'sample\texitCode\tresultsDir\n1\t0\t/rooted\n2\t0\tb\n',
      'sample\texitCode\tresultsDir\n1\t0\tC:\\rooted\n2\t0\tb\n',
    ]) {
      expect(
        () => validateExecutionsManifest(invalid, expectedRuns: 2),
        throwsFormatException,
      );
    }
  });

  test('binds each manifest directory to exactly one unique run', () async {
    final root = await Directory.systemTemp.createTemp('core-002-results-');
    addTearDown(() => root.delete(recursive: true));
    final first = Directory(
      '${root.path}${Platform.pathSeparator}execution-001',
    )..createSync();
    final second = Directory(
      '${root.path}${Platform.pathSeparator}execution-002',
    )..createSync();
    final firstRun = _validRun('run-one');
    File(
      '${first.path}${Platform.pathSeparator}console.log',
    ).writeAsStringSync(firstRun.join('\n'));
    File(
      '${first.path}${Platform.pathSeparator}duplicate.txt',
    ).writeAsStringSync(firstRun.join('\n'));
    File(
      '${second.path}${Platform.pathSeparator}console.log',
    ).writeAsStringSync(_validRun('run-two').join('\n'));
    final executions = validateExecutionsManifest(
      'sample\texitCode\tresultsDir\n'
      '1\t0\texecution-001\n'
      '2\t0\texecution-002\n',
      expectedRuns: 2,
    );

    final output = await collectTestLabResults(
      root.path,
      expectedRuns: 2,
      executions: executions,
    );

    expect(output.trim().split('\n'), hasLength(18));
  });

  test('rejects missing, empty, multi-run, and unlisted result dirs', () async {
    Future<void> expectRejected({
      required Map<String, List<String>> listedFiles,
      Map<String, List<String>> unlistedFiles = const {},
      String manifestDir = 'execution-001',
    }) async {
      final root = await Directory.systemTemp.createTemp('core-002-results-');
      addTearDown(() => root.delete(recursive: true));
      for (final entry in {...listedFiles, ...unlistedFiles}.entries) {
        final directory = Directory(
          '${root.path}${Platform.pathSeparator}${entry.key}',
        )..createSync(recursive: true);
        File(
          '${directory.path}${Platform.pathSeparator}console.log',
        ).writeAsStringSync(entry.value.join('\n'));
      }
      final executions = validateExecutionsManifest(
        'sample\texitCode\tresultsDir\n1\t0\t$manifestDir\n',
        expectedRuns: 1,
      );
      await expectLater(
        collectTestLabResults(
          root.path,
          expectedRuns: 1,
          executions: executions,
        ),
        throwsFormatException,
      );
    }

    await expectRejected(listedFiles: const {}, manifestDir: 'missing');
    await expectRejected(listedFiles: {'execution-001': const []});
    await expectRejected(
      listedFiles: {
        'execution-001': [..._validRun('one'), ..._validRun('two')],
      },
    );
    await expectRejected(
      listedFiles: {'execution-001': _validRun('one')},
      unlistedFiles: {'unlisted': _validRun('two')},
    );
  });

  test('rejects the same runId claimed by multiple manifest rows', () async {
    final root = await Directory.systemTemp.createTemp('core-002-results-');
    addTearDown(() => root.delete(recursive: true));
    for (final name in ['execution-001', 'execution-002']) {
      final directory = Directory('${root.path}${Platform.pathSeparator}$name')
        ..createSync();
      File(
        '${directory.path}${Platform.pathSeparator}console.log',
      ).writeAsStringSync(_validRun('same-run').join('\n'));
    }
    final executions = validateExecutionsManifest(
      'sample\texitCode\tresultsDir\n'
      '1\t0\texecution-001\n'
      '2\t0\texecution-002\n',
      expectedRuns: 2,
    );

    await expectLater(
      collectTestLabResults(root.path, expectedRuns: 2, executions: executions),
      throwsFormatException,
    );
  });

  test(
    'safe writer preserves existing output and rejects output in input tree',
    () async {
      final root = await Directory.systemTemp.createTemp('core-002-results-');
      final outside = await Directory.systemTemp.createTemp('core-002-output-');
      addTearDown(() async {
        await root.delete(recursive: true);
        await outside.delete(recursive: true);
      });
      File(
        '${(Directory('${root.path}${Platform.pathSeparator}execution-001')..createSync()).path}${Platform.pathSeparator}trace.log',
      ).writeAsStringSync(_validRun('one').join('\n'));
      final executions = validateExecutionsManifest(
        'sample\texitCode\tresultsDir\n1\t0\texecution-001\n',
        expectedRuns: 1,
      );
      final existing = File(
        '${outside.path}${Platform.pathSeparator}accepted.log',
      )..writeAsStringSync('keep');

      await expectLater(
        writeCollectedTestLabResults(
          inputRoot: root.path,
          outputPath: existing.path,
          expectedRuns: 1,
          executions: executions,
        ),
        throwsStateError,
      );
      expect(existing.readAsStringSync(), 'keep');

      final inside = '${root.path}${Platform.pathSeparator}accepted.log';
      await expectLater(
        writeCollectedTestLabResults(
          inputRoot: root.path,
          outputPath: inside,
          expectedRuns: 1,
          executions: executions,
        ),
        throwsArgumentError,
      );
      expect(File(inside).existsSync(), isFalse);
    },
  );

  test(
    'collector CLI validates positive expected runs before writing',
    () async {
      final messages = <String>[];
      final code = await runCollectorCli(const [
        'input',
        '--expected-runs',
        '0',
        '--output',
        'output',
      ], writeError: messages.add);
      expect(code, 64);
      expect(messages.single, contains('positive'));
    },
  );

  test('collector CLI requires a successful execution manifest', () async {
    final root = await Directory.systemTemp.createTemp('core-002-results-');
    final outside = await Directory.systemTemp.createTemp('core-002-output-');
    addTearDown(() async {
      await root.delete(recursive: true);
      await outside.delete(recursive: true);
    });
    final execution = Directory(
      '${root.path}${Platform.pathSeparator}execution-001',
    )..createSync();
    File(
      '${execution.path}${Platform.pathSeparator}trace.log',
    ).writeAsStringSync(_validRun('one').join('\n'));
    final manifest = File(
      '${outside.path}${Platform.pathSeparator}executions.tsv',
    )..writeAsStringSync('sample\texitCode\tresultsDir\n1\t1\texecution-001\n');
    final output = File('${outside.path}${Platform.pathSeparator}accepted.log');

    expect(
      await runCollectorCli([
        root.path,
        '--expected-runs',
        '1',
        '--output',
        output.path,
        '--executions-manifest',
        manifest.path,
      ], writeError: (_) {}),
      1,
    );
    expect(output.existsSync(), isFalse);

    manifest.writeAsStringSync(
      'sample\texitCode\tresultsDir\n1\t0\texecution-001\n',
    );
    expect(
      await runCollectorCli([
        root.path,
        '--expected-runs',
        '1',
        '--output',
        output.path,
        '--executions-manifest',
        manifest.path,
      ], writeError: (_) {}),
      0,
    );
    expect(output.readAsStringSync(), contains('[market-trace] '));
  });
}
