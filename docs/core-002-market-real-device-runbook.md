# CORE-002 Market real-device runbook

Use a physical Android device on online Wi-Fi. This is local collection only: do not deploy, push, change Firebase, clear user data, or send telemetry. Keep raw logs and generated files outside Git; real measurements are never committed automatically.

## Frozen acceptance boundary

`FYP-CORE-002` in the frozen catalog v3.2.1.3 requires:

- a timeline distinguishing auth, entitlement, query, indices, mapping, BLoC, and rendering;
- P50 and P95 measured on real Android and iOS target devices;
- tracing without personal data.

The frozen task does **not** prescribe 20 cold samples, 20 warm samples, or a warm-cache cohort. Twenty completed cold runs are the local V2 collection protocol used to make the Android percentile evidence repeatable; they are not a catalog acceptance threshold.

1. In PowerShell, enter this worktree, resolve ADB from `PATH` or the standard Android SDK location, verify it, select the one connected physical device, and make a local capture folder. Record `online-wifi` in each scenario file name or in the operator checklist; do not infer network state beyond trace snapshot metadata.

   ```powershell
   Set-Location 'C:\Users\gabri\FYP\FYPUSer\fyp-core-002-performance-tracing-v1'
   $adbPath = (Get-Command adb.exe -ErrorAction SilentlyContinue).Source
   if (-not $adbPath) { $adbPath = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe' }
   if (-not (Test-Path -LiteralPath $adbPath)) { throw "adb.exe not found: $adbPath" }
   $serial = '<physical-android-serial>'
   & $adbPath devices -l
   & $adbPath -s $serial get-state
   $captureRoot = Join-Path $env:USERPROFILE 'fyp-market-traces'
   New-Item -ItemType Directory -Force -Path $captureRoot | Out-Null
   function Start-MarketTraceCapture([string] $logPath) {
     $rawDeviceLogcatSince = & $adbPath -s $serial shell date +%s.%3N | Select-Object -First 1
     if (-not $rawDeviceLogcatSince) { throw 'Device did not return a logcat epoch timestamp.' }
     $deviceLogcatSince = $rawDeviceLogcatSince.Trim()
     if ($deviceLogcatSince -notmatch '^\d+\.\d{3}$') { throw "Invalid device logcat epoch timestamp: $deviceLogcatSince" }
     Start-Job -ArgumentList $adbPath, $serial, $logPath, $deviceLogcatSince -ScriptBlock {
       param($jobAdbPath, $jobSerial, $jobLogPath, $jobLogcatSince)
       & $jobAdbPath -s $jobSerial logcat -T $jobLogcatSince -v threadtime |
         Select-String -SimpleMatch '[market-trace]' |
         ForEach-Object { $_.Line } |
         Set-Content -LiteralPath $jobLogPath
     }
   }
   ```

2. Build the beta profile APK with the beta environment and the exclusive trace flag, then install it on that selected device.

   ```powershell
   flutter build apk --profile --flavor beta --dart-define=FYP_ENV=beta --dart-define=FYP_MARKET_TRACE=true
   & $adbPath -s $serial install -r .\build\app\outputs\flutter-apk\app-beta-profile.apk
   ```

3. For the local V2 protocol, collect **20 completed online-Wi-Fi process-cold runs**. Start one scenario capture at the exact selected-device epoch timestamp taken immediately before its background job starts. It writes only `[market-trace]` lines and neither clears device-wide logcat nor stores unrelated diagnostics. Then repeat only force-stop, monkey relaunch, and Market navigation until 20 runs reach `meaningfulRender`. “Process-cold” means its static session cache is cold; Firestore persistence is not cleared and can still report cache/server in the trace. Do not count automation failures or trace-bearing incomplete runs as completed samples.

   ```powershell
   $coldLog = Join-Path $captureRoot 'core-002-online-wifi-process-cold-20.raw.log'
   $coldCapture = Start-MarketTraceCapture $coldLog
   & $adbPath -s $serial shell am force-stop com.mav.fyp.beta
   & $adbPath -s $serial shell monkey -p com.mav.fyp.beta 1
   # Operator: open Market; repeat only force-stop -> monkey relaunch -> manual Market navigation until 20 runs reach meaningful render.
   Stop-Job -Job $coldCapture
   Receive-Job -Job $coldCapture
   Remove-Job -Job $coldCapture
   ```

