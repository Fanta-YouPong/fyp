# CORE-002 Market Performance Tracing V1 Design

Date: 2026-08-11

Baseline ancestor: `fbccad08e6a2eaf5786211096798e6185e3f7014`

Starting point: `4d6e0b666d98a582a043c864f844354eafa1eea8`

Branch: `feat/core-002-market-performance-tracing-v1`

## Goal and acceptance boundary

Implement only local, structured, opt-in diagnostics for the Market load path.
The catalog requires a timeline that distinguishes auth, entitlement, query,
indices, mapping, BLoC, and rendering, plus P50/P95 evidence from real Android
and iOS target devices. This branch can implement the timeline and repeatable
collection/aggregation harness. It cannot close the real-device criterion
until measurements exist. iOS remains explicitly:

`WAITING FOR REAL IOS DEVICE EVIDENCE`

No performance target is defined here. No timeout, retry, fallback, pagination,
index, query, search, cache-policy, business-rule, Auth, entitlement, scoring,
payment, or UI behavior changes are allowed.

## Considered approaches

### 1. Typed local trace with compile-time opt-in — selected

A small market-specific tracer exposes enums and fixed diagnostic fields. It is
enabled only by `--dart-define=FYP_MARKET_TRACE=true`, writes one JSON object per
line to the local Flutter console/logcat, and shares one ephemeral run ID across
route, service, BLoC, and render instrumentation. A no-op implementation is used
otherwise.

This provides comparable data, makes PII difficult to introduce accidentally,
and has no remote dependency or production persistence.

### 2. Scattered `debugPrint` calls — rejected

This is smaller initially but produces inconsistent fields, weak correlation,
and no enforceable PII boundary. It is difficult to aggregate reliably.

### 3. Crashlytics, Cloud Logging, or Firebase Performance — rejected

Remote telemetry violates the approved local-only contract and would introduce
collection/configuration questions outside this task.

## Trace contract

Every emitted line starts with `[market-trace] ` followed by a JSON object. The
schema uses fixed keys only:

- `schemaVersion`: integer schema version;
- `runId`: local ephemeral correlation identifier generated only when enabled;
- `sequence`: monotonically increasing event number within the run;
- `phase`: a closed enum;
- `operation`: a closed enum identifying route, dispatch, the three B02 calls,
  Firestore query, mapping, BLoC transition, or meaningful render;
- `event`: `start`, `end`, `error`, or `snapshot`;
- `elapsedMs`: monotonic elapsed time since the trace started;
- `durationMs`: present only for a completed/error span;
- `totalElapsedMs`: present on the meaningful-render terminal event;
- aggregate numeric counts such as `documentCount` or `athleteCount`;
- closed diagnostic enums for `temperature`, `source`, `state`, and redacted
  `errorCategory` when applicable.

There is no general-purpose `Map<String, dynamic>` metadata API. Callers cannot
attach UID, email, token, player ID, player name, document payload, raw error
message, route query, or other arbitrary strings. Authentication is represented
only as authenticated/not-authenticated. App mode is mapped to a closed enum.

The tracer does not import or call Crashlytics, Cloud Logging, Firestore, local
storage, or any networking API. Its only production sink is local console output.

## Activation and disabled behavior

The sole activation switch is:

```text
--dart-define=FYP_MARKET_TRACE=true
```

The default is false. `FYP_MARKET_TRACE` values other than the literal boolean
`true` remain disabled. When disabled, the factory returns a shared no-op tracer:
it creates no run ID, reads no clock, stores no events, produces no Market trace
line, and performs no remote or persistent operation.

Tests may inject an in-memory sink and monotonic fake clock directly; this does
not create another runtime activation mechanism.

## Phase mapping and data flow

The seven catalog phases remain the source of truth:

1. `auth`: route entry records only authenticated/not-authenticated.
2. `entitlement`: the current Market path has no entitlement gate. The trace
   records the closed state `notPresentInPath`; it does not create or alter one.
   The already-present app-mode projection is recorded separately as a closed
   gate snapshot.
3. `query`: distinct spans identify `getUserRoster`,
   `getAllActivePlayers`, and `isRosterCompleted`, plus their Firestore reads.
4. `indices`: the client SDK does not expose query plans/index selection. The
   trace records `notExposedByClientSdk` rather than inventing an index result.
5. `mapping`: roster ID selection, player document deserialization, catalog
   deserialization, and roster-completed scalar mapping are timed separately.
6. `bloc`: `LoadMarketDraft` dispatch and load-related status transitions are
   recorded without changing state or event semantics.
7. `rendering`: the page records entry and exactly one first meaningful render
   after a terminal load state (`initial`, `alreadyCompleted`, or `error`).

Route construction creates the enabled/no-op trace and injects the same instance
into `MarketService`, `MarketBloc`, and `MarketPage`. BLoC-level spans surround
each of the three awaited B02 Futures, so an incomplete run identifies the last
started operation even if a fake service or unresolved Future never completes.

Service-level events add only facts available without changing queries:

- the existing five-minute in-memory catalog cache reports cold/warm;
- Firestore snapshot metadata reports cache/server origin after completion;
- document and athlete counts are aggregate numbers;
- network transfer state is not claimed because the client API does not expose
  it reliably;
- query-plan/index selection is not claimed for the same reason.

## Error and incomplete-run behavior

Existing exceptions continue through the current BLoC catch path unchanged.
Tracing emits a fixed error category and closes only the span that actually
failed. Raw exception text is never emitted.

No watchdog, timer, timeout, retry, or fallback is added. If a Future remains
unresolved, its `start` event has no matching `end` or `error`; that absence is
the diagnostic signal for B02.

## Aggregation harness

A repository-local Dart tool reads captured `[market-trace]` JSON lines. It:

- validates the schema and groups events by `runId`;
- reports complete and incomplete runs separately;
- calculates per-operation and total durations from actual completed events;
- groups cold/warm and cache/server observations when present;
- reports document/athlete counts;
- calculates nearest-rank P50 and P95 only from supplied real measurements;
- never supplies targets or fabricates missing samples.

The tool accepts an input log file and emits deterministic CSV plus a concise
Markdown summary suitable for the CORE-002 evidence record. Parsing and
percentile logic are pure and unit-tested.

## Test design

Implementation follows red-green TDD. Tests must prove:

- disabled-by-default and non-`true` activation produce zero records;
- schema/order/durations for a successful trace;
- fixed redacted failure categories and no raw error message;
- distinct unmatched start events for each of the three unresolved B02 Futures;
- success, empty, error, and Firestore-unavailable business results are unchanged;
- first meaningful render is emitted once;
- cold/warm session-cache and Firestore cache/server facts are reported only
  when reliably available;
- serialized records cannot contain seeded UID, email, token, player ID, player
  name, document payload, or raw exception text;
- aggregation identifies incomplete runs and derives P50/P95 from known samples.

The seven existing B02 characterization tests remain in the branch.

## Real-device evidence protocol

Android uses a physical device and a profile build with the explicit trace flag.
Collect separate process-cold and session-warm runs under recorded network
conditions. Capture raw logcat/console lines, retain the unmodified input log,
then run the aggregator. Twenty completed repetitions per scenario provide a
minimal sample set on which a nearest-rank P95 can be calculated; this is a
collection protocol, not a performance target.

No iOS simulator result substitutes for the catalog's real-device evidence.

## Scope and rollback

The implementation changes only diagnostic infrastructure, Market-path wiring,
tests, the local aggregation tool, and documentation. It does not modify query
shape, Firestore configuration, application UI, or remote systems.

Rollback is a local `git revert` of the branch commits. With tracing disabled,
there is no persisted diagnostic state to migrate or clean up.
