# CORE-002 Market Performance Tracing V1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers-extended-cc:subagent-driven-development (recommended) or superpowers-extended-cc:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a local opt-in, PII-safe Market load timeline and a repeatable real-device aggregation harness without changing application behavior.

**Architecture:** A typed `MarketLoadTrace` emits fixed-schema JSON lines only when the compile-time flag `FYP_MARKET_TRACE=true` is present. The same trace instance is injected through route, service, BLoC, and page; a pure aggregation library and CLI derive per-run durations and percentiles only from captured real data.

**Tech Stack:** Flutter/Dart, flutter_bloc, cloud_firestore snapshot metadata, fake_cloud_firestore, JSON Lines, local console/logcat.

**Global Constraints:** No PII or arbitrary metadata; no Crashlytics/Cloud Logging/persistence/network writes; no timeout/retry/fallback/pagination/index/query/search/business/UI change; preserve all B02 tests; P50/P95 only from supplied samples; iOS remains `WAITING FOR REAL IOS DEVICE EVIDENCE`.

**User decisions (already made):** Runtime activation is exclusively `--dart-define=FYP_MARKET_TRACE=true`; all other values are disabled. Output is local structured console/logcat only. No further approval gates unless production behavior, security, or acceptance criteria would change.

---

### Task 1: Implement the typed no-op/local trace contract

**Goal:** Provide the fixed-schema tracer, closed enums, monotonic spans, and local JSON sink with a true no-op disabled path.

**Files:**
- Create: `lib/core/diagnostics/market_load_trace.dart`
- Test: `test/market_load_trace_test.dart`

**Acceptance Criteria:**
- [ ] Default and non-`true` runtime activation emit no records and create no run ID.
- [ ] Enabled traces emit ordered JSON records containing only the approved fixed keys.
- [ ] Span end/error records contain monotonic elapsed/duration values and redacted fixed error categories.
- [ ] The public API accepts no arbitrary string metadata or raw exception message.

**Verify:** `flutter test test/market_load_trace_test.dart` → all tracer contract tests pass.

**Steps:**

- [ ] Write failing tests against the wished-for API:

```dart
final records = <String>[];
final trace = MarketLoadTrace.enabledForTest(
  runId: 'run-1',
  nowMicros: fakeClock.call,
  writeLine: records.add,
);
final span = trace.start(MarketTracePhase.query, MarketTraceOperation.catalog);
fakeClock.advance(const Duration(milliseconds: 12));
span.end(athleteCount: 1400, source: MarketTraceSource.server);
expect(jsonDecode(records.last)['durationMs'], 12);
```

Also assert `MarketLoadTrace.fromEnvironment(enabled: false, ...)` produces zero writes and scan serialized lines for seeded UID/email/token/player identifiers.

- [ ] Run the focused test and confirm RED because `MarketLoadTrace` does not exist.
- [ ] Implement closed enums, `MarketLoadTrace`, `MarketTraceSpan`, compile-time `const bool.fromEnvironment('FYP_MARKET_TRACE')`, a const disabled instance, and `[market-trace] ${jsonEncode(record)}` output through `debugPrint`.
- [ ] Run the focused test to GREEN, format, and commit:

```text
feat(diagnostics): add opt-in market trace contract
```

### Task 2: Instrument BLoC and the three B02 awaits

**Goal:** Make each B02 Future and load-related BLoC transition independently visible without changing state or error behavior.

**Files:**
- Modify: `lib/features/market/bloc/market_bloc.dart`
- Modify: `test/market_bloc_load_test.dart`

**Acceptance Criteria:**
- [ ] `LoadMarketDraft` dispatch, loading transition, each awaited operation, and terminal transition are ordered in one run.
- [ ] Roster, catalog, and completion unresolved-Future tests each leave a different unmatched start span.
- [ ] Success, empty, ordinary error, and Firestore-unavailable states remain byte-for-byte equivalent at the public `MarketState` level.
- [ ] Errors emit a fixed category without raw error text.