4. Do **not** attempt a warm leave/revisit cohort. `StatefulShellRoute.indexedStack` preserves the Market branch, and `LoadMarketDraft` is dispatched only by the retained route owner's `initState()`. Therefore `Market → Home → Market` emits no second trace. There is no ordinary, stable, repeatable production user flow that remounts Market while preserving the five-minute in-memory catalog cache. The frozen task does not require warm measurements, so their absence is not a CORE-002 blocker.

5. Offline B02 probes cannot currently enter the Market path through production UI. With Wi-Fi and mobile data disabled, `ConnectionGate` places an opaque full-screen blocker above the router; the Market tab may remain mounted underneath but is not reachable. Three V2 USB-controlled 30-second probes confirmed zero Market trace lines. Classify this as **pre-Market blocked by the production connection gate**, not as a B02 incomplete/error and not as an unmatched B02 Future. Do not bypass the gate or add a debug route.

6. Aggregate the completed cold raw log locally; preserve its raw log, CSV, and Markdown under `$captureRoot`, outside Git.

   ```powershell
   dart run tool/market_trace_summary.dart --input $coldLog --csv (Join-Path $captureRoot 'core-002-online-wifi-process-cold-20.csv') --markdown (Join-Path $captureRoot 'core-002-online-wifi-process-cold-20.md')
   ```

P50 and P95 are calculated only from completed supplied runs. The cold count above is a local protocol sample count, not a performance target; no target is defined.

## iOS

**WAITING FOR REAL IOS DEVICE EVIDENCE** — no simulator substitution.

The procedure below is planned but has **not been executed**. It describes the
committed `.github/workflows/core-002-ios-physical.yml` workflow; it does not
claim an iOS result. Run the `pilot` dispatch first. Only after its build,
physical-device execution, marker extraction, and summary all pass may an
authorized operator explicitly approve a separate `campaign` dispatch by
entering `RUN-CORE-002-IOS-20`. Campaign mode creates exactly 20 serial Test
Lab executions (`max-parallel: 1`) and builds the signed XCTest product once
for that campaign. Never substitute a simulator.

### External prerequisites and immutable cohort

The first lock-bootstrap dispatch does not require any item in this section.
It runs outside the protected environment and stops after uploading the
macOS-generated `Podfile.lock`. Before a later real pilot dispatch, an
authorized operator must establish all of the following outside this
repository:

- a beta Firebase iOS app for bundle ID `com.mav.fyp`, attached to project
  `fanta-youpong-beta`; this registration and its iOS public options are
  currently **not proven**;
- a protected GitHub environment named `core-002-ios-lab`, with required
  reviewers for the pilot and a new explicit approval before the campaign;
- one installed-compatible Apple development certificate and provisioning
  profile for `com.mav.fyp`; a separate RunnerTests profile may be supplied if
  the app profile does not cover `com.mav.fyp.RunnerTests`;
- a dedicated non-production Google Cloud/Firebase beta project with billing
  enabled. Enable `testing.googleapis.com` and `toolresults.googleapis.com`,
  plus the WIF dependencies `iam.googleapis.com`,
  `cloudresourcemanager.googleapis.com`, `iamcredentials.googleapis.com`, and
  `sts.googleapis.com`;
- a dedicated keyless service account. Grant only the Test Lab permissions
  required by current policy, starting with
  `roles/cloudtestservice.testAdmin` and `roles/firebase.analyticsViewer`.
  Grant explicit custom bucket object/list/create/read permissions when those
  roles do not cover the configured results-bucket operations; re-check the
  effective permissions against current organization policy before dispatch;
- a GitHub OIDC WIF provider whose attribute mapping/condition restricts trust
  with immutable GitHub `repository_id` and `repository_owner_id`, plus the
  protected `core-002-ios-lab` environment and intended ref. Grant the mapped
  GitHub principal `roles/iam.workloadIdentityUser` on only the dedicated
  service account. Do not create, download, or store a service-account JSON
  key;
- a private results bucket in that same beta project, with a bounded retention
  policy/lifecycle and the dedicated service account's required read/write
  access. It must not be a production or public bucket;
