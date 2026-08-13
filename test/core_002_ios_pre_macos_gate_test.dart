import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

String _job(String workflow, String name) {
  final lines = workflow.split(RegExp(r'\r?\n'));
  final start = lines.indexOf('  $name:');
  expect(start, isNonNegative, reason: 'Expected workflow job $name.');
  final next = lines.indexWhere(
    (line) => RegExp(r'^  [a-zA-Z0-9_-]+:$').hasMatch(line),
    start + 1,
  );
  return lines.sublist(start, next < 0 ? lines.length : next).join('\n');
}

Iterable<String> _jobLevelEnvBlocks(String workflow) sync* {
  final lines = workflow.split(RegExp(r'\r?\n'));
  for (var index = 0; index < lines.length; index += 1) {
    if (lines[index] != '    env:') {
      continue;
    }
    final end = lines.indexWhere(
      (line) => line.isNotEmpty && !line.startsWith('      '),
      index + 1,
    );
    yield lines.sublist(index, end < 0 ? lines.length : end).join('\n');
  }
}

void main() {
  test('iOS deployment target matches the resolved FlutterFire minimum', () {
    final podfile = _read('ios/Podfile');
    final project = _read('ios/Runner.xcodeproj/project.pbxproj');
    final frameworkInfo = _read('ios/Flutter/AppFrameworkInfo.plist');
    final deploymentTargets = RegExp(
      r'IPHONEOS_DEPLOYMENT_TARGET = ([0-9.]+);',
    ).allMatches(project).map((match) => match.group(1)).toList();

    expect(podfile, startsWith("platform :ios, '15.0'"));
    expect(deploymentTargets, isNotEmpty);
    expect(deploymentTargets, everyElement('15.0'));
    expect(project, isNot(contains('IPHONEOS_DEPLOYMENT_TARGET = 13.0;')));
    expect(
      frameworkInfo,
      matches(RegExp(r'<key>MinimumOSVersion</key>\s*<string>15\.0</string>')),
    );
  });

  test('missing Podfile.lock uses an isolated secretless bootstrap job', () {
    final workflow = _read('.github/workflows/core-002-ios-physical.yml');
    final plan = _job(workflow, 'plan');
    final bootstrap = _job(workflow, 'pod_lock_bootstrap');
    final build = _job(workflow, 'build');
    final aggregate = _job(workflow, 'aggregate');

    expect(plan, contains('pod_lock_tracked:'));
    expect(plan, contains('git ls-files --error-unmatch -- ios/Podfile.lock'));

    expect(
      bootstrap,
      contains("needs.plan.outputs.pod_lock_tracked == 'false'"),
    );
    expect(bootstrap, contains('runs-on: macos-15'));
    expect(workflow, contains('BOOTSTRAP_XCODE_VERSION: "26.2"'));
    expect(
      bootstrap,
      contains(r'/Applications/Xcode_${BOOTSTRAP_XCODE_VERSION}.app'),
    );
    expect(bootstrap, contains(r'flutter-version: ${{ env.FLUTTER_VERSION }}'));
    expect(bootstrap, contains('flutter pub get'));
    expect(bootstrap, contains('(cd ios && pod install)'));
    expect(
      bootstrap,
      contains(r'path: ${{ runner.temp }}/core-002-pod-lock/Podfile.lock'),
    );
    expect(bootstrap, isNot(contains('environment:')));
    expect(bootstrap, isNot(contains('id-token: write')));
    expect(bootstrap, isNot(contains('secrets.')));
    expect(bootstrap, isNot(contains('APPLE_')));
    expect(bootstrap, isNot(contains('GCP_')));
    expect(bootstrap, isNot(contains('FIREBASE_')));
    expect(bootstrap, isNot(contains('FYP_CORE_002_EMAIL')));
    expect(bootstrap, isNot(contains('FYP_CORE_002_PASSWORD')));
    expect(bootstrap, isNot(contains('google-github-actions/')));
    expect(bootstrap, isNot(contains('xcodebuild build-for-testing')));
    expect(
      bootstrap.indexOf('Resolve CocoaPods lockfile'),
      lessThan(bootstrap.indexOf('Upload generated CocoaPods lockfile')),
    );
    expect(
      bootstrap.indexOf('Upload generated CocoaPods lockfile'),
      lessThan(bootstrap.indexOf('Block pilot until')),
    );
    expect(
      bootstrap.indexOf('Block pilot until'),
      lessThan(bootstrap.indexOf('Remove transient CocoaPods lockfile')),
    );

    expect(build, contains("needs.plan.outputs.pod_lock_tracked == 'true'"));
    expect(build, contains('environment: core-002-ios-lab'));
    expect(build, contains('(cd ios && pod install --deployment)'));
    expect(build, isNot(contains('(cd ios && pod install)')));
    expect(
      aggregate,
      contains("needs.plan.outputs.pod_lock_tracked == 'true'"),
    );
  });

  test('feature branch push can reach only the secretless bootstrap', () {
    final workflow = _read('.github/workflows/core-002-ios-physical.yml');
    final plan = _job(workflow, 'plan');
    final bootstrap = _job(workflow, 'pod_lock_bootstrap');
    final build = _job(workflow, 'build');
    final sample = _job(workflow, 'sample');
    final aggregate = _job(workflow, 'aggregate');

    expect(
      workflow,
      contains(
        '  push:\n'
        '    branches:\n'
        '      - feat/core-002-market-performance-tracing-v1\n'
        '  workflow_dispatch:',
      ),
    );
    expect(plan, contains(r'[[ "$GITHUB_EVENT_NAME" == "push" ]]'));
    expect(
      plan,
      contains(
        r'[[ "$GITHUB_REF" != "refs/heads/feat/core-002-market-performance-tracing-v1" ]]',
      ),
    );
    expect(
      plan,
      contains(r'[[ "$GITHUB_EVENT_NAME" == "workflow_dispatch" ]]'),
    );

    expect(bootstrap, contains("github.event_name == 'push'"));
    expect(
      bootstrap,
      contains(
        "github.ref == 'refs/heads/feat/core-002-market-performance-tracing-v1'",
      ),
    );
    expect(bootstrap, contains("github.event_name == 'workflow_dispatch'"));

    for (final protectedJob in <String>[build, sample, aggregate]) {
      expect(
        protectedJob,
        contains("github.event_name == 'workflow_dispatch'"),
      );
    }
    expect(build, contains('environment: core-002-ios-lab'));
    expect(sample, contains('id-token: write'));
    expect(aggregate, isNot(contains('id-token: write')));
  });

  test('runner context is absent from unsupported job-level env blocks', () {
    final workflow = _read('.github/workflows/core-002-ios-physical.yml');
    final jobEnvBlocks = _jobLevelEnvBlocks(workflow).toList();

    expect(jobEnvBlocks, isNotEmpty);
    for (final envBlock in jobEnvBlocks) {
      expect(envBlock, isNot(contains(r'${{ runner.')));
    }
    expect(workflow, contains(r'${{ runner.temp }}'));
  });
}
