import 'dart:convert';
import 'dart:io';

typedef PlistDecoder = Future<Map<String, Object?>> Function(String path);
typedef PlistEncoder =
    Future<void> Function(Map<String, Object?> value, String path);

Map<String, Object?> patchXcTestRunMap(
  Map<String, Object?> input, {
  required String email,
  required String password,
}) {
  final copy = _copyMap(input);
  final targets = <Map<String, Object?>>[];

  final v1 = copy['RunnerTests'];
  if (v1 is Map) targets.add(v1.cast<String, Object?>());

  final configurations = copy['TestConfigurations'];
  if (configurations is List) {
    for (final configuration in configurations) {
      if (configuration is! Map) continue;
      final testTargets = configuration['TestTargets'];
      if (testTargets is! List) continue;
      for (final target in testTargets) {
        if (target is Map &&
            (target['BlueprintName'] == 'RunnerTests' ||
                target['TargetName'] == 'RunnerTests')) {
          targets.add(target.cast<String, Object?>());
        }
      }
    }
  }

  if (targets.length != 1) {
    throw const FormatException(
      'Expected exactly one RunnerTests XCTest configuration.',
    );
  }

  final target = targets.single;
  final existing = target['EnvironmentVariables'];
  final environment = existing is Map
      ? Map<String, Object?>.from(existing)
      : <String, Object?>{};
  environment['FYP_CORE_002_EMAIL'] = email;
  environment['FYP_CORE_002_PASSWORD'] = password;
  target['EnvironmentVariables'] = environment;
  return copy;
}

Future<void> patchXcTestRunFile({
  required String inputPath,
  required String outputPath,
  Map<String, String>? environment,
  PlistDecoder? decodePlist,
  PlistEncoder? encodePlist,
}) async {
  final output = File(outputPath);
  try {
    final env = environment ?? Platform.environment;
    final email = env['FYP_CORE_002_EMAIL'] ?? '';
    final password = env['FYP_CORE_002_PASSWORD'] ?? '';
    if (email.trim().isEmpty || password.trim().isEmpty) {
      throw ArgumentError(
        'FYP_CORE_002_EMAIL and FYP_CORE_002_PASSWORD must be nonempty.',
      );
    }
    if (!_isOutsideCurrentDirectory(output.absolute.path)) {
      throw ArgumentError('Output must be outside the current directory.');
    }
    final input = File(inputPath);
    if (!await input.exists()) {
      throw ArgumentError('Input .xctestrun is missing.');
    }
    if (input.absolute.path == output.absolute.path) {
      throw ArgumentError('Input and output must be different paths.');
    }

    final decoder = decodePlist ?? _decodeWithPlutil;
    final encoder = encodePlist ?? _encodeWithPlutil;
    final decoded = await decoder(input.path);
    final patched = patchXcTestRunMap(
      decoded,
      email: email,
      password: password,
    );
    await output.parent.create(recursive: true);
    await encoder(patched, output.path);
  } catch (_) {
    if (await output.exists()) await output.delete();
    rethrow;
  }
}

Map<String, Object?> _copyMap(Map<String, Object?> value) => <String, Object?>{
  for (final entry in value.entries) entry.key: _copyValue(entry.value),
};

Object? _copyValue(Object? value) {
  if (value is Map) {
    return _copyMap(value.cast<String, Object?>());
  }
  if (value is List) return value.map(_copyValue).toList();
  return value;
}

bool _isOutsideCurrentDirectory(String path) {
  final cwd = Directory.current.absolute.path;
  final separator = Platform.pathSeparator;
  final normalizedPath = path.toLowerCase();
  final normalizedCwd = cwd.toLowerCase();
  return normalizedPath != normalizedCwd &&
      !normalizedPath.startsWith('$normalizedCwd$separator');
}

Future<Map<String, Object?>> _decodeWithPlutil(String path) async {
  if (!Platform.isMacOS) {
    throw UnsupportedError('plutil .xctestrun conversion requires macOS.');
  }
  final result = await Process.run('plutil', [
    '-convert',
    'json',
    '-o',
    '-',
    path,
  ]);
  if (result.exitCode != 0) {
    throw const FormatException('Invalid .xctestrun plist.');
  }
  final decoded = jsonDecode(result.stdout as String);
  if (decoded is! Map) {
    throw const FormatException('Invalid .xctestrun root.');
  }
  return decoded.cast<String, Object?>();
}

Future<void> _encodeWithPlutil(Map<String, Object?> value, String path) async {
  final output = File(path);
  await output.writeAsString(jsonEncode(value), flush: true);
  if (!Platform.isMacOS) {
    throw UnsupportedError('plutil .xctestrun conversion requires macOS.');
  }
  final result = await Process.run('plutil', ['-convert', 'xml1', path]);
  if (result.exitCode != 0) {
    throw const FormatException('Unable to encode plist.');
  }
}

Future<void> main(List<String> arguments) async {
  if (arguments.length != 2) {
    stderr.writeln(
      'Usage: dart run tool/core_002_patch_xctestrun.dart <input.xctestrun> <temporary-output.xctestrun>',
    );
    exitCode = 64;
    return;
  }
  try {
    await patchXcTestRunFile(inputPath: arguments[0], outputPath: arguments[1]);
  } catch (error) {
    stderr.writeln('CORE-002 xctestrun patch failed: ${error.runtimeType}.');
    exitCode = 1;
  }
}