- a supported physical iPhone model/iOS/Xcode tuple. Keep `MODEL_ID`,
  `IOS_VERSION`, `XCODE_VERSION`, `en_US`, portrait orientation, Flutter
  `3.44.1`, source revision, fixture state, network class, and workflow inputs
  fixed from the accepted pilot through the campaign. Every campaign sample
  uses the campaign's single shared signed build. Record the selected values;
  do not silently replace an unavailable model or version;
- online Wi-Fi, recorded as `online-wifi`. This is the operator's network
  condition, not an inference that every Firestore read came from the server.

Configure these protected environment **secrets** exactly:

- `APPLE_DEVELOPMENT_P12_BASE64`
- `APPLE_DEVELOPMENT_P12_PASSWORD`
- `APPLE_APP_PROVISION_PROFILE_BASE64`
- `APPLE_TEST_PROVISION_PROFILE_BASE64` (optional when the app profile covers
  the test bundle)
- `APPLE_TEAM_ID`
- `TEMP_KEYCHAIN_PASSWORD`
- `FYP_CORE_002_EMAIL`
- `FYP_CORE_002_PASSWORD`

Configure these protected environment **variables** exactly:

- `XCODE_VERSION`
- `FYP_CORE_002_IOS_FIREBASE_API_KEY`
- `FYP_CORE_002_IOS_FIREBASE_APP_ID`
- `FYP_CORE_002_IOS_FIREBASE_MESSAGING_SENDER_ID`
- `FYP_CORE_002_IOS_FIREBASE_STORAGE_BUCKET` (optional)
- `GCP_PROJECT_ID`
- `GCP_WIF_PROVIDER`
- `GCP_SERVICE_ACCOUNT`
- `RESULTS_BUCKET`
- `MODEL_ID`
- `IOS_VERSION`

The Firebase values above are public app configuration, but keeping them in
protected variables prevents accidental cross-project builds. The test helper
fixes `projectId` to `fanta-youpong-beta` and `iosBundleId` to `com.mav.fyp`
and fails closed when required public values are empty. Do not add a
`GoogleService-Info.plist` or place these values in the production bootstrap.
No App Store Connect API key is needed: the workflow installs the supplied
certificate and provisioning profiles in a temporary keychain and uses them
directly.

### iOS deployment compatibility

The `pubspec.lock` at this revision resolves the FlutterFire
4.17.1-compatible set:
`firebase_core 4.12.1`, `firebase_auth 6.5.6`, `cloud_firestore 6.7.1`,
`firebase_app_check 0.4.5+2`, `firebase_crashlytics 5.2.6`,
`firebase_messaging 16.4.3`, and `firebase_storage 13.4.5`. The authoritative
FlutterFire compatibility table binds that set to Firebase Apple SDK `12.15.0`:
<https://github.com/firebase/flutterfire/blob/main/VERSIONS.md>.

Firebase Apple SDK 12 raised its minimum supported iOS version to `15.0`:
<https://firebase.google.com/support/release-notes/ios#version_1200_-_july_15_2025>.
Firebase Apple SDK `12.15.0` also requires Xcode `26.2` or newer. The secretless
bootstrap therefore selects the repository-pinned
`/Applications/Xcode_26.2.app` available on `macos-15`, rather than the image's
mutable default Xcode symlink. The later protected build still selects its
approved `XCODE_VERSION`, which must independently satisfy that SDK minimum.
The exact cached podspecs for every resolved iOS FlutterFire plugin above also
declare `s.ios.deployment_target = '15.0'`. Therefore `ios/Podfile`, every
explicit `IPHONEOS_DEPLOYMENT_TARGET` in
`ios/Runner.xcodeproj/project.pbxproj`, and the Flutter app framework's
`MinimumOSVersion` in `ios/Flutter/AppFrameworkInfo.plist` are fixed at `15.0`.
The project-level Debug, Profile, and Release values are inherited consistently
by both `Runner` and the hosted `RunnerTests` bundle. Do not lower the app
target or downgrade FlutterFire to preserve iOS 13; update the compatibility
evidence and static gate together if the resolved dependency set changes.

### Synthetic beta seed contract

Use only synthetic fixture data. The recommended existing account is
`test4@test.it`, with stable Auth UID `beta-test-user-4`. Do **not** put its
password in this document, a command line, an artifact, or a local result
file. Store the email and password only as the protected
`FYP_CORE_002_EMAIL` and `FYP_CORE_002_PASSWORD` secrets.