**Verify:** `flutter test test/market_bloc_load_test.dart` → inherited seven B02 tests plus new trace assertions pass.

**Steps:**

- [ ] Extend the existing fake service tests with an injected in-memory tracer and assertions on `MarketTraceOperation.userRoster`, `catalog`, and `rosterCompleted` unmatched starts.
- [ ] Run the focused test and confirm RED because `MarketBloc` has no trace parameter/events.
- [ ] Add an optional disabled tracer constructor parameter and wrap only `_onLoadMarketDraft` emits/awaits. Use `try/catch` solely to close trace spans before rethrowing to the existing catch; do not alter exception/state values.
- [ ] Run focused tests to GREEN and commit:

```text
feat(market): trace load phases without behavior changes
```

### Task 3: Instrument Firestore, cache, indices visibility, and mapping

**Goal:** Add reliable service-level subphases and aggregate counts while preserving the exact existing queries and cache policy.

**Files:**
- Modify: `lib/core/services/market_service.dart`
- Modify: `lib/core/services/players_query.dart`
- Test: `test/market_service_trace_test.dart`

**Acceptance Criteria:**
- [ ] Existing query paths and predicates are unchanged.
- [ ] Catalog reports session-cache cold/warm; completed snapshots report cache/server via `SnapshotMetadata.isFromCache`.
- [ ] User document, roster player chunks, catalog documents, and mapping phases report only aggregate counts.
- [ ] Index phase explicitly records `notExposedByClientSdk`; network state is not guessed.
- [ ] No Firestore write occurs.

**Verify:** `flutter test test/market_service_trace_test.dart` → cold/warm, source, mapping, and query-shape tests pass.

**Steps:**

- [ ] Write tests using `FakeFirebaseFirestore`, injected tracer, and a test-only catalog-cache reset. Seed documents with sentinel PII and assert none appears in trace lines.
- [ ] Run focused tests and confirm RED because `MarketService` cannot accept Firestore/tracer dependencies.
- [ ] Add optional constructor injection for Firestore/tracer, leaving `MarketService()` behavior unchanged. Instrument existing `.get()` calls and mappings; pass an optional tracer into `fetchPlayersByIds` without changing chunk size or predicates.
- [ ] Compare query code before/after, run tests to GREEN, and commit:

```text
feat(market): trace Firestore and mapping subphases
```

### Task 4: Wire route/session/gates and first meaningful render

**Goal:** Correlate Market route entry through the first terminal render using the same trace instance.

**Files:**
- Modify: `lib/core/router/app_router.dart`
- Modify: `lib/features/market/market_page.dart`
- Test: `test/market_page_trace_test.dart`

**Acceptance Criteria:**
- [ ] Route entry records auth as authenticated/not-authenticated only.
- [ ] Entitlement records `notPresentInPath`; app mode is mapped to a closed state without changing either gate.
- [ ] Dispatch occurs after route/session snapshots.
- [ ] Page entry and exactly one first meaningful render are emitted for success, completed, and error terminal states.
- [ ] Existing widget rendering and navigation behavior are unchanged.

**Verify:** `flutter test test/market_page_trace_test.dart test/router_redirect_test.dart test/market_page_widget_test.dart` → all pass.

**Steps:**

- [ ] Write widget tests with an injected trace and seeded BLoC states; assert one render event and absence of UID/app payload.
- [ ] Run focused tests and confirm RED because `MarketPage` has no trace input.
- [ ] Construct one trace in the `/market` builder, record fixed gate snapshots, inject it into service/BLoC/page, and add a one-shot post-frame meaningful-render marker. Do not change widget selection or state predicates.
- [ ] Run focused tests to GREEN and commit:

```text
feat(market): correlate route to first render
```

### Task 5: Implement deterministic aggregation and percentile CLI

