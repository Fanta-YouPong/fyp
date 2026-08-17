import 'dart:convert';
import 'dart:io';

const _emailKey = 'FYP_CORE_002_EMAIL';
const _passwordKey = 'FYP_CORE_002_PASSWORD';

Map<String, dynamic> patchXcTestRunMap(
  Map<String, dynamic> source, {
  required String email,
  required String password,
}) {
  if (email.trim().isEmpty || password.trim().isEmpty) {
    throw ArgumentError('CORE-002 credentials must be nonempty.');
  }

  final patched = _deepCopy(source) as Map<String, dynamic>;
  final metadata = patched['__xctestrun_metadata__'];
  if (metadata is! Map || metadata['FormatVersion'] is! num) {
    throw const FormatException('Missing xctestrun FormatVersion metadata.');
  }
  final versionNumber = metadata['FormatVersion'] as num;
  if (versionNumber != versionNumber.roundToDouble()) {
    throw const FormatException('Unsupported xctestrun FormatVersion.');
  }
  final version = versionNumber.toInt();

  Map<String, dynamic> runner;
  if (version == 1) {
    if (patched.containsKey('TestConfigurations')) {
      throw const FormatException('Hybrid xctestrun schema is not supported.');
    }
    final candidate = patched['RunnerTests'];
    if (candidate is! Map) {
      throw const FormatException(
        'RunnerTests XCTest configuration not found.',
      );
    }
    runner = candidate.cast<String, dynamic>();
    patched['RunnerTests'] = runner;
  } else if (version == 2) {
    if (patched.containsKey('RunnerTests')) {
      throw const FormatException('Hybrid xctestrun schema is not supported.');
    }
    final configurations = patched['TestConfigurations'];
    if (configurations is! List) {
      throw const FormatException('Invalid xctestrun v2 TestConfigurations.');
    }
    final matches = <Map<String, dynamic>>[];
    for (final configuration in configurations) {
      if (configuration is! Map) {
        throw const FormatException('Invalid xctestrun v2 configuration.');
      }
      final targets = configuration['TestTargets'];
      if (targets is! List) {
        throw const FormatException('Invalid xctestrun v2 TestTargets.');
      }
      for (final target in targets) {
        if (target is! Map) {
          throw const FormatException('Invalid xctestrun v2 test target.');
        }
        if (target['BlueprintName'] == 'RunnerTests') {
          matches.add(target.cast<String, dynamic>());
        }
      }
    }
    if (matches.length != 1) {
      throw const FormatException(
        'RunnerTests XCTest configuration must be present exactly once.',
      );
    }
    runner = matches.single;
  } else {
    throw const FormatException('Unsupported xctestrun FormatVersion.');
  }

  final existing = runner['EnvironmentVariables'];
  if (existing != null && existing is! Map) {
    throw const FormatException('RunnerTests EnvironmentVariables is invalid.');
  }
  runner['EnvironmentVariables'] = <String, dynamic>{
    if (existing is Map) ...existing.cast<String, dynamic>(),
    _emailKey: email,
    _passwordKey: password,
  };
  return patched;
}

