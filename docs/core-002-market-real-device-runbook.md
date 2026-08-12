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
