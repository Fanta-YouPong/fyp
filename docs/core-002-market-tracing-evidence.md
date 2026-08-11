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
