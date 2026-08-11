# Release core mechanical batch V1 — fyp evidence

Date: 2026-08-11
Catalog source: `FYP2.0/gestfyp/planning/task_catalog_v3_2_1_3.json`
Baseline: `fbccad08e6a2eaf5786211096798e6185e3f7014`
Branch: `fix/release-core-market-ci-hygiene-v1`

## Baseline gates

- `dart format --output=none --set-exit-if-changed lib test`: 223 files,
  zero changes.
- `flutter analyze`: zero issues.
- `flutter test`: 557 tests passed.

## FYP-CORE-B02 — BLOCKED

### Trigger and call path

Opening the `/market` route creates `MarketBloc` and dispatches
`LoadMarketDraft`. `_onLoadMarketDraft` emits `MarketStatus.loading`, then
awaits three operations in strict sequence:

1. `MarketService.getUserRoster(uid)`;
2. `MarketService.getAllActivePlayers()`;
3. `MarketService.isRosterCompleted(uid)`.

The first and third operations perform an unbounded Firestore user-document
read; the roster lookup may then perform player-id reads. The second performs
an unbounded full query of active players when the five-minute session cache is
cold. Only completion or an emitted error reaches the handler's terminal
`initial`/`alreadyCompleted`/`error` state.

### Reproduction and confirmed failure mechanism

The first focused test deliberately left the catalog Future unresolved and
expected a terminal error after 20 ms. It failed with:

```text
Expected: MarketStatus.error
Actual:   MarketStatus.loading
test/market_bloc_load_test.dart:93
```

The final diagnostic suite controls each Future separately and demonstrates a
deterministic failure mechanism: any one of the roster, catalog, or completion
reads can retain `MarketStatus.loading` indefinitely, and downstream awaits are
not invoked until the preceding Future completes. The catch block handles
completed failures, including Firestore `unavailable`, but cannot handle a
Future that never completes.

This does not isolate which phase is responsible for the reported production
stall. Without per-phase tracing, the evidence cannot distinguish the auth or
entitlement gate, Firestore network/cache/query/index behavior, mapping, BLoC
emissions, or first render. The actual production root cause therefore remains
unproven and B02 cannot be closed as diagnosed.

Focused coverage in `test/market_bloc_load_test.dart`:

- populated success -> `initial` with roster and catalog;
- empty success -> terminal `initial` with empty lists;
- ordinary error -> terminal `error`;
- Firestore `unavailable` -> terminal `error`;
- each of the three unresolved reads -> demonstrated pending `loading`.

Blocker: CORE-002-grade correlated tracing is required to identify the actual
pending production phase. No production market code is changed.

## FYP-CORE-B02-FIX — BLOCKED

The production phase that stalls has not been isolated, so a local fix cannot
yet be proven correct. Guaranteeing termination would additionally require a
defined completion boundary and timeout/error/recovery policy. Per the catalog
and the explicit batch constraints, systematic timeouts, retry, caching, and
pagination belong to `FYP-CORE-003`. Choosing an arbitrary duration here would
invent release behavior before CORE-002 measurements and would be a partial
CORE-003 implementation. Production market code is therefore unchanged.

## CORE-003 BLOCKER PACKAGE — BLOCKED BY FYP-CORE-002

### Missing tracing

CORE-002 must first trace, with timestamps and correlation for a single market
load, at least the authentication gate, entitlement/app-mode gate, Firestore
query start/end, index/query-plan behavior, document mapping, BLoC emissions,
and first meaningful render. Current logs do not separate network wait from
Firestore cache behavior, mapping time, state computation, or widget build.

### Missing benchmark/device definition

There is no agreed target Android device, target iOS device, OS/build mode,
network profile, cold/warm cache matrix, realistic catalog snapshot, sample
count, or repeatable benchmark harness. Consequently no release P50/P95 has
been measured. The acceptable P50/P95 targets are also not defined; this batch
does not invent them.

### Why pagination is not mechanical

The BLoC and `MarketState` retain the complete active catalog. Both market
views then apply arbitrary case-insensitive substring matching with
`String.contains`, category/price/roster filters, and client-side sorting over
that full list. `minRequiredBudget` also derives category minima from every
available non-rostered athlete.

