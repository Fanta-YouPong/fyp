# Beta Test Fixtures Design

## Goal and safety boundary

Prepare repeatable end-user test data exclusively in Firebase project
`fanta-youpong-beta`. Production, the currently used personal account,
Firebase Functions, rules and indexes are outside scope. All generated Auth
accounts use addresses `test1@test.it` through `test8@test.it` and password
`tester`.

Before the first write, the fixture tool records the current values of every
pre-existing global document it will change. Fixture-owned documents use the
`beta-test-` prefix or one of the eight generated UIDs. Cleanup and restore use
that manifest and never delete unrelated data.

## Permanent account matrix

| Account | Profile and roster | Formation and scores | Intended test |
|---|---|---|---|
| `test1@test.it` | Onboarding incomplete | None | First access and onboarding |
| `test2@test.it` | Onboarding complete, empty roster | None | Empty market/team states |
| `test3@test.it` | Incomplete roster | None | Roster limits and completion flow |
| `test4@test.it` | Valid 25-player roster | No lineup | Complete roster without formation |
| `test5@test.it` | Valid 25-player roster | Current valid lineup | Current formation and persistence |
| `test6@test.it` | Valid 25-player roster | Current lineup, historical snapshot and score | Historical report, Home deep link and player details |
| `test7@test.it` | Valid 25-player roster | Calculated office score, no lineup snapshot | Office-score state |
| `test8@test.it` | Valid 25-player roster | Current lineup, no score or leaderboard entry | Missing score/rank states |

Complete rosters are selected from existing active beta players and must obey
the canonical `3/7/10/5` category limits and the 350-credit budget. Lineups use
11 starters (`5` from categories 1/2 and `6` from categories 3/4) plus five
distinct bench players. Player documents are read-only fixture inputs.

## Switchable global scenarios

Only one target matchday can govern the lineup window at a time. Therefore the
global states are applied sequentially, while the account fixtures remain
stable:

1. `open`: market flag true with future close time; target matchday `aperta`
   with future deadline.
2. `scheduled`: market closed; target matchday `programmata` with future
   deadline.
3. `deadline-expired`: target remains `aperta`, but its deadline is in the
   past, exercising the effective server/client lock.
4. `closed`: target matchday `chiusa`, awaiting calculation.
5. `calculated`: historical matchday `calcolata` with user scores, immutable
   lineup snapshots, public results and leaderboard entries; the next target
   remains `programmata`.

Dates are generated relative to the application time when a scenario is
applied. Fixture matchdays are deliberately earlier than the existing future
beta calendar so the intended non-calculated target is deterministic.

## Firestore data flow

The fixture process may write only these paths in the beta project:

- `config/market` — backed up before changing `isMercatoAperto`, `chiusuraAt`
  and `riaperturaTesto`;
- `fantagiornate/beta-test-target` and
  `fantagiornate/beta-test-history`;
- fixture-owned `results` documents below the historical matchday;
- `users/{fixtureUid}` and fixture-owned `lineups/current`,
  `lineups/beta-test-history`, and `scores/beta-test-history`;
- `classifiche/generale/entries/{fixtureUid}` and
  `classifiche/beta-test-history/entries/{fixtureUid}`.

The calculated score uses one authoritative slot per snapshotted starter.
Bench votes and at least one substitution are included so report-card behavior
is verifiable. The office-score account stores `ufficio: true` with no invented
per-player breakdown.

## Administrative mechanism and failure handling

The preferred mechanism is an idempotent local fixture utility authenticated
through the already logged-in Firebase CLI. Auth users are created or reused by
email; reruns reset only fixture-owned documents to their declared state. The
utility supports `seed`, `scenario <name>`, `status`, and `restore` operations.
Tokens, passwords and OAuth refresh credentials are never printed or committed.

If player inventory cannot satisfy category and budget constraints, the seed
stops before user-document writes and reports the missing constraint. If any
write fails, the tool stops, reports the exact fixture path, and leaves the
backup manifest available for restore.

## Verification

After seeding:

- all eight Auth accounts can sign in with password `tester`;
- every user document matches its declared roster/lineup/score state;
- complete rosters and lineups pass the same canonical constraints as the app;
- scenario `open` makes Market and Formation editable;
- scheduled, expired and closed scenarios expose no edit action;
- calculated scenario exposes Home latest-day card, historical Team report and
  leaderboard data;
- the Android app remains the beta flavor connected to
  `fanta-youpong-beta`.

No Firebase deployment, production write, Git merge or push is part of this
work.
