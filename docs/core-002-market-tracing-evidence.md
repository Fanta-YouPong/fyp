# CORE-002 Market tracing evidence status

## Implementation and automatic-test coverage

| Catalog phase | Implementation | Automatic coverage |
| --- | --- | --- |
| `auth` | `lib/core/router/app_router.dart` | `test/market_router_trace_test.dart` |
| `entitlement` | `lib/core/router/app_router.dart` | `test/market_router_trace_test.dart` |
| `query` | `lib/features/market/bloc/market_bloc.dart`, `lib/core/services/market_service.dart`, `lib/core/services/players_query.dart` | `test/market_bloc_load_test.dart`, `test/market_service_trace_test.dart` |
| `indices` | `lib/core/services/market_service.dart`, `lib/core/services/players_query.dart` | `test/market_service_trace_test.dart` |
| `mapping` | `lib/core/services/market_service.dart`, `lib/core/services/players_query.dart` | `test/market_service_trace_test.dart` |
| `bloc` | `lib/features/market/bloc/market_bloc.dart` | `test/market_bloc_load_test.dart` |
| `rendering` | `lib/features/market/market_page.dart`, `lib/core/router/app_router.dart` | `test/market_page_trace_test.dart`, `test/market_router_trace_test.dart` |

Automatic code-level coverage also includes `test/market_trace_aggregation_test.dart` for the local summary. Current local automatic-test state: the six Market trace test files passed (23 tests). They exercise tracing/aggregation behavior only; they supply no physical-device measurements or performance values.

## Device-evidence status

- Android real-device evidence: **COLLECTED** on OnePlus Nord AC2003, Android 12. The official V2 cohort contains 20 completed online process-cold runs: P50 `2673 ms`, P95 `4945 ms`.
- Warm evidence: **NOT REQUIRED BY THE FROZEN CATALOG** and not executable through a natural current production flow. The earlier 20-warm runbook requirement was locally introduced and has been removed.
- Offline B02 probes: three process-cold launches were blocked before Market by the production `ConnectionGate`; they produced zero Market trace lines and did not reach a B02 Future.
- iOS: **WAITING FOR REAL IOS DEVICE EVIDENCE**. No simulator substitution.
- CORE-003 remains blocked pending completion of CORE-002, including real-iOS P50/P95 evidence.

Network state must be recorded by the operator in the scenario/file name. Trace snapshots may report only their cache/server metadata. Raw logs and generated CSV/Markdown stay local outside Git and are never committed automatically.

## Task 7 automatic verification — 2026-08-11

Task 7 automatic verification is **COMPLETE**. The initial code verification HEAD was `4850d7c7dd4f3d8a90a45f98a1d7983d00095f60`; the authorized formatter-only correction round started at evidence HEAD `e02de8eade099426ced7af58b92d24efb3960816`. Fresh format, analyzer, focused-test, and full-test gates were then run on the final formatted tree on local branch `feat/core-002-market-performance-tracing-v1` in `C:/Users/gabri/FYP/FYPUSer/fyp-core-002-performance-tracing-v1`. The branch has no configured upstream. No push, deploy, Firebase, GitHub, or other remote-changing command was run.

| Gate | Exact command and result |
| --- | --- |
| Format | `dart format lib/core/router/app_router.dart lib/features/market/market_page.dart test/market_page_trace_test.dart` → exit 0, three files formatted. The production file SHA-256 hashes changed only because of EOL rewriting, while their Git blob hashes remained exactly `b279d01073f50b69a1d550a505c4cf08a7203bdf` and `0e411d3f448e6f7d525d3bccb5c927f976d480ad`; `git diff --exit-code` for both production paths was 0. The sole Git delta is formatter-only line wrapping in `test/market_page_trace_test.dart`. Fresh exact gate `dart format --output=none --set-exit-if-changed lib test tool` → exit 0: `Formatted 231 files (0 changed)`. |
| Analyzer | Fresh `flutter analyze` on the formatted tree → exit 0, `No issues found!` (59.4s). |
| Complete Flutter suite | Fresh `flutter test --reporter compact` on the formatted tree → exit 0, 579 passed, 0 failed, 0 skipped; `All tests passed!`. |
| Focused trace suites | Fresh `flutter test --reporter expanded test/market_load_trace_test.dart test/market_bloc_load_test.dart test/market_service_trace_test.dart test/market_page_trace_test.dart test/market_trace_aggregation_test.dart` on the formatted tree → exit 0, 22 passed. This explicitly exercised default-disabled silence and fixed-schema/PII assertions, each of the three unresolved B02 futures, Firestore/cache/mapping observations, first meaningful render, incomplete-run aggregation, nearest-rank P50/P95, and deterministic output. |
| CLI help | `dart run tool/market_trace_summary.dart --help` → exit 0 and printed usage. |
| CLI deterministic smoke | `dart run tool/market_trace_summary.dart --input <ignored-task-7-scratch>/task-7-smoke-input.log --csv <ignored-task-7-scratch>/task-7-smoke-output.csv --markdown <ignored-task-7-scratch>/task-7-smoke-output.md` → exit 0. One supplied complete 20 ms run produced P50=20 and P95=20; all files were under `.superpowers/sdd/...` and confirmed ignored by Git. |
| Secrets | `C:\Users\gabri\AppData\Local\Temp\fyp-gitleaks-8.30.1\gitleaks.exe git . --redact --log-opts="--all" --no-banner` → exit 0; 269 commits and approximately 3.25 MB scanned; no leaks found. |
| Diff integrity | `git diff --check 4d6e0b666d98a582a043c864f844354eafa1eea8..HEAD` → exit 0. The complete 18-file branch name list and production diffs were inspected. |