Fetching a page before applying those operations changes observable results:
a matching athlete may be on an unloaded page, global ordering becomes local
ordering, filters can report incomplete/empty data, and the minimum completion
budget can be wrong. Firestore has no native arbitrary substring query that is
equivalent to the current behavior. Therefore a `limit/startAfter` insertion
would not preserve search, filters, roster rules, ordering, or UI state.

### Decisions required before a future CORE-003

- measured bottleneck and agreed P50/P95 targets from CORE-002;
- target devices, dataset, cache/network matrix, and benchmark protocol;
- canonical server ordering and stable pagination cursor;
- search contract: prefix/tokenized index, external search service, or an
  explicitly approved client-side catalog strategy;
- which filters execute server-side and their composite indices;
- cache ownership, invalidation/versioning, memory ceiling, and offline policy;
- timeout values per operation plus recoverable error/retry UX;
- a correct strategy for global roster constraints and minimum-budget
  calculation under bounded pages.

No timeout, retry, cache, pagination, Firestore index, or search change is part
of this batch.

## FYP-TEST-001B — COMPLETED

Initial exact-baseline gap analysis:

| Gate | Initial evidence | Result |
|---|---|---|
| Every push / PR to main | `.github/workflows/ci.yml:6` | Already satisfied; jobs execute on PRs, but GitHub branch-protection required-check configuration is external and was not changed |
| Dart format | absent from CI; `dart format .` also crossed nested worktree build output in the canonical checkout | Missing |
| Analyze | `.github/workflows/ci.yml:70` | Already satisfied |
| Test | `.github/workflows/ci.yml:71` and beta fixtures at `:94` | Already satisfied |
| Build | fail-closed release check at `.github/workflows/ci.yml:130` plus debug beta APK at `:146` | Already satisfied; quality gate, no deploy |
| Firebase ownership | `.github/workflows/ci.yml:12` | Already satisfied |
| Secret scan | no workflow/configuration | Missing |

## FYP-TEST-008C — COMPLETED

Only the missing format step was added. It runs
`dart format --output=none --set-exit-if-changed lib test`, covering all 223
tracked Dart files while excluding nested worktrees and generated tooling. The
existing every-push trigger, PR trigger, analyze, test, fixture, fail-closed
release check, and beta debug build were not duplicated or weakened.

## FYP-TEST-008B — COMPLETED

Gitleaks `v8.30.1` is downloaded from the official release and its Linux
archive is checked against the published SHA-256 before execution. Checkout
uses `fetch-depth: 0`; `gitleaks git --log-opts=--all` scans current committed
content and all reachable history and exits non-zero on a finding.

The initial unconfigured full-history scan reported 13 findings, all Firebase
client API keys in generated public SDK configuration. A rule-specific
allowlist requires both an exact generated Firebase client path and an exact
`AIza` client-key shape for `gcp-api-key`/`generic-api-key` findings. It does
not disable either rule elsewhere and does not suppress any service credential
or private-key rule.

With the policy, the complete reachable history scans clean. A disposable
one-commit repository containing a synthetic Stripe key exits 1; a legitimate
environment-variable example exits 0. No secret value is printed by the
workflow (`--redact`).

## FYP-SEC-007 — ALREADY SATISFIED

The canonical release worktree has no `errori.txt`; Git does not track it, its
history contains no tracked copy, and `.gitignore:52` ignores it. The only
historical file is in the legacy archive, remains untouched, is a 2,141-byte
Flutter analyzer diagnostic, and produces zero Gitleaks findings. No artificial
repository change is required.

## Final non-regression

- Formatter gate: 224 tracked Dart files, zero changes.
- `flutter analyze`: zero issues.
- `flutter test`: 564 tests passed, including the seven new B02 tests.
- Beta fixture tests: 70 passed when the three test files are provided
  explicitly.
- Existing Android build gate: release without keystore failed for the expected
  `key.properties non trovato` condition; beta debug APK built successfully.
- CI workflow parsed successfully and the committed full-history secret scan
  returned zero findings.

Local Node 24 on Windows no longer expands `node --test <directory>` and fails
before executing a test; the workflow is pinned to Node 20, where the directory
form was introduced and remains its current contract. The explicit-file run is
green. This portability observation does not change the existing fixture gate
in this batch.

The Android build also reports future Flutter compatibility warnings for the
current Gradle, Android Gradle Plugin, and Kotlin plugin versions. The build is
green and dependency migration is outside this mechanical batch.
