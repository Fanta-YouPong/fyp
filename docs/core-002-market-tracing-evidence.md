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

- Android real-device evidence: pending collection through the local PowerShell/ADB runbook. CORE-002’s device criterion is pending; no P50/P95 values or targets are recorded here.
- Optional B02 offline diagnostic: pending; the B02 fix is unimplemented. Incomplete unmatched-start traces are diagnostic evidence, not latency samples or a production timeout.
- iOS: **WAITING FOR REAL IOS DEVICE EVIDENCE**. No simulator substitution.
- CORE-003 remains blocked pending the required real-device evidence.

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

No physical-device run occurred during this automatic verification. Android process-cold and session-warm P50/P95 evidence is still required, no performance target is invented, the B02 production root cause remains unidentified and only diagnostic readiness exists, iOS remains **WAITING FOR REAL IOS DEVICE EVIDENCE**, and CORE-003 remains **BLOCKED** with no partial implementation.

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

The final-review diff adds no PII field, remote sink, production activation override, timeout, retry, fallback, pagination, Auth/entitlement rule, query, cache, business, or UI behavior change. Android process-cold/session-warm measurements and P50/P95 remain pending, the optional B02 offline diagnostic and production fix remain pending, iOS remains **WAITING FOR REAL IOS DEVICE EVIDENCE**, and CORE-003 remains **BLOCKED**.
