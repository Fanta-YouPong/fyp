# Beta Test Fixtures Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers-extended-cc:subagent-driven-development (recommended) or superpowers-extended-cc:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Create eight safe, repeatable beta accounts and a reversible scenario switcher for market, lineup and calculated-matchday testing on Android.

**Architecture:** A Node.js utility under `tool/beta_fixtures` separates pure roster/scenario construction from authenticated Firebase REST access. It reuses the logged-in Firebase CLI OAuth session, reads the beta API key locally, backs up every shared document before mutation, and owns only prefixed fixture documents and generated test UIDs.

**Tech Stack:** Node.js 20 built-in test runner and `fetch`, Firebase CLI 15 OAuth session, Identity Toolkit REST, Firestore REST, Flutter Android beta flavor.

**User decisions (already made):** Use `test1@test.it` through `test8@test.it`; every password is `tester`; preserve the current account; operate only on `fanta-youpong-beta`; prepare open/closed/scheduled/expired/calculated states; start with market and formation open.

---

### Task 1: Build and validate fixture data

**Goal:** Produce deterministic valid rosters, lineups, account documents, scores, results and scenario documents from beta player input.

**Files:**
- Create: `tool/beta_fixtures/fixture_model.js`
- Create: `tool/beta_fixtures/fixture_model.test.js`

**Acceptance Criteria:**
- [ ] Complete rosters contain 25 distinct players with category counts `3/7/10/5` and total price at most 350.
- [ ] The incomplete roster is a deterministic subset and is never marked complete.
- [ ] Every lineup contains 11 distinct starters, five distinct bench players, no overlap, and the starters satisfy `5` category-1/2 plus `6` category-3/4.
- [ ] Calculated score details contain exactly one slot for each starter and include at least one bench substitution.
- [ ] Scenario timestamps make `open`, `scheduled`, `deadline-expired`, `closed` and `calculated` mechanically distinguishable.

**Verify:** `node --test tool/beta_fixtures/fixture_model.test.js` → all tests pass.

**Steps:**

- [ ] **Step 1: Write failing pure-model tests**

Use synthetic players whose prices make a valid roster possible and assert exact category, budget, lineup and timestamp invariants:

```js
assert.deepEqual(categoryCounts(roster), {1: 3, 2: 7, 3: 10, 4: 5});
assert.ok(totalPrice(roster) <= 350);
assert.equal(new Set([...lineup.titolari, ...lineup.panchina]).size, 16);
assert.equal(score.dettaglio.length, 11);
assert.ok(score.dettaglio.some((slot) => slot.sostituito));
```

- [ ] **Step 2: Verify RED**

Run the Task 1 verify command. Expect module-not-found or missing-export failures for `selectRoster`, `selectLineup`, `buildAccounts` and `buildScenario`.

- [ ] **Step 3: Implement the pure fixture model**

Export these contracts:

```js
export const accountEmails = Array.from({length: 8}, (_, i) => `test${i + 1}@test.it`);
const limits = new Map([[1, 3], [2, 7], [3, 10], [4, 5]]);

export function selectRoster(players) {
  const ordered = [...players].sort((a, b) =>
    a.prezzo - b.prezzo || a.rank - b.rank || a.id.localeCompare(b.id));
  const roster = [...limits].flatMap(([category, count]) =>
    ordered.filter((player) => player.categoria === category).slice(0, count));
  if (roster.length !== 25 || new Set(roster.map((p) => p.id)).size !== 25) {
    throw new Error('Active player inventory cannot satisfy 3/7/10/5');
  }
  if (roster.reduce((sum, player) => sum + player.prezzo, 0) > 350) {
    throw new Error('Cheapest valid beta roster exceeds 350 credits');
  }
  return roster;
}

export function selectLineup(roster) {
  const titolari = [
    ...roster.filter((p) => p.categoria <= 2).slice(0, 5),
    ...roster.filter((p) => p.categoria >= 3).slice(0, 6),
  ];
  const used = new Set(titolari.map((player) => player.id));
  const panchina = roster.filter((player) => !used.has(player.id)).slice(0, 5);
  if (titolari.length !== 11 || panchina.length !== 5) {
    throw new Error('Selected roster cannot produce an 11+5 lineup');
  }
  return {
    titolari: titolari.map((player) => player.id),
    panchina: panchina.map((player) => player.id),
  };
}

export function buildAccountDocuments({uids, roster, lineup}) {
  if (uids.length !== 8) throw new Error('Exactly eight fixture UIDs required');
  return uids.map((uid, index) => ({
    uid,
    email: accountEmails[index],
    username: `Tester ${index + 1}`,
    teamName: `Beta Team ${index + 1}`,
    hasSeenOnboarding: index !== 0,
    roster: index < 2 ? [] : index === 2
      ? roster.slice(0, 5).map((p) => p.id)
      : roster.map((p) => p.id),
    rosterCompletato: index >= 3,
    currentLineup: [4, 5, 7].includes(index) ? lineup : null,
    historical: index === 5,
    officeScore: index === 6,
  }));
}

export function buildScenario(name, now) {
  const minutes = (value) => new Date(now.getTime() + value * 60000);
  const states = {
    open: {marketOpen: true, stato: 'aperta', deadline: minutes(120)},
    scheduled: {marketOpen: false, stato: 'programmata', deadline: minutes(120)},
    'deadline-expired': {marketOpen: false, stato: 'aperta', deadline: minutes(-5)},
    closed: {marketOpen: false, stato: 'chiusa', deadline: minutes(-30)},
    calculated: {marketOpen: false, stato: 'programmata', deadline: minutes(1440)},
  };
  if (!(name in states)) throw new Error(`Unsupported scenario: ${name}`);
  return states[name];
}
```

Selection sorts by `prezzo`, then `rank`, then document ID, and throws before producing documents when any category or budget invariant cannot be met.

- [ ] **Step 4: Verify GREEN and commit**

Run the Task 1 verify command and `git diff --check`, then commit:

```powershell
git add tool/beta_fixtures/fixture_model.js tool/beta_fixtures/fixture_model.test.js
git commit -m "testdata: model beta fixture scenarios"
```

---

### Task 2: Add authenticated reversible Firebase access

**Goal:** Provide a secret-safe Firebase REST adapter with typed Firestore conversion, Auth create/update/delete operations and backup/restore primitives.

**Files:**
- Create: `tool/beta_fixtures/firebase_rest.js`
- Create: `tool/beta_fixtures/firebase_rest.test.js`
- Modify: `.gitignore`

**Acceptance Criteria:**
- [ ] The adapter refuses every project ID except `fanta-youpong-beta`.
- [ ] OAuth access comes from the logged-in Firebase CLI session and no token is printed or persisted.
- [ ] Firestore values round-trip strings, booleans, integers, doubles, nulls, timestamps, arrays and maps.
- [ ] Auth operations create or reuse by email, enforce password `tester`, and return stable UIDs.
- [ ] Backup captures an explicit missing-document marker as well as existing document data.
- [ ] `.state` backup files are ignored by Git.

**Verify:** `node --test tool/beta_fixtures/firebase_rest.test.js` → all tests pass without network access.

**Steps:**

- [ ] **Step 1: Write mock-fetch tests**

Inject `fetchImpl` and `accessTokenProvider` and assert project guards, REST paths, Firestore encoding and redacted errors:

```js
await assert.rejects(() => createFirebaseRest({projectId: 'fanta-youpong'}), /beta only/i);
assert.deepEqual(fromFirestoreFields(toFirestoreFields(sample)), sample);
assert.doesNotMatch(formatError(error), /refresh_token|Bearer /);
```

- [ ] **Step 2: Verify RED**

Run the Task 2 verify command. Expect missing adapter and conversion exports.

- [ ] **Step 3: Implement the adapter**

Locate global `firebase-tools/lib/auth.js`, call `getGlobalDefaultAccount()` and `getAccessToken(refreshToken)`, then use built-in `fetch` against:

```text
https://identitytoolkit.googleapis.com/v1/projects/fanta-youpong-beta/accounts
https://identitytoolkit.googleapis.com/v1/projects/fanta-youpong-beta/accounts:update
https://firestore.googleapis.com/v1/projects/fanta-youpong-beta/databases/(default)/documents
```

Expose `findAuthUser`, `upsertAuthUser`, `deleteAuthUser`, `getDocument`, `setDocument`, `deleteDocument`, `runQuery`, `backupDocuments` and `restoreDocuments`. Read the API key from `android/app/src/beta/google-services.json`; never log credentials.

- [ ] **Step 4: Ignore local state, verify and commit**

Append `tool/beta_fixtures/.state/` to `.gitignore`, run the Task 2 verify command and `git diff --check`, then commit:

```powershell
git add .gitignore tool/beta_fixtures/firebase_rest.js tool/beta_fixtures/firebase_rest.test.js
git commit -m "testdata: add reversible beta firebase adapter"
```

---

### Task 3: Create the idempotent seed command

**Goal:** Create or reconcile the eight Auth accounts and their permanent user-owned fixtures without touching unrelated users or players.

**Files:**
- Create: `tool/beta_fixtures/cli.js`
- Create: `tool/beta_fixtures/cli.test.js`
- Create: `tool/beta_fixtures/README.md`

**Acceptance Criteria:**
- [ ] `seed --dry-run` lists exactly eight emails and only allowed Firestore path families.
- [ ] A real seed first validates player inventory and saves `tool/beta_fixtures/.state/backup.json` before the first Firestore mutation.
- [ ] Rerunning seed reuses UIDs and resets only fixture-owned user documents/subcollections.
- [ ] Test1–test8 match the approved profile/roster/lineup/score matrix.
- [ ] Calculated fixtures include historical lineup, eleven authoritative score slots, public results and general/day leaderboard entries.
- [ ] Output reports emails, scenario and invariant counts but never password tokens or personal-account data.

**Verify:** `node --test tool/beta_fixtures/cli.test.js && node tool/beta_fixtures/cli.js seed --dry-run` → tests pass and dry run reports eight accounts, zero writes.

**Steps:**

- [ ] **Step 1: Write orchestration tests with a fake adapter**

Assert validation occurs before `setDocument`, backups precede writes, and a second run retains the same fake UIDs:

```js
assert.equal(events.indexOf('backup') < events.indexOf('write'), true);
assert.equal(summary.accounts.length, 8);
assert.equal(summary.projectId, 'fanta-youpong-beta');
assert.equal(summary.dryRunWrites, 0);
```

- [ ] **Step 2: Verify RED**

Run the Task 3 verify command. Expect the CLI module and command contracts to be absent.

- [ ] **Step 3: Implement `seed` and `seed --dry-run`**

Query active player documents, select the canonical roster, create/reuse Auth users and write:

```text
users/{uid}
users/{uid}/lineups/current
users/{uid}/lineups/beta-test-history
users/{uid}/scores/beta-test-history
fantagiornate/beta-test-history/results/{playerId}
classifiche/generale/entries/{uid}
classifiche/beta-test-history/entries/{uid}
```

The CLI must confirm the project guard before Auth or Firestore calls. README documents account purposes, password, commands, affected paths and restore semantics.

- [ ] **Step 4: Verify and commit**

Run the Task 3 verify command and `git diff --check`, then commit:

```powershell
git add tool/beta_fixtures/cli.js tool/beta_fixtures/cli.test.js tool/beta_fixtures/README.md
git commit -m "testdata: seed beta scenario accounts"
```

---

### Task 4: Implement scenario switching and restoration

**Goal:** Switch the shared beta calendar/market deterministically among all approved states and restore the pre-seed environment safely.

**Files:**
- Modify: `tool/beta_fixtures/cli.js`
- Modify: `tool/beta_fixtures/cli.test.js`
- Modify: `tool/beta_fixtures/README.md`