The complete scope review against `4d6e0b666d98a582a043c864f844354eafa1eea8` found diagnostic-only Market-path instrumentation, its local aggregation tool, tests, and documentation. Production additions contain no timeout, retry, fallback, pagination, search, remote telemetry, Firestore write, Crashlytics, Cloud Logging, deploy, or push mechanism. Existing query shapes remain the same: `users/{uid}.get()`, `players.where('isActive', isEqualTo: true).get()`, and 30-ID `FieldPath.documentId whereIn` chunks. There is no index/config change, cache-policy change, Auth/payment/scoring/business change, or UI redesign. The only production sink is local `debugPrint` output.

Activation remains exclusive to the parameterless production factory `MarketLoadTrace.fromEnvironment()`, which uses `const bool.fromEnvironment('FYP_MARKET_TRACE')`. Without the literal boolean `true`, it returns the shared disabled tracer; the focused default test proves no run ID or Market trace output path is created.

At the time of this automatic verification, no physical-device run had occurred. That historical status is superseded by the Android V2 campaign recorded below. No performance target was invented, the B02 production root cause remains unidentified, iOS remains **WAITING FOR REAL IOS DEVICE EVIDENCE**, and CORE-003 remains **BLOCKED** with no partial implementation.

## Final-review route lifecycle correction — 2026-08-11

The exact verified code HEAD is `5b601c44b77f7e0a9fce6a717fb0804859248406` (`fix(market): preserve trace across route refreshes`). The final branch HEAD is its documentation-only successor and is reported separately in the handoff so the tested code commit remains unambiguous. No push or other remote-changing command was run.

The regression was added before the lifecycle fix. RED command `flutter test --no-pub --reporter expanded test/market_router_trace_test.dart` exited 1 after a non-redirecting `/market` route refresh while the roster Future remained pending: expected the single set `{'router-run-1'}`, but the existing builder produced `{'router-run-1', 'router-run-2'}`. This proved that one load was split into an original BLoC/service run and a shortened route/render run.

`_MarketRouteLifecycle` now owns one trace, one `MarketService`, and one `MarketBloc` for the lifetime of the route state. Route/session/gate snapshots, dispatch, BLoC events, service work, and first meaningful render therefore retain one run ID across refreshed route snapshots; disposal closes the owned BLoC when the route lifecycle ends. Production activation remains exclusively the parameterless `MarketLoadTrace.fromEnvironment()` call and compile-time `FYP_MARKET_TRACE`; the injected trace/service/market-stream seam is exposed only by the explicitly named `@visibleForTesting` `createRouterForTest` entry point.

| Final-review gate | Exact command and result at verified code HEAD |
| --- | --- |
| GREEN regression | `flutter test --no-pub --reporter expanded test/market_router_trace_test.dart` → exit 0, 1 passed. |
| Format | `dart format --output=none --set-exit-if-changed lib test tool` → exit 0, 232 files checked, 0 changed. |
| Analyzer | `flutter analyze` → exit 0, `No issues found!`. |
| Focused router/page/BLoC tracing | `flutter test --reporter expanded test/market_router_trace_test.dart test/market_page_trace_test.dart test/market_bloc_load_test.dart` → exit 0, 9 passed. |
| Complete Flutter suite | `flutter test --reporter compact` → exit 0, 580 passed; `All tests passed!`. |
| Review-wave diff integrity | `git diff --check 16fff3cf5e7eb08b986bd4943db42fd7774432e2..HEAD` → exit 0; changed paths were only `lib/core/router/app_router.dart` and `test/market_router_trace_test.dart`. |

The final-review diff adds no PII field, remote sink, production activation override, timeout, retry, fallback, pagination, Auth/entitlement rule, query, cache, business, or UI behavior change. At that review point Android measurements were still pending; that historical status is superseded by the Android V2 campaign below. The B02 production fix remains unimplemented, iOS remains **WAITING FOR REAL IOS DEVICE EVIDENCE**, and CORE-003 remains **BLOCKED**.

## Android real-device evidence campaign V2 — 2026-08-12

