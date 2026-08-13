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
        () => patchXcTestRunMap(<String, Object?>{}, email: 'e', password: 'p'),
        throwsFormatException,
      );
      expect(
        () => patchXcTestRunMap(
          <String, Object?>{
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
  });

  test(
    'patchXcTestRunFile removes output on failure and never changes input',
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
          decodePlist: (path) async =>
              (jsonDecode(await File(path).readAsString()) as Map)
                  .cast<String, Object?>(),
          encodePlist: (map, path) async =>
              File(path).writeAsString(jsonEncode(map)),
        ),
        throwsFormatException,
      );

      expect(await input.readAsString(), original);
      expect(output.existsSync(), isFalse);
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
      ..writeAsStringSync('{"RunnerTests":{}}');
    final output = File('${root.path}${Platform.pathSeparator}output.json');

    await patchXcTestRunFile(
      inputPath: input.path,
      outputPath: output.path,
      environment: const <String, String>{
        'FYP_CORE_002_EMAIL': 'trace@example.test',
        'FYP_CORE_002_PASSWORD': ' secret-value ',
      },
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
}