The preflight manifest for that account is:

- Firebase Authentication: Email/Password sign-in enabled for the beta
  project; account UID `beta-test-user-4`; email `test4@test.it`; email verified
  `true`; disabled `false`. No admin claim or admin role is required.
- `users/beta-test-user-4`: `uid` string `beta-test-user-4`, `email` string
  `test4@test.it`, `username` string `Tester 4`, `teamName` string
  `Beta Team 4`, `role` string `user`, `punteggioTotale` number `0`,
  `hasSeenOnboarding` boolean `true`, `roster` array of exactly 25 distinct
  player-ID strings, and `rosterCompletato` boolean `true`.
- The roster IDs must all name existing `players/{playerId}` documents with
  `isActive` boolean `true`, distributed exactly 3/7/10/5 across integer
  `categoria` values 1/2/3/4, with the sum of integer `prezzo` values at most
  350. `rosterBozza` must be absent or an empty string array.
- `users/beta-test-user-4.moderazione` must be absent or a map whose `stato`
  string is `attivo`; it must not resolve to `sospeso` or `bannato`.
- `users/beta-test-user-4/lineups/current` may be absent; this is the intended
  state of fixture user 4 and does not block Market loading.
- `config/appMode` must exist with `mode` string `normal` (and no effective
  maintenance, emergency, or read-only gate). No admin bypass is needed.
- `config/market` must contain `isMercatoAperto` boolean `true`, a
  `chiusuraAt` Firestore Timestamp later than the entire planned dispatch,
  `riaperturaTesto` string, and `riaperturaSessione` string. The fixture's
  `scenario open` is only the default seed state: it sets `chiusuraAt` exactly
  120 minutes after invocation. That can be insufficient for 20 serialized
  physical-device queues (the XCTest timeouts alone permit 100 minutes), so it
  does not by itself authorize the campaign.
- `config/statoBeta` must be absent, expired (`expiresAt` Timestamp not later
  than dispatch start), or explicitly automatic (`marketMode` and
  `lineupMode` strings `automatic`, with supported integer `schemaVersion` at
  most 1). It must not apply `forcedClosed`.
- Every referenced and catalog `players/{playerId}` document must deserialize
  without error: document ID string; `nome` string; `categoria` integer 1–4;
  `rank` integer; `prezzo` non-negative integer; `punteggioMedio` number;
  `sesso` string; `dataNascita` Firestore Timestamp; `isActive` boolean `true`;
  and `avatarUrl` string. Optional supported fields are `fascia` string,
  `ordineFascia` integer, and `stats` map with numeric `media` and integer
  `presenzeAVoto`.

Prefer the repository's beta-only fixture capability instead of ad hoc
Firestore edits. The following are **future manual user actions**; they have
not been run as part of this runbook update:

```powershell
node tool/beta_fixtures/cli.js seed
node tool/beta_fixtures/cli.js scenario open
node tool/beta_fixtures/cli.js status
```

The tool refuses non-beta projects, reuses the stable Auth UID, verifies and
enables the account, selects the cheapest valid active 3/7/10/5 roster within
350 credits, and removes fixture-owned stale paths such as user 4's current
lineup. It owns neither `config/appMode` nor `config/statoBeta`, so an
authorized operator must verify those separately. `status` must report the
expected account/UID, `market: effective=true`, `flag=true`, and a future
close time before dispatch. For a campaign, that future time must cover the
documented maximum queue plus execution window with operational margin. Use
the existing beta admin capability to extend the window only if it supports
that operation safely; otherwise an authorized administrator must make a
controlled beta-only configuration change outside this implementation and
review it. This runbook deliberately provides no ad hoc mutation command. The
campaign is blocked until `status` and the authoritative admin view confirm an
adequate deadline. Do not use real-user data or include any personal data in
trace records.

The completed roster is part of the cold-trace contract, not merely convenient
test data. `AppPrefetch` warms the static Market catalogue only while a profile
has `rosterCompletato == false`. Setting it to `true` suppresses that prewarm,
so the production Market navigation can produce the required cold
`query.firestoreCatalog` observation rather than racing an untraced warm-up.

### Planned physical Test Lab flow

