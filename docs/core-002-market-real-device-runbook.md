# CORE-002 Market real-device runbook

Use a physical Android device on online Wi-Fi. This is local collection only: do not deploy, push, change Firebase, clear user data, or send telemetry. Keep raw logs and generated files outside Git; real measurements are never committed automatically.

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

3. For **20 completed online-Wi-Fi process-cold runs**, start one scenario capture at the exact selected-device epoch timestamp taken immediately before its background job starts. It writes only `[market-trace]` lines and neither clears device-wide logcat nor stores unrelated diagnostics. Then repeat only force-stop, monkey relaunch, and manual Market navigation 20 times. “Process-cold” means its static session cache is cold; Firestore persistence is not cleared and can still report cache/server in the trace.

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

4. For **20 completed online-Wi-Fi session-warm runs**, start one separate scenario capture and keep the same process alive. Revisit Market within the existing five-minute catalog TTL each time. Do not clear data or alter cache policy.

   ```powershell
   $warmLog = Join-Path $captureRoot 'core-002-online-wifi-session-warm-20.raw.log'
   $warmCapture = Start-MarketTraceCapture $warmLog
   # Operator: with the process still alive, repeat only manual leave-and-revisit-Market within five minutes until 20 runs reach meaningful render.
   Stop-Job -Job $warmCapture
   Receive-Job -Job $warmCapture
   Remove-Job -Job $warmCapture
   ```

5. Optional B02 offline diagnostic only: disable the device network, make **3** process-cold launches using the force-stop/relaunch/open-Market action above, capture for a documented observation window, then stop the capture manually and restore network. Unmatched starts are diagnostic incomplete runs, not latency samples and not a production timeout. The B02 fix is unimplemented.

   ```powershell
   $b02Log = Join-Path $captureRoot 'core-002-b02-offline-process-cold-3.raw.log'
   $b02Capture = Start-MarketTraceCapture $b02Log
   # Operator: record the observation window; disable network; perform 3 process-cold launches; stop capture manually.
   Stop-Job -Job $b02Capture
   Receive-Job -Job $b02Capture
   Remove-Job -Job $b02Capture
   ```

6. Aggregate each supplied raw log locally; preserve its raw log, CSV, and Markdown under `$captureRoot`, outside Git.

   ```powershell
   dart run tool/market_trace_summary.dart --input $coldLog --csv (Join-Path $captureRoot 'core-002-online-wifi-process-cold-20.csv') --markdown (Join-Path $captureRoot 'core-002-online-wifi-process-cold-20.md')
   dart run tool/market_trace_summary.dart --input $warmLog --csv (Join-Path $captureRoot 'core-002-online-wifi-session-warm-20.csv') --markdown (Join-Path $captureRoot 'core-002-online-wifi-session-warm-20.md')
   ```

P50 and P95 are calculated only from completed supplied runs. The counts above are sample counts, not performance targets; no target is defined.

## iOS

**WAITING FOR REAL IOS DEVICE EVIDENCE** — no simulator substitution.