**Goal:** Convert captured real trace lines into auditable per-run CSV/Markdown summaries and nearest-rank P50/P95.

**Files:**
- Create: `lib/core/diagnostics/market_trace_aggregation.dart`
- Create: `tool/market_trace_summary.dart`
- Test: `test/market_trace_aggregation_test.dart`

**Acceptance Criteria:**
- [ ] Parser ignores unrelated logcat lines, validates trace schema, and groups by run ID.
- [ ] Complete and incomplete runs are separated; unmatched spans identify the B02 phase.
- [ ] Nearest-rank P50/P95 are computed only from supplied completed durations.
- [ ] Empty samples report unavailable rather than zero/fabricated data.
- [ ] CSV and Markdown output ordering is deterministic.

**Verify:** `flutter test test/market_trace_aggregation_test.dart` and `dart run tool/market_trace_summary.dart --help` → tests pass and usage exits 0.

**Steps:**

- [ ] Write table-driven RED tests with known durations `[10, 20, 30, 40, 50]`, incomplete spans, and mixed non-trace log lines; expect P50=30 and nearest-rank P95=50.
- [ ] Implement pure parsing/aggregation plus CLI arguments `--input`, `--csv`, and `--markdown`; reject missing input with usage and non-zero exit.
- [ ] Run focused tests and CLI smoke tests to GREEN and commit:

```text
feat(diagnostics): aggregate real market trace runs
```

### Task 6: Produce the real-device runbook and evidence status

**Goal:** Provide exact Android capture/aggregation commands and explicitly retain missing iOS evidence.

**Files:**
- Create: `docs/core-002-market-real-device-runbook.md`
- Create: `docs/core-002-market-tracing-evidence.md`

**Acceptance Criteria:**
- [ ] Runbook names physical Android, profile mode, trace flag, network state, cold/warm definition, 20 repetitions, capture command, and aggregator command.
- [ ] It distinguishes process-cold from session-warm without claiming Firestore network state beyond recorded metadata.
- [ ] Evidence document records no invented P50/P95 and contains `WAITING FOR REAL IOS DEVICE EVIDENCE`.
- [ ] CORE-003 remains blocked and B02 fix remains out of scope.

**Verify:** `rg -n "FYP_MARKET_TRACE=true|20|WAITING FOR REAL IOS DEVICE EVIDENCE|CORE-003" docs/core-002-market-*.md` → every required marker is present.

**Steps:**

- [ ] Write the concise checklist and evidence template with exact PowerShell/ADB commands for Windows.
- [ ] Review commands against the CLI implementation and commit:

```text
docs: add CORE-002 real-device measurement runbook
```

### Task 7: Run full non-regression and scope verification

**Goal:** Prove the final branch is formatted, analyzer-clean, test-clean, default-silent, and free of prohibited changes.

**Files:**
- Modify only evidence/plan status if command results require recording.

**Acceptance Criteria:**
- [ ] `dart format`, `flutter analyze`, and the full Flutter suite pass freshly.
- [ ] Default-disabled test proves zero Market diagnostic lines.
- [ ] PII sentinel scan and full-history Gitleaks scan pass.
- [ ] Diff contains no timeout/retry/fallback/pagination/index/query/business/UI/remote-telemetry changes.
- [ ] Worktree is clean after neutral local commits; no push occurs.

**Verify:** `dart format --output=none --set-exit-if-changed lib test tool && flutter analyze && flutter test` plus Gitleaks and diff review → exit 0.

**Steps:**

- [ ] Run all focused suites, formatter, analyzer, full tests, CLI smoke tests, YAML-independent diff checks, and Gitleaks.
- [ ] Inspect `git diff 4d6e0b6..HEAD` for every exclusion and record exact HEAD/results in the evidence document.
- [ ] Commit evidence-only updates if necessary, rerun `git diff --check`, and confirm `git status --short` is empty.
