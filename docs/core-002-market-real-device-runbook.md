# CORE-002 Market real-device runbook

Use a physical Android device on online Wi-Fi. This is local collection only: do not deploy, push, change Firebase, clear user data, or send telemetry. Keep raw logs and generated files outside Git; real measurements are never committed automatically.

1. In PowerShell, select the one connected physical device and make a local capture folder. Record `online-wifi` in each scenario file name or in the operator checklist; do not infer network state beyond trace snapshot metadata.

   ```powershell
   $serial = '<physical-android-serial>'
   $adb = 'adb.exe'
   & $adb devices -l
   $captureRoot = Join-Path $env:USERPROFILE 'fyp-market-traces'
   New-Item -ItemType Directory -Force -Path $captureRoot | Out-Null
   ```

2. Build the beta profile APK with the beta environment and the exclusive trace flag, then install it on that selected device.

   ```powershell
   flutter build apk --profile --flavor beta --dart-define=FYP_ENV=beta --dart-define=FYP_MARKET_TRACE=true
   & $adb -s $serial install -r .\build\app\outputs\flutter-apk\app-beta-profile.apk
   ```

3. For **20 completed online-Wi-Fi process-cold runs**, clear logcat once, start capture to one raw file, and repeat the stated action 20 times: force-stop `com.mav.fyp.beta`, relaunch it, then open Market. “Process-cold” means its static session cache is cold; Firestore persistence is not cleared and can still report cache/server in the trace.

   ```powershell
   $coldLog = Join-Path $captureRoot 'core-002-online-wifi-process-cold-20.raw.log'
   & $adb -s $serial logcat -c
   $coldCapture = Start-Process -PassThru -FilePath $adb -ArgumentList @('-s', $serial, 'logcat', '-v', 'threadtime') -RedirectStandardOutput $coldLog
   & $adb -s $serial shell am force-stop com.mav.fyp.beta
   & $adb -s $serial shell monkey -p com.mav.fyp.beta 1
   # Operator: open Market after each relaunch; repeat the three preceding commands/actions until 20 runs reach meaningful render.
   Stop-Process -Id $coldCapture.Id
   ```

4. For **20 completed online-Wi-Fi session-warm runs**, start a separate capture and keep the same process alive. Revisit Market within the existing five-minute catalog TTL each time. Do not clear data or alter cache policy.

   ```powershell
   $warmLog = Join-Path $captureRoot 'core-002-online-wifi-session-warm-20.raw.log'
   & $adb -s $serial logcat -c
   $warmCapture = Start-Process -PassThru -FilePath $adb -ArgumentList @('-s', $serial, 'logcat', '-v', 'threadtime') -RedirectStandardOutput $warmLog
   # Operator: with the process still alive, leave and revisit Market within five minutes; repeat until 20 runs reach meaningful render.
   Stop-Process -Id $warmCapture.Id
   ```

5. Optional B02 offline diagnostic only: disable the device network, make **3** process-cold launches using the force-stop/relaunch/open-Market action above, capture for a documented observation window, then stop the capture manually and restore network. Unmatched starts are diagnostic incomplete runs, not latency samples and not a production timeout. The B02 fix is unimplemented.

   ```powershell
   $b02Log = Join-Path $captureRoot 'core-002-b02-offline-process-cold-3.raw.log'
   & $adb -s $serial logcat -c
   $b02Capture = Start-Process -PassThru -FilePath $adb -ArgumentList @('-s', $serial, 'logcat', '-v', 'threadtime') -RedirectStandardOutput $b02Log
   # Operator: record the observation window; disable network; perform 3 process-cold launches; stop capture manually.
   Stop-Process -Id $b02Capture.Id
   ```

6. Aggregate each supplied raw log locally; preserve its raw log, CSV, and Markdown under `$captureRoot`, outside Git.

   ```powershell
   dart run tool/market_trace_summary.dart --input $coldLog --csv (Join-Path $captureRoot 'core-002-online-wifi-process-cold-20.csv') --markdown (Join-Path $captureRoot 'core-002-online-wifi-process-cold-20.md')
   dart run tool/market_trace_summary.dart --input $warmLog --csv (Join-Path $captureRoot 'core-002-online-wifi-session-warm-20.csv') --markdown (Join-Path $captureRoot 'core-002-online-wifi-session-warm-20.md')
   ```

P50 and P95 are calculated only from completed supplied runs. The counts above are sample counts, not performance targets; no target is defined.

## iOS

**WAITING FOR REAL IOS DEVICE EVIDENCE** — no simulator substitution.
