# Release core mechanical batch V1 design

Date: 2026-08-11
Client baseline: `fbccad08e6a2eaf5786211096798e6185e3f7014`
Backoffice baseline: `720deb51bebc83c2adea84ccdc3346264257ef81`

## Scope and isolation

The batch is executed in two sibling worktrees so neither canonical checkout is
modified directly and repository-wide tools cannot descend into another
worktree:

- `fyp-release-core-market-ci-hygiene-v1` on
  `fix/release-core-market-ci-hygiene-v1`;
- `gestfyp-release-core-market-ci-hygiene-v1` on
  `fix/release-core-market-ci-hygiene-v1-gestfyp`.

There is no push, deploy, Firebase production change, GitHub change, scoring,
authentication, payment, entitlement, UI redesign, or importer work.

## Market loading diagnosis

`FYP-CORE-B02` is diagnostic first. The investigation traces
`LoadMarketDraft` through `MarketBloc` into each awaited `MarketService` read
and records the precise pending state. A deterministic reproduction must prove
which unresolved future keeps the state non-terminal.

`FYP-CORE-B02-FIX` is implemented only if the demonstrated cause is local and
does not require the timeout, retry, pagination, indexing, caching, or search
decisions assigned to `FYP-CORE-003`. Otherwise the diagnosis is completed and
the fix remains blocked with its exact dependency.

## CORE-003 boundary

`FYP-CORE-003` remains `BLOCKED BY FYP-CORE-002`. No partial timeout, cache, or
pagination implementation is allowed. Its blocker package must record:

- the missing phase tracing and P50/P95 measurements;
- the missing target devices, dataset, and benchmark protocol;
- that performance targets must be agreed rather than invented in this batch;
- that substring search, filters, ordering, and roster rules currently operate
  over the complete client-side catalog;
- the query/search contract and index decisions required before bounded
  pagination can preserve current behavior.

## Quality gates

The catalog is interpreted against the exact release baselines, not its stale
workspace snapshot. Read-only gap analyses close `FYP-TEST-001` and
`FYP-TEST-001B`. Existing gates are preserved and reported as already
satisfied. Only missing requirements are added:

- the client formatter is restricted to its Dart source/test roots;
- the backoffice receives the existing beta web build command as a CI build
  gate, with no deployment;
- both repositories receive the same fail-closed secret-scanning policy over
  the checkout and complete Git history.

The final secret-scanning configuration must reject a detector-recognized fake
secret in an isolated disposable repository and accept a legitimate fixture.
Historical findings, if any, are reported explicitly rather than suppressed
generically.

## SEC-007

`errori.txt` is handled through evidence. The canonical client has no such
file and ignores it. The backoffice release baseline has an empty ignored file
only in its working directory and does not track it. The legacy archive is not
modified. No artificial repository change is introduced when these facts meet
the catalog criteria.

## Verification

Before changes, both worktrees must pass format, analyze, and their complete
Flutter test suites. After changes, targeted red/green evidence is followed by
the complete relevant Flutter, Node/functions, rules, format, analyze, test,
build, and secret-scanning gates. Commits remain local and use neutral
Conventional Commit messages.
