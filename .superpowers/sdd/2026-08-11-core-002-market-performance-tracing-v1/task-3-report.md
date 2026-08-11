# Task 3 report: Firestore, cache, index visibility, and mapping tracing

## RED / GREEN evidence

- **RED:** `flutter test test/market_service_trace_test.dart` failed before
  implementation because `MarketService` had neither the optional
  `firestore`/`trace` constructor arguments nor
  `resetCatalogCacheForTest`. This is the expected missing-feature failure
  from the new FakeFirebaseFirestore trace contract.
- **GREEN:** After the minimal injection and closed trace spans were added,
  `flutter test test/market_service_trace_test.dart` passed all three tests:
  empty roster/user document, 31-ID sequential chunking and player mapping,
  and cold catalog mapping followed by a warm session-cache hit.

## Query and cache preservation

| Existing behavior | Preserved implementation |
| --- | --- |
| User reads | `collection('users').doc(uid).get()` remains one read in each existing caller. |
| Roster player reads | `collection('players').where(FieldPath.documentId, whereIn: chunk).get()` is unchanged; the 30-item chunk size and sequential `for` loop are unchanged. |
| Catalog read | `collection('players').where('isActive', isEqualTo: true).get()` is unchanged. |
| Catalog cache | The same static list/timestamp and strict five-minute condition return the same cached list; tracing only emits a fixed warm aggregate snapshot. |
| Error behavior | Existing exceptions are rethrown without wrapping or replacement. |

No trace path reads from or writes to Firestore. Completed snapshot spans derive
only `cache` or `server` from `SnapshotMetadata.isFromCache`. Index records
state only `notExposedByClientSdk`; they do not claim an index or query plan.

## Files

- `lib/core/services/market_service.dart`
- `lib/core/services/players_query.dart`
- `test/market_service_trace_test.dart`

`lib/core/diagnostics/market_load_trace.dart` did not require any new closed
operation or state.

## Commands and results

```text
flutter test test/market_service_trace_test.dart
PASS: 3 tests passed

flutter analyze lib/core/services/market_service.dart lib/core/services/players_query.dart test/market_service_trace_test.dart
PASS: No issues found

dart format --output=none --set-exit-if-changed lib/core/services/market_service.dart lib/core/services/players_query.dart test/market_service_trace_test.dart lib/core/diagnostics/market_load_trace.dart
PASS: 4 files formatted, 0 changed

git diff --check
PASS: exit 0
```

## Commit

`feat(market): trace Firestore and mapping subphases`

## Self-review

- Constructor injection is optional, so `MarketService()` remains compatible.
- Query spans close with aggregate document counts and the snapshot source only.
- Mapping spans close with aggregate athlete/document counts only.
- Cache hits emit a warm aggregate fact and make no source, network, index, or
  document-payload claim.
- Sentinel UID, email, token, player ID, and player name are seeded in tests
  and asserted absent from all trace lines.
- The trace defaults to disabled; no activation behavior was added or changed.

## Concerns

No known functional concern. FakeFirebaseFirestore supplies server metadata in
these tests; the cache/server branch is intentionally the direct closed mapping
of `SnapshotMetadata.isFromCache`, with no broader network-state inference.