**Acceptance Criteria:**
- [ ] `scenario open|scheduled|deadline-expired|closed|calculated` changes only `config/market` and the two prefixed matchday documents.
- [ ] `status` reports effective market state, target state/deadline, calculated history and all eight account UIDs without secrets.
- [ ] Leaving Team and reapplying any scenario produces fresh relative timestamps.
- [ ] `restore` restores backed-up shared documents and removes only fixture-owned documents/Auth users recorded in the manifest.
- [ ] Every unsupported scenario or missing backup fails before writes.

**Verify:** `node --test tool/beta_fixtures/cli.test.js` → scenario, status and restore tests all pass.

**Steps:**

- [ ] **Step 1: Add failing command tests**

Drive `runCli(args, adapter, clock)` with a fixed clock and assert exact states:

```js
assert.equal(open.target.stato, 'aperta');
assert.ok(open.target.deadline > clock.now());
assert.equal(expired.target.stato, 'aperta');
assert.ok(expired.target.deadline < clock.now());
assert.equal(calculated.history.stato, 'calcolata');
```

- [ ] **Step 2: Verify RED**

Run the Task 4 verify command. Expect missing scenario/status/restore handlers.

- [ ] **Step 3: Implement commands and safety checks**

Use `beta-test-target` as the only fixture non-calculated target and `beta-test-history` as the calculated day. Restore reads only the saved manifest, checks its project ID and deletes only recorded created paths/users.

- [ ] **Step 4: Verify and commit**

Run the Task 4 verify command and `git diff --check`, then commit:

```powershell
git add tool/beta_fixtures/cli.js tool/beta_fixtures/cli.test.js tool/beta_fixtures/README.md
git commit -m "testdata: switch beta firebase scenarios"
```

---

### Task 5: Seed beta and open Android test gate

**Goal:** Execute the reviewed utility against `fanta-youpong-beta`, prove all fixtures and the initial open scenario, and launch the current beta APK on device `014c10de`.

**Files:**
- Runtime state only: `tool/beta_fixtures/.state/backup.json`
- No application-source modification expected.

**Acceptance Criteria:**
- [ ] `seed` reports eight reusable Auth accounts and valid roster/lineup counts.
- [ ] Signing in through Identity Toolkit succeeds for every `testN@test.it` with password `tester`.
- [ ] `scenario open` reports market open, target `aperta`, deadline in the future and history `calcolata`.
- [ ] `status` reads back every expected Firestore state after writes.
- [ ] `flutter run --no-resident -d 014c10de --flavor beta --dart-define=FYP_ENV=beta` installs and resumes `com.mav.fyp.beta`.
- [ ] No production project, deploy, push or merge operation occurs.

**Verify:** `node tool/beta_fixtures/cli.js seed && node tool/beta_fixtures/cli.js scenario open && node tool/beta_fixtures/cli.js status` followed by the Flutter launch command → eight accounts, open scenario, beta package resumed.

**Steps:**

- [ ] **Step 1: Confirm preconditions**

Run `git status --short --branch`, `firebase login:list`, `firebase projects:list`, `flutter devices`, and verify the utility dry run names only `fanta-youpong-beta` paths.

- [ ] **Step 2: Execute seed and verify authentication**

Run the Task 5 seed command. Then have the CLI perform a password sign-in check for each of the eight fixture emails and print only `testN@test.it: OK`.

- [ ] **Step 3: Apply and read back the initial scenario**

Run `scenario open` and `status`. Pass only if the effective market is open, `beta-test-target` is `aperta` with a future deadline, and `beta-test-history` is `calcolata`.

- [ ] **Step 4: Launch Android and hand off testing**

Run the Flutter launch command, confirm `adb shell pidof com.mav.fyp.beta` returns a PID, and provide the account matrix plus exact scenario-switch commands to the user.

- [ ] **Step 5: Record execution without committing runtime state**

Confirm `git status --short` does not list `.state/backup.json`. Do not commit, deploy, push or merge after external seed execution.
