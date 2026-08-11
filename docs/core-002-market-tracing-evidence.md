# CORE-002 Market tracing evidence status

## Implementation and automatic-test coverage

| Catalog phase | Implementation | Automatic coverage |
| --- | --- | --- |
| `auth` | `lib/core/router/app_router.dart` | Implementation inspected; direct router integration coverage is missing. |
| `entitlement` | `lib/core/router/app_router.dart` | Implementation inspected; direct router integration coverage is missing. |
| `query` | `lib/features/market/bloc/market_bloc.dart`, `lib/core/services/market_service.dart`, `lib/core/services/players_query.dart` | `test/market_bloc_load_test.dart`, `test/market_service_trace_test.dart` |
| `indices` | `lib/core/services/market_service.dart`, `lib/core/services/players_query.dart` | `test/market_service_trace_test.dart` |
| `mapping` | `lib/core/services/market_service.dart`, `lib/core/services/players_query.dart` | `test/market_service_trace_test.dart` |
| `bloc` | `lib/features/market/bloc/market_bloc.dart` | `test/market_bloc_load_test.dart` |
| `rendering` | `lib/features/market/market_page.dart`, `lib/core/router/app_router.dart` | `test/market_page_trace_test.dart` |

Automatic code-level coverage also includes `test/market_trace_aggregation_test.dart` for the local summary. Current local automatic-test state: the five listed Market trace test files passed (22 tests). They exercise tracing/aggregation behavior only; they supply no physical-device measurements or performance values.

## Device-evidence status

- Android real-device evidence: pending collection through the local PowerShell/ADB runbook. CORE-002’s device criterion is pending; no P50/P95 values or targets are recorded here.
- Optional B02 offline diagnostic: pending; the B02 fix is unimplemented. Incomplete unmatched-start traces are diagnostic evidence, not latency samples or a production timeout.
- iOS: **WAITING FOR REAL IOS DEVICE EVIDENCE**. No simulator substitution.
- CORE-003 remains blocked pending the required real-device evidence.

Network state must be recorded by the operator in the scenario/file name. Trace snapshots may report only their cache/server metadata. Raw logs and generated CSV/Markdown stay local outside Git and are never committed automatically.

## Task 7 automatic verification — 2026-08-11

Task 7 remains **IN PROGRESS** because the exact formatter gate is non-zero. All other automatic gates below passed. The code verification HEAD was `4850d7c7dd4f3d8a90a45f98a1d7983d00095f60` on local branch `feat/core-002-market-performance-tracing-v1` in `C:/Users/gabri/FYP/FYPUSer/fyp-core-002-performance-tracing-v1`. The worktree was initially clean and the branch had no configured upstream. No push, deploy, Firebase, GitHub, or other remote-changing command was run.

| Gate | Exact command and result |
| --- | --- |
| Format | `dart format --output=none --set-exit-if-changed lib test tool` → exit 1: `Formatted 231 files (3 changed)`. Dart 3.12.1 reported `lib/core/router/app_router.dart`, `lib/features/market/market_page.dart`, and `test/market_page_trace_test.dart`. `git diff --exit-code` remained 0 for all three. Direct in-memory comparison proved the first two are Windows EOL-only (`core.autocrlf=true`; normalized text is identical). After EOL normalization, the test still has one real formatter-only wrap at `_record`: the cast must move to the following line. Task 7 permits evidence/status edits only, so no source or test rewrite was made and this failure is not concealed. |
| Analyzer | `flutter analyze` → exit 0, `No issues found!` (4.7s). |
| Complete Flutter suite | `flutter test --reporter compact` → exit 0, 579 passed, 0 failed, 0 skipped; `All tests passed!`. |
| Focused trace suites | `flutter test --reporter expanded test/market_load_trace_test.dart test/market_bloc_load_test.dart test/market_service_trace_test.dart test/market_page_trace_test.dart test/market_trace_aggregation_test.dart` → exit 0, 22 passed. This explicitly exercised default-disabled silence and fixed-schema/PII assertions, each of the three unresolved B02 futures, Firestore/cache/mapping observations, first meaningful render, incomplete-run aggregation, nearest-rank P50/P95, and deterministic output. |
| CLI help | `dart run tool/market_trace_summary.dart --help` → exit 0 and printed usage. |
| CLI deterministic smoke | `dart run tool/market_trace_summary.dart --input <ignored-task-7-scratch>/task-7-smoke-input.log --csv <ignored-task-7-scratch>/task-7-smoke-output.csv --markdown <ignored-task-7-scratch>/task-7-smoke-output.md` → exit 0. One supplied complete 20 ms run produced P50=20 and P95=20; all files were under `.superpowers/sdd/...` and confirmed ignored by Git. |
| Secrets | `C:\Users\gabri\AppData\Local\Temp\fyp-gitleaks-8.30.1\gitleaks.exe git . --redact --log-opts="--all" --no-banner` → exit 0; 269 commits and approximately 3.25 MB scanned; no leaks found. |
| Diff integrity | `git diff --check 4d6e0b666d98a582a043c864f844354eafa1eea8..HEAD` → exit 0. The complete 18-file branch name list and production diffs were inspected. |

The complete scope review against `4d6e0b666d98a582a043c864f844354eafa1eea8` found diagnostic-only Market-path instrumentation, its local aggregation tool, tests, and documentation. Production additions contain no timeout, retry, fallback, pagination, search, remote telemetry, Firestore write, Crashlytics, Cloud Logging, deploy, or push mechanism. Existing query shapes remain the same: `users/{uid}.get()`, `players.where('isActive', isEqualTo: true).get()`, and 30-ID `FieldPath.documentId whereIn` chunks. There is no index/config change, cache-policy change, Auth/payment/scoring/business change, or UI redesign. The only production sink is local `debugPrint` output.

Activation remains exclusive to the parameterless production factory `MarketLoadTrace.fromEnvironment()`, which uses `const bool.fromEnvironment('FYP_MARKET_TRACE')`. Without the literal boolean `true`, it returns the shared disabled tracer; the focused default test proves no run ID or Market trace output path is created.

No physical-device run occurred during this automatic verification. Android process-cold and session-warm P50/P95 evidence is still required, no performance target is invented, the B02 production root cause remains unidentified and only diagnostic readiness exists, iOS remains **WAITING FOR REAL IOS DEVICE EVIDENCE**, and CORE-003 remains **BLOCKED** with no partial implementation.
