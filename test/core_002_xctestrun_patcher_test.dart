import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import '../tool/core_002_patch_xctestrun.dart';

void main() {
  group('patchXcTestRunMap', () {
    test('patches v1 RunnerTests and preserves unrelated configuration', () {
      final input = <String, Object?>{
        'RunnerTests': <String, Object?>{
          'EnvironmentVariables': <String, Object?>{'KEEP': 'yes'},
          'TestBundlePath': '/tmp/RunnerTests.xctest',
        },
        '__xctestrun_metadata__': <String, Object?>{'FormatVersion': 1},
      };

      final result = patchXcTestRunMap(
        input,
        email: 'trace@example.test',
        password: 'secret-value',
      );

      expect(result['__xctestrun_metadata__'], input['__xctestrun_metadata__']);
      expect(
        (result['RunnerTests'] as Map)['EnvironmentVariables'],
        <String, Object?>{
          'KEEP': 'yes',
          'FYP_CORE_002_EMAIL': 'trace@example.test',
          'FYP_CORE_002_PASSWORD': 'secret-value',
        },
      );
      expect(
        ((input['RunnerTests'] as Map)['EnvironmentVariables'] as Map).keys,
        ['KEEP'],
        reason: 'the input map must not be mutated',
      );
    });

    test('patches the sole v2 RunnerTests target', () {
      final result = patchXcTestRunMap(
        <String, Object?>{
          '__xctestrun_metadata__': <String, Object?>{'FormatVersion': 2},
          'TestConfigurations': <Object?>[
            <String, Object?>{
              'Name': 'Default',
              'TestTargets': <Object?>[
                <String, Object?>{'BlueprintName': 'RunnerTests'},
              ],
            },
          ],
        },
        email: 'trace@example.test',
        password: 'secret-value',
      );

      final target =
          (((result['TestConfigurations'] as List).single as Map)['TestTargets']
                      as List)
                  .single
              as Map;
      expect(target['EnvironmentVariables'], <String, Object?>{
        'FYP_CORE_002_EMAIL': 'trace@example.test',
        'FYP_CORE_002_PASSWORD': 'secret-value',
      });
    });

    test('rejects missing and ambiguous RunnerTests configurations', () {
      expect(
        () => patchXcTestRunMap(
          <String, Object?>{
            '__xctestrun_metadata__': <String, Object?>{'FormatVersion': 1},
          },
          email: 'e',
          password: 'p',
        ),
        throwsFormatException,
      );
      expect(
        () => patchXcTestRunMap(
          <String, Object?>{
            '__xctestrun_metadata__': <String, Object?>{'FormatVersion': 2},
            'TestConfigurations': <Object?>[
              <String, Object?>{
                'TestTargets': <Object?>[
                  <String, Object?>{'BlueprintName': 'RunnerTests'},
                  <String, Object?>{'BlueprintName': 'RunnerTests'},
                ],
              },
            ],
          },
          email: 'e',
          password: 'p',
        ),
        throwsFormatException,
      );
    });

    test('rejects missing, unsupported, and hybrid metadata schemas', () {
      final invalid = <Map<String, Object?>>[
        <String, Object?>{'RunnerTests': <String, Object?>{}},
        <String, Object?>{
          '__xctestrun_metadata__': <String, Object?>{'FormatVersion': 3},
          'RunnerTests': <String, Object?>{},
        },
        <String, Object?>{
          '__xctestrun_metadata__': <String, Object?>{'FormatVersion': 1},
          'RunnerTests': <String, Object?>{},
          'TestConfigurations': <Object?>[],
        },
        <String, Object?>{
          '__xctestrun_metadata__': <String, Object?>{'FormatVersion': 2},
          'RunnerTests': <String, Object?>{},
          'TestConfigurations': <Object?>[],
        },
      ];
      for (final input in invalid) {
        expect(
          () => patchXcTestRunMap(input, email: 'e', password: 'p'),
          throwsFormatException,
        );
      }
    });
  });

  test(
    'patchXcTestRunFile preserves pre-existing output and input on failure',
    () async {
      final root = await Directory.systemTemp.createTemp('core-002-xctestrun-');
      addTearDown(() => root.delete(recursive: true));
      final input = File('${root.path}${Platform.pathSeparator}input.json');
      final output = File('${root.path}${Platform.pathSeparator}output.json');
      const original = '{"NotRunnerTests":{}}';
      await input.writeAsString(original);
      await output.writeAsString('stale secret');

      await expectLater(
        patchXcTestRunFile(
          inputPath: input.path,
          outputPath: output.path,
          environment: const <String, String>{
            'FYP_CORE_002_EMAIL': 'trace@example.test',
            'FYP_CORE_002_PASSWORD': 'secret-value',
          },
          allowedTempRoot: root.path,
          decodePlist: (path) async =>
              (jsonDecode(await File(path).readAsString()) as Map)
                  .cast<String, Object?>(),
          encodePlist: (map, path) async =>
              File(path).writeAsString(jsonEncode(map)),
        ),
        throwsStateError,
      );

      expect(await input.readAsString(), original);
      expect(await output.readAsString(), 'stale secret');
    },
  );

  test(
    'patchXcTestRunFile rejects missing secrets without creating output',
    () async {
      final root = await Directory.systemTemp.createTemp('core-002-xctestrun-');
      addTearDown(() => root.delete(recursive: true));
      final input = File('${root.path}${Platform.pathSeparator}input.json')
        ..writeAsStringSync('{"RunnerTests":{}}');
      final output = File('${root.path}${Platform.pathSeparator}output.json');

      await expectLater(
        patchXcTestRunFile(
          inputPath: input.path,
          outputPath: output.path,
          environment: const <String, String>{'FYP_CORE_002_EMAIL': ' '},
          allowedTempRoot: root.path,
          decodePlist: (_) async => <String, Object?>{},
          encodePlist: (_, __) async {},
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(output.existsSync(), isFalse);
    },
  );

  test('patchXcTestRunFile preserves environment values exactly', () async {
    final root = await Directory.systemTemp.createTemp('core-002-xctestrun-');
    addTearDown(() => root.delete(recursive: true));
    final input = File('${root.path}${Platform.pathSeparator}input.json')
      ..writeAsStringSync(
        '{"__xctestrun_metadata__":{"FormatVersion":1},"RunnerTests":{}}',
      );
    final output = File('${root.path}${Platform.pathSeparator}output.json');

    await patchXcTestRunFile(
      inputPath: input.path,
      outputPath: output.path,
      environment: const <String, String>{
        'FYP_CORE_002_EMAIL': 'trace@example.test',
        'FYP_CORE_002_PASSWORD': ' secret-value ',
      },
      allowedTempRoot: root.path,
      decodePlist: (path) async =>
          (jsonDecode(await File(path).readAsString()) as Map)
              .cast<String, Object?>(),
      encodePlist: (map, path) async =>
          File(path).writeAsString(jsonEncode(map)),
    );

    final patched = jsonDecode(await output.readAsString()) as Map;
    expect(
      ((patched['RunnerTests'] as Map)['EnvironmentVariables']
          as Map)['FYP_CORE_002_PASSWORD'],
      ' secret-value ',
    );
  });

  test('failure after output creation removes only the new output', () async {
    final root = await Directory.systemTemp.createTemp('core-002-xctestrun-');
    addTearDown(() => root.delete(recursive: true));
    final input = File('${root.path}${Platform.pathSeparator}input.json')
      ..writeAsStringSync('original');
    final output = File('${root.path}${Platform.pathSeparator}output.json');

    await expectLater(
      patchXcTestRunFile(
        inputPath: input.path,
        outputPath: output.path,
        allowedTempRoot: root.path,
        environment: const <String, String>{
          'FYP_CORE_002_EMAIL': 'e',
          'FYP_CORE_002_PASSWORD': 'p',
        },
        decodePlist: (_) async => <String, Object?>{
          '__xctestrun_metadata__': <String, Object?>{'FormatVersion': 1},
          'RunnerTests': <String, Object?>{},
        },
        encodePlist: (_, path) async {
          await File(path).writeAsString('partial secret output');
          throw StateError('encode failed');
        },
      ),
      throwsStateError,
    );

    expect(input.readAsStringSync(), 'original');
    expect(output.existsSync(), isFalse);
  });

  test('pre-existing output is rejected and preserved', () async {
    final root = await Directory.systemTemp.createTemp('core-002-xctestrun-');
    addTearDown(() => root.delete(recursive: true));
    final input = File('${root.path}${Platform.pathSeparator}input.json')
      ..writeAsStringSync(
        '{"__xctestrun_metadata__":{"FormatVersion":1},"RunnerTests":{}}',
      );
    final output = File('${root.path}${Platform.pathSeparator}existing.txt')
      ..writeAsStringSync('must survive');

    await expectLater(
      patchXcTestRunFile(
        inputPath: input.path,
        outputPath: output.path,
        allowedTempRoot: root.path,
        environment: const <String, String>{
          'FYP_CORE_002_EMAIL': 'e',
          'FYP_CORE_002_PASSWORD': 'p',
        },
        decodePlist: (_) async => throw StateError('must not decode'),
        encodePlist: (_, __) async => throw StateError('must not encode'),
      ),
      throwsStateError,
    );
    expect(output.readAsStringSync(), 'must survive');
  });

  test('input used as output is rejected without deleting input', () async {
    final root = await Directory.systemTemp.createTemp('core-002-xctestrun-');
    addTearDown(() => root.delete(recursive: true));
    final input = File('${root.path}${Platform.pathSeparator}input.xctestrun')
      ..writeAsStringSync('original');

    await expectLater(
      patchXcTestRunFile(
        inputPath: input.path,
        outputPath: input.path,
        allowedTempRoot: root.path,
        environment: const <String, String>{
          'FYP_CORE_002_EMAIL': 'e',
          'FYP_CORE_002_PASSWORD': 'p',
        },
        decodePlist: (_) async => throw StateError('must not decode'),
        encodePlist: (_, __) async => throw StateError('must not encode'),
      ),
      throwsStateError,
    );
    expect(input.readAsStringSync(), 'original');
  });

  test('output must be under allowed temp root and outside cwd', () async {
    final allowed = await Directory.systemTemp.createTemp('core-002-allowed-');
    final other = await Directory.systemTemp.createTemp('core-002-other-');
    addTearDown(() async {
      await allowed.delete(recursive: true);
      await other.delete(recursive: true);
    });
    final input = File('${allowed.path}${Platform.pathSeparator}input')
      ..writeAsStringSync('input');
    final outside = '${other.path}${Platform.pathSeparator}output';

    await expectLater(
      patchXcTestRunFile(
        inputPath: input.path,
        outputPath: outside,
        allowedTempRoot: allowed.path,
        environment: const <String, String>{
          'FYP_CORE_002_EMAIL': 'e',
          'FYP_CORE_002_PASSWORD': 'p',
        },
      ),
      throwsArgumentError,
    );
    expect(File(outside).existsSync(), isFalse);
  });

  test('output is rejected when the allowed root is inside cwd', () async {
    final allowed = await Directory.current.createTemp('.core-002-allowed-');
    addTearDown(() => allowed.delete(recursive: true));
    final input = File('${allowed.path}${Platform.pathSeparator}input')
      ..writeAsStringSync('input');
    final output = '${allowed.path}${Platform.pathSeparator}output';

    await expectLater(
      patchXcTestRunFile(
        inputPath: input.path,
        outputPath: output,
        allowedTempRoot: allowed.path,
        environment: const <String, String>{
          'FYP_CORE_002_EMAIL': 'e',
          'FYP_CORE_002_PASSWORD': 'p',
        },
      ),
      throwsArgumentError,
    );
    expect(File(output).existsSync(), isFalse);
  });
}