### Frozen catalog requirements

The source of truth read without modification was `FYP-CORE-002` in `planning/task_catalog_v3_2_1_3.json` from the frozen v3.2.1.3 audit. Its acceptance criteria require: (1) the seven-phase timeline, (2) P50 and P95 on real target devices, and (3) no personal data. Its included scope names Android and iOS targets. It does not specify 20 cold samples, 20 warm samples, or warm-cache measurements.

Consequently, 20 cold runs are the local V2 collection protocol, while the prior 20-warm requirement was an invalid local assumption. Missing warm data is not a frozen CORE-002 blocker. Real-iOS P50/P95 remains a formal blocker.

### Device, build, and automation

- Device: OnePlus Nord AC2003, Android 12.
- Package: `com.mav.fyp.beta`.
- Verified code commit: `5b601c44b77f7e0a9fce6a717fb0804859248406`; campaign branch HEAD before documentation: `2c071ebaf90f39958437158732bbee26bddfd8e9`.
- Build: `--profile --flavor beta --dart-define=FYP_ENV=beta --dart-define=FYP_MARKET_TRACE=true`.
- APK SHA-256: `276F27B55428962423234DBD4713691E5834BC496E68FC8ECC7029DF8F2DD95D`.
- Automation: ADB force-stop/launcher, UIAutomator hierarchy lookup of the semantic `Mercato — Tab 3 of 5` control, deterministic tap at its discovered bounds, marker-only Logcat polling from a device-epoch boundary, and a fixed 30-second diagnostic window.
- Raw evidence contains only `[market-trace]` lines. The combined file contains 740/740 marker lines, 20 run IDs, only approved schema keys, and no email-like string, `tester`, or token key.

The two earlier cold pilots (`2240 ms`, `2586 ms`) are retained as pilot evidence but excluded from the official cohort: the V2 request established a new, independently automated set of 20 completed runs and the frozen catalog does not prescribe that pilots count toward a sample threshold.

### Official Android process-cold results

| Metric | Result |
| --- | ---: |
| Host attempts | 22 |
| Completed application runs | 20 |
| Trace-bearing incomplete runs | 0 |
| Non-counted automation failures | 2 |
| P50 total | 2673 ms |
| P95 total | 4945 ms |
| Minimum / maximum total | 2351 / 5942 ms |
| Runs with all seven phases | 20/20 |
| Runs with unmatched operations | 0/20 |

The two non-counted attempts were not B02 observations: one host command was interrupted before evidence was persisted; one produced no Market event and exposed an external writer bug. Neither contained a `LoadMarketDraft` start.

Every completed run reported 1400 catalog documents and athletes, `source=server`, and `temperature=cold`. `firestoreCatalog` had P50 `1902 ms`, P95 `3218 ms`, and exceeded the complete `userRoster` phase in 19/20 runs. Its median share of total elapsed time was 74.3%. Catalog deserialization remained small: P50 `24 ms`, P95 `41 ms`. The evidence therefore supports Firestore catalog retrieval—not mapping—as the consistently dominant cost, with one run where `userRoster` was slightly slower.

### Warm lifecycle and offline probes

`Market → Home → Market` preserves `_MarketRouteLifecycle`, its trace, service, BLoC, page, and loaded state under `StatefulShellRoute.indexedStack`; it does not dispatch another `LoadMarketDraft`. No natural production path exists for a repeatable warm-cache Market reload inside the five-minute TTL. No warm samples were fabricated.

For three offline probes, Wi-Fi and mobile data were disabled and the USB ADB transport was used. Android reported no active default network and `Network is unreachable`. On each launch, the production `ConnectionGate` blocked interaction before Market; the tab remained underneath the overlay, but no trace start was emitted during the fixed 30-second window. Result: `PRE-MARKET BLOCKED BY PRODUCTION CONNECTION GATE`, not B02 complete/error/incomplete. Connectivity was restored and validated after the probes.

### B02 and status

**B02 NOT REPRODUCED IN 20 ONLINE REAL-DEVICE RUNS.** Every online run reached one terminal BLoC transition and one meaningful render, with no unmatched `userRoster`, `firestoreRosterPlayers`, `catalog`, `firestoreCatalog`, mapping, `rosterCompleted`, BLoC, or rendering operation. This does not establish that B02 is fixed; no B02-FIX was implemented.

Android real-device P50/P95 evidence is satisfied. Warm evidence is not a catalog criterion. CORE-002 remains open only for the catalog-required real-iOS target evidence: **WAITING FOR REAL IOS DEVICE EVIDENCE**. CORE-003 remains **BLOCKED**, with no partial implementation.

Raw/aggregate evidence is stored outside Git under `C:\Users\gabri\Desktop\FYP-CORE-002-evidence\campaign-v2`. No application code, Firebase configuration, query, timeout, retry, pagination, lifecycle, deploy, or remote repository state was changed by the campaign.
