import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/future_features/feature_management/domain/feature_context.dart';
import 'package:fyp/future_features/feature_management/domain/feature_key.dart';
import 'package:fyp/future_features/feature_management/fakes/fake_feature_gate.dart';

Iterable<File> _dartFiles(String root) sync* {
  for (final entity in Directory(root).listSync(recursive: true)) {
    if (entity is File && entity.path.endsWith('.dart')) {
      yield entity;
    }
  }
}

void main() {
  test('production beta code does not import future foundations', () {
    final violations = <String>[];
    for (final file in _dartFiles('lib')) {
      if (file.path.replaceAll(r'\', '/').contains('/future_features/')) {
        continue;
      }
      if (file.readAsStringSync().contains('/future_features/')) {
        violations.add(file.path);
      }
    }

    expect(violations, isEmpty);
  });

  test('future foundation has no Firebase imports', () {
    final violations = <String>[];
    for (final file in _dartFiles('lib/future_features')) {
      final source = file.readAsStringSync();
      if (source.contains('package:firebase_') ||
          source.contains('package:cloud_firestore')) {
        violations.add(file.path);
      }
    }

    expect(violations, isEmpty);
  });

  test('default fake gate stays closed', () {
    final gate = FakeFeatureGate.closed();
    const context = FeatureContext(userId: 'isolation-check');

    expect(
      FeatureKey.values.every((key) => !gate.evaluate(key, context).allowed),
      isTrue,
    );
  });
}