Future<void> patchXcTestRunFile({
  required String inputPath,
  required String outputPath,
  required String allowedTempRoot,
  required Map<String, String> environment,
  Future<Map<String, dynamic>> Function(String path)? decodePlist,
  Future<void> Function(Map<String, dynamic> value, String path)? encodePlist,
}) async {
  final email = environment[_emailKey];
  final password = environment[_passwordKey];
  if (email == null ||
      email.trim().isEmpty ||
      password == null ||
      password.trim().isEmpty) {
    throw ArgumentError('Required CORE-002 credential environment is missing.');
  }

  final input = File(inputPath);
  if (!await input.exists()) {
    throw StateError('Input xctestrun does not exist.');
  }
  final inputCanonical = await input.resolveSymbolicLinks();
  final rootCanonical = await _canonicalDirectory(allowedTempRoot);
  final cwdCanonical = await _canonicalDirectory(Directory.current.path);
  final outputCanonical = await _canonicalNewFilePath(outputPath);

  if (!_isWithin(outputCanonical, rootCanonical)) {
    throw ArgumentError('Output must be inside the explicit temporary root.');
  }
  if (_isWithin(outputCanonical, cwdCanonical)) {
    throw ArgumentError('Output must be outside the current working tree.');
  }
  if (_samePath(inputCanonical, outputCanonical)) {
    throw StateError('Input and output must be different files.');
  }
  final output = File(outputCanonical);
  if (await output.exists() || await Link(outputCanonical).exists()) {
    throw StateError('Output already exists; refusing to overwrite it.');
  }

  final decode = decodePlist ?? _decodeWithPlutil;
  final encode = encodePlist ?? _encodeWithPlutil;
  var createdByInvocation = false;
  try {
    final source = await decode(inputCanonical);
    final patched = patchXcTestRunMap(source, email: email, password: password);

    await output.create(exclusive: true);
    createdByInvocation = true;
    await _chmod0600(outputCanonical);
    await encode(patched, outputCanonical);
    await _chmod0600(outputCanonical);
  } catch (_) {
    if (createdByInvocation && await output.exists()) {
      await output.delete();
    }
    rethrow;
  }
}

Future<Map<String, dynamic>> _decodeWithPlutil(String path) async {
  final result = await Process.run('plutil', <String>[
    '-convert',
    'json',
    '-o',
    '-',
    path,
  ]);
  if (result.exitCode != 0) {
    throw StateError('Unable to decode the xctestrun plist.');
  }
  final decoded = jsonDecode(result.stdout as String);
  if (decoded is! Map) {
    throw const FormatException('xctestrun plist root must be a dictionary.');
  }
  return decoded.cast<String, dynamic>();
}

Future<void> _encodeWithPlutil(Map<String, dynamic> value, String path) async {
  await File(path).writeAsString(jsonEncode(value), flush: true);
  final result = await Process.run('plutil', <String>[
    '-convert',
    'xml1',
    path,
  ]);
  if (result.exitCode != 0) {
    throw StateError('Unable to encode the patched xctestrun plist.');
  }
}

Future<void> _chmod0600(String path) async {
  if (!Platform.isMacOS) return;
  final result = await Process.run('chmod', <String>['0600', path]);
  if (result.exitCode != 0) {
    throw StateError('Unable to restrict patched xctestrun permissions.');
  }
}

Future<String> _canonicalDirectory(String path) async {
  final directory = Directory(path);
  if (!await directory.exists()) {
    throw StateError('Required directory does not exist.');
  }
  return directory.resolveSymbolicLinks();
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

bool _samePath(String left, String right) =>
    _normalized(left) == _normalized(right);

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

dynamic _deepCopy(dynamic value) {
  if (value is Map) {
    return <String, dynamic>{
      for (final entry in value.entries)
        entry.key.toString(): _deepCopy(entry.value),
    };
  }
  if (value is List) return value.map(_deepCopy).toList();
  return value;
}

Future<int> runPatcherCli(
  List<String> arguments, {
  Map<String, String>? environment,
  void Function(Object message)? writeError,
}) async {
  final report = writeError ?? stderr.writeln;
  if (arguments.length != 2) {
    report(
      'Usage: dart tool/core_002_patch_xctestrun.dart <input> <new-temp-output>. '
      'Run with umask 077 and delete successful output after the test.',
    );
    return 64;
  }
  final env = environment ?? Platform.environment;
  final configuredRoot = env['RUNNER_TEMP'];
  final tempRoot = configuredRoot != null && configuredRoot.trim().isNotEmpty
      ? configuredRoot
      : Directory.systemTemp.path;
  try {
    await patchXcTestRunFile(
      inputPath: arguments[0],
      outputPath: arguments[1],
      allowedTempRoot: tempRoot,
      environment: env,
    );
    return 0;
  } catch (error) {
    report(
      'CORE-002 xctestrun patch failed (${error.runtimeType}); no credentials were printed.',
    );
    return 1;
  }
}

Future<void> main(List<String> arguments) async {
  exitCode = await runPatcherCli(arguments);
}