#### First macOS lock-bootstrap dispatch

While `ios/Podfile.lock` is absent, dispatch the workflow in `pilot` mode. The
Ubuntu `plan` job checks the tracked source and outputs
`pod_lock_tracked=false`. Only the `pod_lock_bootstrap` job then runs:

1. It checks out the same source on `macos-15`, explicitly selects the
   repository-pinned `/Applications/Xcode_26.2.app`, installs pinned Flutter
   `3.44.1`, disables
   Flutter Swift Package Manager, and runs `flutter pub get`.
2. It requires the generated `ios/Flutter/Generated.xcconfig` and
   `.flutter-plugins-dependencies`, confirms that no lock exists, and runs the
   legitimate CocoaPods resolution:

   ```bash
   (cd ios && pod install)
   ```

3. It copies only the nonempty generated `ios/Podfile.lock` to
   `runner.temp`, uploads that one file with one-day retention, and
   intentionally fails with review/commit instructions. An `always()` cleanup
   removes both transient copies.

This bootstrap job has only `contents: read`; it has no protected
`environment`, no `id-token: write`, no `secrets.*` references, no Firebase
public configuration, and no synthetic Auth inputs. It cannot reach signing,
`xcodebuild build-for-testing`, WIF/GCP, Firebase Test Lab, or result download.
Review the artifact and commit the legitimate macOS-generated lock in a
separate scoped change. Never fabricate the lock or CocoaPods support files on
Windows.

#### Protected pilot after the lock is tracked

1. Dispatch `CORE-002 iOS physical performance tracing` in `pilot` mode. The
   `plan` job now outputs `pod_lock_tracked=true`, so the bootstrap job is
   skipped and the protected `build` job becomes eligible. It validates
   configuration without printing values, selects exactly
   `/Applications/Xcode_${XCODE_VERSION}.app`, and installs Flutter `3.44.1`.
2. On `macos-15`, the protected job creates a temporary keychain under
   `runner.temp` with
   `umask 077`, imports the development identity and profiles, and validates
   profile UUID/team metadata. Signing material is removed in an `always()`
   cleanup step.
3. It runs the test-only bootstrap target
   `integration_test/core_002_market_ios_test.dart`: this initializes only the
   fixed beta Firebase app and Firebase Auth, authenticates before mounting
   the real `FantaYouPongApp`, and never calls production `startApp`, App Check,
   Crashlytics, or a direct Market BLoC. It then taps the real `Mercato`
   destination, which creates the production route and dispatches
   `LoadMarketDraft`.
4. The build commands are exactly the workflow's Profile path:

   ```bash
   flutter config --no-enable-swift-package-manager
   flutter pub get
   flutter build ios --config-only --profile \
     --target=integration_test/core_002_market_ios_test.dart \
     --dart-define=FYP_MARKET_TRACE=true \
     --dart-define=FYP_CORE_002_FIREBASE_API_KEY="$FIREBASE_API_KEY" \
     --dart-define=FYP_CORE_002_FIREBASE_APP_ID="$FIREBASE_APP_ID" \
     --dart-define=FYP_CORE_002_FIREBASE_MESSAGING_SENDER_ID="$FIREBASE_MESSAGING_SENDER_ID"
   test -s ios/Podfile.lock
   (cd ios && pod install --deployment)
   xcodebuild build-for-testing \
     -workspace ios/Runner.xcworkspace \
     -scheme Runner \
     -sdk iphoneos \
     -configuration Profile \
     -derivedDataPath "$DERIVED_DATA" \
     CODE_SIGN_STYLE=Automatic \
     DEVELOPMENT_TEAM="$APPLE_TEAM_ID"
   ```

   When configured, the optional storage bucket define is appended. The macOS
   gate requires exactly one `Profile-iphoneos` product directory and one
   `.xctestrun`, and `codesign --verify --deep --strict` must pass for both
   `Runner.app` and `RunnerTests.xctest`. The protected build path accepts only
   a tracked nonempty lock and enforces `pod install --deployment`.
