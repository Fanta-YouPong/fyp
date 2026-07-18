# Market Notice and Lineup Window Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers-extended-cc:subagent-driven-development (recommended) or superpowers-extended-cc:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Persist the closed-market dialog once per account and prevent lineup editing before the target matchday is open while translating stale server rejections.

**Architecture:** A focused Firestore-backed notice service atomically claims the per-account dialog and is injected into the market widget for testing. The pure lineup-window model mirrors the server state/deadline guard, exposes an explicit UI reason, and the lineup service translates the race-condition fallback error.

**Tech Stack:** Flutter, Dart, flutter_bloc, cloud_firestore, cloud_functions, flutter_test.

**User decisions (already made):** The closed-market dialog appears once per account; remove its toggle; keep changes scoped; use test-first; create separate commits per implementation task.

---

### Task 1: Persist the closed-market notice per account

**Goal:** Show the closed-market dialog on only the first eligible visit for an authenticated account without blocking read-only market access.

**Files:**
- Create: `lib/features/market/services/market_closed_notice_service.dart`
- Modify: `lib/features/market/market_page.dart`
- Modify: `test/market_page_widget_test.dart`

**Acceptance Criteria:**
- [ ] First successful claim displays `Mercato chiuso`.
- [ ] A previously claimed account displays no dialog after page reconstruction.
- [ ] The dialog contains no checkbox and no `Non mostrarlo più` text.
- [ ] Claim failure leaves `Consultazione listino` usable and displays no blocking dialog.
- [ ] The compact `Mercato chiuso · riapre a gennaio. Solo consultazione.` reminder remains visible.

**Verify:** `flutter test test/market_page_widget_test.dart` → all market widget tests pass.

**Steps:**

- [ ] **Step 1: Write failing widget tests and a fake claim service**

Add a fake implementing a small `MarketClosedNoticeStore` contract with a queued result/error, inject it into `MarketPage`, and assert the four observable states above. The first test must initially fail because `MarketPage` has no store parameter and still renders `CheckboxListTile`.

```dart
class _FakeNoticeStore implements MarketClosedNoticeStore {
  _FakeNoticeStore({this.shouldShow = true, this.error});
  final bool shouldShow;
  final Object? error;
  final claimedUids = <String>[];

  @override
  Future<bool> claim(String uid) async {
    claimedUids.add(uid);
    if (error != null) throw error!;
    return shouldShow;
  }
}
```

- [ ] **Step 2: Verify RED**

Run `flutter test test/market_page_widget_test.dart`; expect compilation/test failure showing the missing `MarketClosedNoticeStore`/constructor injection and the old checkbox behavior.

- [ ] **Step 3: Add the transactional store**

Define an injectable interface and Firestore implementation. In `claim`, transact on `users/{uid}`: return `false` when `marketClosedNoticeSeenAt` already exists; otherwise update it with `FieldValue.serverTimestamp()` and return `true`.

```dart
abstract interface class MarketClosedNoticeStore {
  Future<bool> claim(String uid);
}

class FirestoreMarketClosedNoticeStore implements MarketClosedNoticeStore {
  FirestoreMarketClosedNoticeStore({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;
  final FirebaseFirestore _firestore;

  @override
  Future<bool> claim(String uid) => _firestore.runTransaction((tx) async {
        final ref = _firestore.collection('users').doc(uid);
        final snap = await tx.get(ref);
        if (snap.data()?['marketClosedNoticeSeenAt'] != null) return false;
        tx.update(ref, {'marketClosedNoticeSeenAt': FieldValue.serverTimestamp()});
        return true;
      });
}
```

- [ ] **Step 4: Integrate the claim into the consultation page**

Resolve the current account through `AuthServiceScope`, pass UID/store into `_ConsultazioneListino`, await `claim` after the first frame, and display the dialog only for `true`. Catch claim failures so consultation remains available. Remove the process-global `_modalChiusuraVisto`, local checkbox state, and `CheckboxListTile`; retain the compact reminder.

- [ ] **Step 5: Verify GREEN and commit**

Run `dart format` on changed Dart files, then `flutter test test/market_page_widget_test.dart`. Commit only Task 1 files with `fix(market): show closed notice once per account`.

### Task 2: Align lineup availability and user-facing errors

**Goal:** Make scheduled/deadline-closed lineups read-only before editing and translate authoritative server rejections without losing the draft.

**Files:**
- Modify: `lib/core/models/schieramento_window.dart`
- Modify: `lib/features/team/widgets/lineup_lock_badge.dart`
- Modify: `lib/features/team/services/lineup_service.dart`
- Modify: `test/schieramento_window_test.dart`
- Create: `test/lineup_lock_badge_test.dart`
- Create: `test/lineup_service_error_test.dart`
- Re-run: `test/lineup_bloc_test.dart`

**Acceptance Criteria:**
- [ ] Empty calendar remains fail-open.
- [ ] Earliest non-calculated `programmata` matchday yields a closed window with reason `nonAncoraAperta`.
- [ ] `aperta` before stored deadline remains editable; at/after deadline it is closed.
- [ ] The scheduled badge displays the approved user copy and contains no `target` or `programmata` terms.
- [ ] A technical callable closed-window message maps to the approved copy.
- [ ] Existing BLoC failure test confirms the lineup draft remains intact.

**Verify:** `flutter test test/schieramento_window_test.dart test/lineup_lock_badge_test.dart test/lineup_service_error_test.dart test/lineup_bloc_test.dart` → all targeted tests pass.

**Steps:**

- [ ] **Step 1: Write failing pure-model tests**

Extend the fixture to accept `stato` and `deadline`. Add assertions for scheduled closed/reason, open pre-deadline, and open exactly at deadline. They must fail because the current calculation ignores status and stored deadline.

```dart
expect(finestraSchieramento([scheduled], now).motivo,
    MotivoFinestraSchieramento.nonAncoraAperta);
expect(finestraSchieramento([scheduled], now).aperta, isFalse);
```

- [ ] **Step 2: Write failing badge and error-translation tests**

Pump `LineupLockBadge` with a scheduled window and assert the exact approved copy. Extract a pure `lineupSaveErrorMessage(code, message)` helper and test that a `failed-precondition` message containing `giornata target` maps to the approved copy while unrelated messages remain readable.

- [ ] **Step 3: Verify RED**

Run the targeted Verify command; expect failures for the missing reason enum/helper and scheduled UI behavior.

- [ ] **Step 4: Implement the minimal aligned window model**

Add `MotivoFinestraSchieramento { disponibile, nonAncoraAperta, bloccata }`. Select the earliest non-calculated dated target, prefer its stored deadline over `dataInizio - 15 minutes`, require `stato == StatoGiornata.aperta`, and retain fail-open when no target exists. Return `nonAncoraAperta` for `programmata`, otherwise `bloccata` when closed.

- [ ] **Step 5: Render scheduled state and map stale rejections**

In `LineupLockBadge`, branch on `nonAncoraAperta` and render the approved title/body without internal terminology. In `LineupService`, map the technical closed-window `FirebaseFunctionsException` to the same approved body; retain network handling and generic fallback. Do not change `LineupBloc`, whose active-state error path already preserves the draft.

- [ ] **Step 6: Verify GREEN and commit**

Format changed files and run the targeted Verify command. Commit Task 2 files with `fix(lineup): align availability with matchday state`.

### Final verification

- [ ] Run `flutter analyze` and expect no errors.
- [ ] Run `flutter test` and expect the complete suite to pass.
- [ ] Confirm `git status --short` is empty.
- [ ] Do not deploy Firebase, push, or merge to `main`.
