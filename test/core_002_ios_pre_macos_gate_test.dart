import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Normalizza i fine riga: su Windows il checkout puo' produrre CRLF e le
/// asserzioni sul contratto del workflow ragionano su righe, non su byte.
String _read(String path) =>
    File(path).readAsStringSync().replaceAll('\r\n', '\n');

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

  group('manifesto della privacy', () {
    // Obbligatorio da maggio 2024. Mancava, e senza il caricamento su App
    // Store Connect si ferma con ITMS-91061. Non lo aggiungono ne' `flutter`
    // ne' `pod install`: qui si verifica che ci sia E che sia REGISTRATO, che
    // sono due cose diverse.
    test('esiste e dichiara la posizione dell\'app sul tracciamento', () {
      final manifesto = File('ios/Runner/PrivacyInfo.xcprivacy');
      expect(
        manifesto.existsSync(),
        isTrue,
        reason: 'ios/Runner/PrivacyInfo.xcprivacy non esiste',
      );

      final testo = _read('ios/Runner/PrivacyInfo.xcprivacy');
      for (final chiave in [
        'NSPrivacyTracking',
        'NSPrivacyTrackingDomains',
        'NSPrivacyAccessedAPITypes',
        'NSPrivacyCollectedDataTypes',
      ]) {
        expect(
          testo,
          contains('<key>$chiave</key>'),
          reason: 'chiave obbligatoria assente: $chiave',
        );
      }

      // Nessun SDK pubblicitario, nessun IDFA, nessun ATTrackingManager.
      expect(
        testo,
        matches(
          RegExp(r'<key>NSPrivacyTracking</key>\s*<false/>', multiLine: true),
        ),
      );
      // Un dominio elencato con `NSPrivacyTracking` a `false` è una
      // contraddizione che Apple respinge: qui l'array deve restare vuoto.
      expect(
        testo,
        matches(
          RegExp(
            r'<key>NSPrivacyTrackingDomains</key>\s*<array/>',
            multiLine: true,
          ),
        ),
      );
    });

    test('è registrato nel target, non solo appoggiato nella cartella', () {
      // IL MODO IN CUI QUESTA COSA FALLISCE IN SILENZIO: il file sta nel
      // repository, sembra fatto, e non finisce dentro l'app perché nessuno
      // l'ha messo nella fase Resources. Apple lo segnala solo al caricamento.
      final progetto = _read('ios/Runner.xcodeproj/project.pbxproj');

      final riferimento = RegExp(
        r'([0-9A-F]{24}) /\* PrivacyInfo\.xcprivacy \*/ = \{isa = PBXFileReference;[^}]*path = PrivacyInfo\.xcprivacy;',
      ).firstMatch(progetto);
      expect(
        riferimento,
        isNotNull,
        reason: 'nessuna PBXFileReference per PrivacyInfo.xcprivacy',
      );
      final idFile = riferimento!.group(1)!;

      final costruzione = RegExp(
        r'([0-9A-F]{24}) /\* PrivacyInfo\.xcprivacy in Resources \*/ = \{isa = PBXBuildFile; fileRef = ([0-9A-F]{24})',
      ).firstMatch(progetto);
      expect(
        costruzione,
        isNotNull,
        reason: 'nessuna PBXBuildFile per PrivacyInfo.xcprivacy',
      );
      expect(
        costruzione!.group(2),
        idFile,
        reason: 'la PBXBuildFile punta a un file diverso',
      );
      final idCostruzione = costruzione.group(1)!;

      // Nel gruppo Runner: senza, il file non si vede in Xcode.
      expect(
        progetto,
        contains('$idFile /* PrivacyInfo.xcprivacy */,'),
        reason: 'non elencato fra i figli del gruppo Runner',
      );

      // Nella fase Resources del target Runner: è QUESTA che lo mette dentro
      // l'app. Le altre tre righe da sole non servono a niente.
      final resources = RegExp(
        r'97C146EC1CF9000F007C117D /\* Resources \*/ = \{.*?runOnlyForDeploymentPostprocessing',
        dotAll: true,
      ).firstMatch(progetto);
      expect(resources, isNotNull, reason: 'fase Resources non trovata');
      expect(
        resources!.group(0),
        contains('$idCostruzione /* PrivacyInfo.xcprivacy in Resources */'),
        reason: 'il manifesto non entra nel bundle: manca dalla fase Resources',
      );
    });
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

  test('nothing but a manual dispatch can reach the physical pipeline', () {
    // Contratto piu' stretto del precedente: prima un push sul branch di
    // feature avviava un campione fisico. Qui il trigger `push` non esiste
    // proprio, quindi spingere un commit non puo' accendere iPhone reali
    // ne' consumare quota Test Lab.
    final workflow = _read('.github/workflows/core-002-ios-physical.yml');
    final plan = _job(workflow, 'plan');
    final bootstrap = _job(workflow, 'pod_lock_bootstrap');
    final build = _job(workflow, 'build');
    final sample = _job(workflow, 'sample');
    final aggregate = _job(workflow, 'aggregate');

    expect(workflow, contains('on:\n  workflow_dispatch:'));
    expect(workflow, isNot(contains('\n  push:')));
    expect(workflow, isNot(contains("github.event_name == 'push'")));
    expect(plan, isNot(contains(r'== "push"')));

    // Il ref dispatchato deve essere il branch di evidence, non il vecchio
    // branch di tracing isolato.
    expect(
      plan,
      contains(r'[[ "$GITHUB_EVENT_NAME" == "workflow_dispatch" ]]'),
    );
    expect(
      plan,
      contains(
        r'[[ "$GITHUB_REF" != "refs/heads/evidence/market-core-002-ios-v1" ]]',
      ),
    );
    expect(
      workflow,
      isNot(contains('feat/core-002-market-performance-tracing-v1')),
    );

    for (final protectedJob in <String>[bootstrap, build, sample, aggregate]) {
      expect(
        protectedJob,
        contains("github.event_name == 'workflow_dispatch'"),
      );
    }
    expect(build, contains('environment: core-002-ios-lab'));
    expect(sample, contains('id-token: write'));
    expect(aggregate, isNot(contains('id-token: write')));
  });

  test('la campagna da 20 richiede il token di conferma esatto', () {
    final plan = _job(
      _read('.github/workflows/core-002-ios-physical.yml'),
      'plan',
    );
    expect(
      plan,
      contains(r'if [[ "$CAMPAIGN_CONFIRMATION" != "RUN-CORE-002-IOS-20" ]]'),
    );
    expect(plan, contains('expected_runs=20'));
    expect(plan, contains('expected_runs=1'));
  });

  test('Test Lab non registra video del catalogo beta', () {
    // Il test iOS gira contro `fanta-youpong-beta` REALE, il cui listino
    // contiene nomi di atleti veri. La evidence CORE-002 e' fatta di durate e
    // conteggi: un video non aggiunge nulla e creerebbe un artifact visuale di
    // dati personali. Questo gate impedisce che qualcuno lo riattivi per sbaglio.
    final workflow = _read('.github/workflows/core-002-ios-physical.yml');
    final sample = _job(workflow, 'sample');

    // Una sola invocazione canonica: se ne comparisse una seconda, il flag
    // andrebbe verificato anche li'.
    expect(
      '--type=xctest'.allMatches(sample).length,
      1,
      reason: 'il comando Test Lab deve restare unico',
    );
    expect(sample, contains(r'--no-record-video \'));
    expect(sample, isNot(contains('--record-video')));

    // Gli artifact che servono alla evidence non devono essere toccati.
    expect(sample, contains('--results-bucket='));
    expect(sample, contains('--results-dir='));
    expect(
      sample,
      contains('--results-history-name=core-002-ios-process-cold'),
    );
  });

  test('la capacita di firma e provata da codesign, non dedotta', () {
    // Il primo pilot e' morto perche' `security set-key-partition-list` esce
    // non-zero sui runner ospitati anche quando la chiave resta usabile, e
    // `set -e` uccideva lo step prima di ogni validazione. La correzione non
    // deve degradare in un `|| true`: il codice di uscita va catturato e la
    // decisione va presa da una firma reale.
    final signing = _job(
      _read('.github/workflows/core-002-ios-physical.yml'),
      'build',
    );

    // Il return code e' catturato, non ignorato.
    expect(signing, contains('partition_rc=\$?'));
    expect(
      signing,
      isNot(
        contains(
          'security set-key-partition-list \\\n            -S apple-tool:,apple:,codesign: \\\n            -s \\\n            -k "\$TEMP_KEYCHAIN_PASSWORD" \\\n            "\$keychain_path" || true',
        ),
      ),
    );
    expect(signing, isNot(contains('set-key-partition-list ... || true')));

    // Esiste una prova di firma reale, verificata.
    expect(signing, contains('codesign --force --timestamp=none'));
    expect(signing, contains('codesign --verify --strict'));
    expect(signing, contains(r'probe_sign_rc=$?'));
    expect(signing, contains(r'probe_verify_rc=$?'));

    // Il probe e' fail-closed e blocca prima di build/Test Lab.
    expect(signing, contains('::error::Signing capability probe failed'));
    final probeGuard = signing.indexOf(
      '::error::Signing capability probe failed',
    );
    final flutterBuild = signing.indexOf('Generate Flutter iOS configuration');
    expect(probeGuard, isNonNegative);
    expect(
      probeGuard,
      lessThan(flutterBuild),
      reason: 'il probe deve fallire prima di qualunque build',
    );

    // Un partition rc non-zero non passa in silenzio.
    expect(
      signing,
      contains(
        '::warning::partition-list returned non-zero but signing capability '
        'was successfully verified by codesign probe.',
      ),
    );

    // Il file firmato e' una copia temporanea, rimossa.
    expect(signing, contains('cp /usr/bin/true "\$probe_binary"'));
    expect(signing, contains('rm -f "\$probe_binary"'));

    // Il cleanup del materiale di firma resta.
    expect(signing, contains('Remove signing material'));
  });

  test('la decodifica del provisioning dice quale comando fallisce', () {
    // Secondo pilot: lo step usciva 1 subito dopo il codesign probe senza
    // annotazione, perche' `security cms -D` e `plutil -lint` morivano muti
    // sotto `set -e`. Qui si pretende che l'esito di ciascuno sia catturato e
    // riportato, senza esporre il contenuto del profilo.
    final build = _job(
      _read('.github/workflows/core-002-ios-physical.yml'),
      'build',
    );

    // Entrambi i return code sono catturati.
    expect(build, contains(r'cms_rc=$?'));
    expect(build, contains(r'plutil_rc=$?'));

    // stdout (plist) e stderr (diagnostica) su destinazioni separate: se
    // finissero insieme, il plist sarebbe corrotto dai messaggi di security.
    expect(build, contains('> "\$app_profile_plist" 2> "\$cms_stderr"'));
    expect(
      build,
      isNot(
        contains(
          'security cms -D -i "\$app_profile_source" > "\$app_profile_plist"\n',
        ),
      ),
    );

    // plutil parte solo dopo un decode riuscito.
    final cmsGuard = build.indexOf(
      'App provisioning profile CMS decode failed',
    );
    final plutilRun = build.indexOf(
      'plutil -lint "\$app_profile_plist" > /dev/null 2>&1',
    );
    expect(cmsGuard, isNonNegative);
    expect(plutilRun, greaterThan(cmsGuard));

    // Entrambi fail-closed.
    expect(
      build,
      contains(
        '::error::App provisioning profile CMS decode failed: rc=%s, class=%s.',
      ),
    );
    expect(
      build,
      contains(
        '::error::Decoded provisioning profile is not a valid plist: rc=%s.',
      ),
    );
    expect(
      build,
      isNot(contains('security cms -D -i "\$app_profile_source" || true')),
    );
    expect(
      build,
      isNot(contains('plutil -lint "\$app_profile_plist" || true')),
    );

    // Nessun contenuto del profilo viene stampato: solo metadati e classe.
    expect(build, contains('app profile: exists=yes bytes=%s kind=%s'));
    expect(build, contains('Lo stderr integrale NON viene stampato'));
    expect(build, isNot(contains(r'cat "$app_profile_plist"')));
    // Lo stderr di security viene classificato, non riversato nel log.
    expect(build, isNot(contains(r'printf "%s" "$(cat "$cms_stderr")"')));
    expect(build, contains(r'rm -f "$cms_stderr"'));

    // Le validazioni semantiche successive restano tutte.
    for (final guard in <String>[
      'App provisioning profile TeamIdentifier is not the approved team',
      'App provisioning profile application identifier is not approved',
      'App provisioning profile is not development-eligible',
      'App provisioning profile does not support iOS',
      'App provisioning profile has no ExpirationDate',
      'App provisioning profile is expired',
      'Provisioning profile certificate does not match an imported Apple Development identity',
    ]) {
      expect(build, contains(guard));
    }

    // Il probe di firma e il cleanup restano al loro posto.
    expect(build, contains('codesign --verify --strict'));
    expect(build, contains('Remove signing material'));
  });

  test('il preflight distingue chiave assente da estrazione fallita', () {
    // Terzo pilot: cms rc=0, plutil lint rc=0, poi morte muta in una delle
    // cinque `plutil -extract`. Quel comando esce non-zero sia per chiave
    // mancante sia per formato non estraibile: i due casi vanno separati,
    // altrimenti si accusa il profilo sbagliato.
    final build = _job(
      _read('.github/workflows/core-002-ios-physical.yml'),
      'build',
    );

    // Preflight plistlib sul plist gia' decodificato.
    expect(build, contains('import plistlib'));
    expect(build, contains(r'python3 - "$app_profile_plist"'));

    // Tutte e cinque le chiavi sono ispezionate.
    for (final key in <String>[
      'TeamIdentifier',
      'Entitlements.application-identifier',
      'Entitlements.get-task-allow',
      'Platform',
      'ExpirationDate',
    ]) {
      expect(build, contains(key));
    }

    // L'output e' limitato a presenza e tipo, e la chiave mancante e'
    // nominata esplicitamente.
    expect(build, contains('profile key {label}: MISSING'));
    expect(build, contains('profile key {label}: PRESENT type={kind}'));
    expect(
      build,
      contains('::error::Required provisioning key {label} is missing.'),
    );
    expect(build, contains(r'local preflight_rc=$?'));

    // Ogni estrazione ha il proprio rc e fallisce in modo nominativo, senza
    // stampare il valore.
    expect(build, contains('extract_field()'));
    // L'helper cattura il proprio return code invece di lasciarlo a `set -e`.
    expect(
      RegExp(r'extract_field\(\) \{[\s\S]{0,600}?rc=\$\?').hasMatch(build),
      isTrue,
      reason: 'extract_field deve catturare il rc di plutil',
    );
    expect(
      build,
      contains(
        '::error::Provisioning extraction failed for %s: rc=%s, format=%s, '
        'class=%s.',
      ),
    );
    // Lo stderr di plutil va classificato, non soppresso: sopprimerlo aveva
    // lasciato senza spiegazione il fallimento di `Platform json`.
    expect(build, isNot(contains(r'"$app_profile_plist" 2>/dev/null')));
    expect(build, contains(r'2> "$err_file"'));
    expect(build, contains("failure_class='output-format-unsupported'"));

    // Platform: `json` non porta a termine l'estrazione su questo runner
    // (pilot 31961944029, rc=1). `xml1` e' il formato documentato per gli
    // array dei provisioning profile.
    expect(build, contains("extract_field 'Platform' 'Platform' xml1"));
    expect(build, isNot(contains("'Platform' json")));

    // Gli altri quattro formati restano invariati.
    expect(
      build,
      contains("extract_field 'TeamIdentifier.0' 'TeamIdentifier.0' raw"),
    );
    expect(build, contains("'Entitlements.application-identifier' raw"));
    expect(build, contains("'Entitlements.get-task-allow' raw"));
    expect(
      build,
      contains("extract_field 'ExpirationDate' 'ExpirationDate' raw"),
    );

    // "contiene iOS" e' verificato sull'array vero, non come sottostringa
    // dell'XML, e resta fail-closed.
    expect(build, contains('entry.strip().lower() == "ios"'));
    expect(build, contains('app profile: platform supports iOS:'));
    expect(
      build,
      contains('::error::App provisioning profile does not support iOS.'),
    );
    // Il contenuto dell'array non viene mai stampato.
    expect(build, isNot(contains(r'echo "$platforms"')));
    expect(build, contains("extract_field 'Entitlements.get-task-allow'"));

    // L'helper NON deve essere invocato in command substitution: li' il suo
    // `::error::` finirebbe nel valore catturato e il suo `exit 1` chiuderebbe
    // solo la subshell, facendo morire lo step in silenzio (pilot
    // 31959294579). Il valore passa da EXTRACT_VALUE.
    expect(
      RegExp(r'=\s*"\$\(\s*\n?\s*extract_field').hasMatch(build),
      isFalse,
      reason: 'extract_field non deve girare in una subshell',
    );
    expect(
      RegExp(r'="\$EXTRACT_VALUE"').allMatches(build).length,
      5,
      reason: 'le cinque estrazioni leggono il valore dalla variabile',
    );

    // Nessun valore del provisioning finisce nei log.
    for (final leak in <String>[
      r'echo "$team"',
      r'echo "$application_identifier"',
      r'echo "$get_task_allow"',
      r'echo "$expiration"',
    ]) {
      expect(build, isNot(contains(leak)));
    }

    // Le validazioni semantiche restano fail-closed, nessuna declassata.
    for (final guard in <String>[
      'App provisioning profile TeamIdentifier is not the approved team',
      'App provisioning profile application identifier is not approved',
      'App provisioning profile is not development-eligible',
      'App provisioning profile does not support iOS',
      'Provisioning profile certificate does not match an imported Apple Development identity',
    ]) {
      expect(build, contains('::error::$guard'));
    }

    // La strumentazione precedente resta.
    expect(build, contains('codesign --verify --strict'));
    expect(build, contains(r'cms_rc=$?'));
    expect(build, contains(r'plutil_rc=$?'));
    expect(build, contains('Remove signing material'));
  });

  test('la discovery risolve anche il target di test', () {
    // `-showBuildSettings` sullo schema emette solo i target della build
    // action, e Runner.xcscheme ne dichiara uno solo: RunnerTests sta nei
    // Testables. Senza `build-for-testing` la validazione cercava un target
    // che xcodebuild non aveva motivo di risolvere (pilot 31962858935).
    final build = _job(
      _read('.github/workflows/core-002-ios-physical.yml'),
      'build',
    );
    final scheme = _read(
      'ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme',
    );

    // Il presupposto del fix, verificato sul progetto reale.
    final buildEntries = scheme.substring(
      scheme.indexOf('<BuildActionEntries>'),
      scheme.indexOf('</BuildActionEntries>'),
    );
    expect(buildEntries, isNot(contains('RunnerTests')));
    expect(scheme, contains('BlueprintName = "RunnerTests"'));

    expect(build, contains('xcodebuild -showBuildSettings build-for-testing'));
    expect(build, contains('Missing effective build settings for'));
    // I nomi dei target risolti vengono riportati: se ne mancasse uno si vede.
    expect(build, contains('xcode build settings: targets='));
  });

  test('la firma e manuale e usa il profilo gia installato', () {
    // `Automatic` pretende che Xcode risolva o rigeneri il profilo dal portale
    // Apple: senza account collegato il runner non puo', e il build moriva con
    // "No profiles for 'com.fantayoupong.ios' were found" (pilot 31964185164). Il
    // profilo pero' era installato e validato: serve la firma manuale.
    final workflow = _read('.github/workflows/core-002-ios-physical.yml');
    final build = _job(workflow, 'build');

    // Nessun ritorno all'automatico e nessun accesso al portale Apple.
    expect(build, isNot(contains('CODE_SIGN_STYLE=Automatic')));
    expect(build, isNot(contains('APP_STORE_CONNECT')));
    // Il flag non deve comparire come ARGOMENTO (nei commenti si', per
    // spiegare perche' non lo usiamo).
    final argomenti = workflow
        .split('\n')
        .map((line) => line.trim())
        .where((line) => !line.startsWith('#'));
    expect(
      argomenti.where((line) => line.startsWith('-allowProvisioningUpdates')),
      isEmpty,
    );

    // Discovery e build reale devono usare la STESSA configurazione.
    expect(
      'CODE_SIGN_STYLE=Manual'.allMatches(build).length,
      2,
      reason: 'discovery e build-for-testing devono concordare',
    );
    expect(
      'PROVISIONING_PROFILE_SPECIFIER="\$APP_PROFILE_UUID"'
          .allMatches(build)
          .length,
      2,
    );
    expect(
      'CODE_SIGN_IDENTITY="Apple Development"'.allMatches(build).length,
      2,
    );

    // Il profilo usato e' quello gia' validato dal workflow, non un duplicato.
    expect(
      build,
      contains(r'PROVISIONING_PROFILE_SPECIFIER="$APP_PROFILE_UUID"'),
    );

    // La firma manuale resta fail-closed: non basta che compili.
    expect(build, contains('is not using manual signing.'));
    expect(build, contains('has no provisioning profile specifier.'));
    expect(build, contains('uses an unexpected provisioning profile.'));
    expect(
      build,
      contains('is not signed with an Apple Development identity.'),
    );

    // Nessun secret nuovo diventa obbligatorio: il profilo di test resta
    // opzionale finche' un build non ne dimostra la necessita'.
    expect(
      build,
      contains(r'if [[ -n "${APPLE_TEST_PROVISION_PROFILE_BASE64:-}" ]]'),
    );

    // Lo schema Xcode non viene modificato per far passare la firma.
    final scheme = _read(
      'ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme',
    );
    final buildEntries = scheme.substring(
      scheme.indexOf('<BuildActionEntries>'),
      scheme.indexOf('</BuildActionEntries>'),
    );
    expect(buildEntries, isNot(contains('RunnerTests')));
  });

  test('sample rejects any non-Test-Lab GCP project before Google auth', () {
    final workflow = _read('.github/workflows/core-002-ios-physical.yml');
    final sample = _job(workflow, 'sample');
    final validationIndex = sample.indexOf(
      '- name: Validate Test Lab configuration',
    );
    final projectGuardIndex = sample.indexOf(
      r'if [[ "${GCP_PROJECT_ID:-}" != "fyp-ios-test-lab" ]]; then',
    );
    final firstGoogleAuthIndex = sample.indexOf(
      '- name: Authenticate for Google Cloud CLI setup',
    );

    expect(validationIndex, isNonNegative);
    expect(projectGuardIndex, greaterThan(validationIndex));
    expect(firstGoogleAuthIndex, greaterThan(projectGuardIndex));
    expect(
      sample,
      contains('GCP_PROJECT_ID must exactly equal fyp-ios-test-lab.'),
    );
  });

  test('physical XCTest uses a three-minute timeout without retries', () {
    final workflow = _read('.github/workflows/core-002-ios-physical.yml');
    final sample = _job(workflow, 'sample');

    expect(sample, contains(r'--timeout=3m \'));
    expect(sample, isNot(contains('--timeout=5m')));
    expect(sample, contains(r'--num-flaky-test-attempts=0 \'));
    expect(
      RegExp(r'gcloud --quiet firebase test ios run').allMatches(sample),
      hasLength(1),
    );
  });

  test('signing profiles are installed and cleaned from both Xcode paths', () {
    final workflow = _read('.github/workflows/core-002-ios-physical.yml');
    final build = _job(workflow, 'build');

    expect(
      build,
      contains(r'$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles'),
    );
    expect(
      build,
      contains(r'$HOME/Library/MobileDevice/Provisioning Profiles'),
    );
    expect(build, contains(r'install -m 600 "$source_path" "$installed_path"'));
    expect(
      build,
      contains(r'''printf '%s\n' "$installed_path" >> "$installed_profiles"'''),
    );
    expect(build, contains(r'done < "$SIGNING_ROOT/installed-profiles.txt"'));
  });

  test('app profile eligibility is validated before xcodebuild', () {
    final workflow = _read('.github/workflows/core-002-ios-physical.yml');
    final build = _job(workflow, 'build');
    final validationIndex = build.indexOf('validate_app_profile()');
    final xcodebuildIndex = build.indexOf('xcodebuild build-for-testing');

    expect(validationIndex, isNonNegative);
    expect(xcodebuildIndex, greaterThan(validationIndex));
    expect(build, contains('TH3W7L75QT.com.fantayoupong.ios'));
    expect(build, contains('Entitlements.application-identifier'));
    expect(build, contains('Entitlements.get-task-allow'));
    expect(build, contains('Platform'));
    expect(build, contains('ExpirationDate'));
    expect(build, contains('DeveloperCertificates'));
    expect(build, contains('profile certificate does not match'));
  });

  test('Apple Development identity and effective settings are gated', () {
    final workflow = _read('.github/workflows/core-002-ios-physical.yml');
    final build = _job(workflow, 'build');
    final identityIndex = build.indexOf(
      'security find-identity -v -p codesigning',
    );
    final settingsIndex = build.indexOf('xcodebuild -showBuildSettings');
    final buildIndex = build.indexOf('xcodebuild build-for-testing');

    expect(identityIndex, isNonNegative);
    expect(settingsIndex, greaterThan(identityIndex));
    expect(buildIndex, greaterThan(settingsIndex));
    expect(build, contains('Apple Development:'));
    for (final setting in <String>[
      'PRODUCT_BUNDLE_IDENTIFIER',
      'CODE_SIGN_STYLE',
      'DEVELOPMENT_TEAM',
      'CODE_SIGN_IDENTITY',
      'PROVISIONING_PROFILE_SPECIFIER',
      'PROVISIONING_PROFILE',
      'CODE_SIGNING_ALLOWED',
      'CODE_SIGNING_REQUIRED',
    ]) {
      expect(build, contains(setting));
    }
    expect(build, contains('com.fantayoupong.ios.RunnerTests'));
    expect(build, contains('target_name = header_match.group(1)'));
    expect(
      build,
      contains(
        'current_target = '
        'target_name if target_name in expected_bundles else None',
      ),
    );
  });

  test('aggregation skips when the physical sample job was skipped', () {
    final workflow = _read('.github/workflows/core-002-ios-physical.yml');
    final aggregate = _job(workflow, 'aggregate');

    expect(aggregate, contains('      - build'));
    expect(aggregate, contains("needs.build.result == 'success'"));
    expect(aggregate, contains("needs.sample.result != 'skipped'"));
    expect(aggregate, contains("github.event_name == 'workflow_dispatch'"));
  });

  test('protected tuple is sourced from variables and catalog validated', () {
    final workflow = _read('.github/workflows/core-002-ios-physical.yml');
    final build = _job(workflow, 'build');
    final sample = _job(workflow, 'sample');

    for (final job in <String>[build, sample]) {
      expect(job, contains(r'MODEL_ID: ${{ vars.MODEL_ID }}'));
      expect(job, contains(r'IOS_VERSION: ${{ vars.IOS_VERSION }}'));
      expect(job, contains(r'XCODE_VERSION: ${{ vars.XCODE_VERSION }}'));
    }
    expect(sample, contains('model.get("id") != model_id'));
    expect(sample, contains('version.get("id") != ios_version'));
    expect(sample, contains('model.get("supportedVersionIds", [])'));
    expect(sample, contains('version.get("supportedXcodeVersionIds", [])'));
    expect(sample, contains('str(model.get("formFactor", "")).upper()'));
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