5. The signed build archive is shared across that dispatch's samples. Its safe
   `build-provenance.tsv` binds the source SHA and SHA-256 digest of the exact
   `ios_tests.zip` to `MODEL_ID`, `IOS_VERSION`, `XCODE_VERSION`, locale
   `en_US`, portrait orientation, Flutter `3.44.1`, dispatch mode, run ID, and
   run attempt. Each sample validates that manifest and recomputes the archive
   digest before any paid launch. It then extends only those public fields with
   its two-digit sample number, stable GCS results directory prefix, and gcloud
   exit code; it records neither the results bucket nor a local path, secret,
   credential, or unstable human-readable Test Lab output. The final canonical
   column order is exactly `sourceSha`, `buildSha256`, `modelId`, `iosVersion`,
   `xcodeVersion`, `locale`, `orientation`, `flutterVersion`, `mode`, `runId`,
   `runAttempt`, `sample`, `resultsDir`, and `gcloudExitCode`. For each sample,
   the workflow authenticates to Google Cloud with WIF, validates that the
   configured physical phone supports the exact iOS version and that the
   version supports the exact Xcode version, then runs one XCTest execution:

   ```bash
   gcloud --quiet firebase test ios run \
     --project="$GCP_PROJECT_ID" \
     --type=xctest \
     --test="$XCTEST_ZIP" \
     --xctestrun-file="$PATCHED_XCTESTRUN" \
     --device="model=$MODEL_ID,version=$IOS_VERSION,locale=en_US,orientation=portrait" \
     --xcode-version="$XCODE_VERSION" \
     --timeout=5m \
     --no-record-video \
     --num-flaky-test-attempts=0 \
     --results-bucket="$RESULTS_BUCKET" \
     --results-dir="$GCS_RESULTS_DIR" \
     --results-history-name=core-002-ios-process-cold
   ```

   Each matrix sample is a separate physical execution and therefore a new
   process. Do not retry a failed execution as if it were an accepted sample;
   the execution manifest records its nonzero exit code and the collector
   fails closed.
6. Before launch, `tool/core_002_patch_xctestrun.dart` creates a new temporary
   `.xctestrun` under `runner.temp` and injects only
   `FYP_CORE_002_EMAIL`/`FYP_CORE_002_PASSWORD` into RunnerTests environment
   variables. This patched plist is plaintext controlled secret transport:
   keep `umask 077`, never print or upload it, and delete it after use. The
   workflow's `always()` cleanup removes its private root and transient WIF
   credential files.
7. Test Lab raw results are downloaded only to a private `runner.temp`
   directory. They may contain unrelated console output and must never be
   uploaded or committed. `tool/core_002_collect_testlab_results.dart` binds
   each successful execution-manifest row to its relative sample directory,
   streams local text safely, and accepts only complete marker records: seven
   phases, no errors, no warm observation, no unmatched span, exactly one
   successful `meaningfulRender`, and an authoritative cold
   `query.firestoreCatalog` observation.
8. The aggregation job requires exactly one canonical provenance row per
   expected sample, binds every row to its `execution.tsv` gcloud exit code and
   stable results directory, rejects duplicate/missing samples, and verifies
   that every sample has the exact same source SHA, signed-build digest, and
   immutable configuration. It emits the deterministic
   `provenance-manifest.tsv`, runs the collector again across all sample
   artifacts, then passes its marker-only output to
   `tool/market_trace_summary.dart`. The only official result artifacts are
   `market-trace.log`, `market-trace-summary.csv`,
   `market-trace-summary.md`, `execution-manifest.tsv`, and
   `provenance-manifest.tsv`. They contain accepted `[market-trace]` records,
   derived summaries/identity binding, and the public provenance fields listed
   above, never raw Test Lab logs, Firebase credentials, signing material, or
   personal data.

After a successful pilot, review its one accepted cold trace, configuration
record, device identity, and cleanup evidence. Then obtain the separate
campaign approval and dispatch `campaign` with the exact confirmation token.
Do not describe the pilot or campaign as evidence until the physical run has
actually completed and its marker-only artifacts have been reviewed.

`ios/Podfile.lock` is intentionally not ignored. While it is absent, the
workflow routes exclusively to the unprotected, secretless macOS lock-bootstrap
job: it uploads the generated lock and stops before signing, build-for-testing,
or cloud execution. Legitimate generation, review, and a separate lockfile
commit are mandatory prerequisites to an accepted pilot; the next dispatch
then skips bootstrap and verifies the tracked lock with `pod install
--deployment` inside the protected build path.
