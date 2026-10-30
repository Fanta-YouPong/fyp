# Beta Firebase fixtures

This utility prepares eight repeatable test accounts in Firebase project
`fanta-youpong-beta`. It refuses every other project. It does not deploy
Firebase resources and it must never be used against production.

## Accounts

All accounts use password `tester`.

| Account | UID | Purpose |
| --- | --- | --- |
| `test1@test.it` | `beta-test-user-1` | Onboarding incomplete; no roster, lineup or score |
| `test2@test.it` | `beta-test-user-2` | Onboarding complete; empty roster |
| `test3@test.it` | `beta-test-user-3` | Incomplete five-player roster |
| `test4@test.it` | `beta-test-user-4` | Valid 25-player roster; no lineup |
| `test5@test.it` | `beta-test-user-5` | Valid roster and current lineup |
| `test6@test.it` | `beta-test-user-6` | Active beta entitlement; valid roster, current and historical lineups, calculated score and ranks |
| `test7@test.it` | `beta-test-user-7` | Valid roster and office score, without a lineup snapshot |
| `test8@test.it` | `beta-test-user-8` | Valid roster and current lineup, without score or leaderboard entry |

The canonical roster contains `3/7/10/5` active players from categories 1–4,
costs at most 350 credits, and is selected deterministically from beta player
documents. A lineup has 11 starters (five from categories 1–2 and six from
categories 3–4) plus five distinct bench players.

## Commands

### CORE-002 targeted account

The targeted command supports only `beta-test-user-4` in
`fanta-youpong-beta`. It pins the approved 25-player roster and re-reads every
player before any future write. A changed, missing, inactive, or invalid player
causes a hard failure; the command never substitutes another player.

Run the live, read-only preflight without a password prompt:

```powershell
node tool/beta_fixtures/cli.js seed-account beta-test-user-4 --dry-run
```

The non-dry-run form is deliberately interactive and is not part of routine
fixture seeding:

```powershell
node tool/beta_fixtures/cli.js seed-account beta-test-user-4
```

It accepts no project or password flags and no password environment variable.
For a missing exact pair it prompts twice through hidden TTY input, validates a
strong disposable password, creates the deterministic Auth UID, and creates
`users/beta-test-user-4` with an `exists=false` precondition and server-side
timestamps. An exact existing Auth/Firestore pair is a no-op and never resets
the password. Partial or conflicting state fails without modification. If the
Firestore create fails after this invocation created Auth, the command first
reconciles an ambiguous response, then removes and verifies removal of only
that newly-created Auth user when rollback is required.

### Broad fixtures

Preview seed scope without loading credentials, constructing the Firebase
adapter, or making network calls:

```powershell
node tool/beta_fixtures/cli.js seed --dry-run
```

Seed or reconcile the permanent accounts (requires a logged-in Firebase CLI):

```powershell
node tool/beta_fixtures/cli.js seed
```

Rerunning `seed` reuses each email's stable UID. It resets only the fixture
paths listed below. The command prints fixture emails, UIDs, scenario name and
invariant counts; it never prints the password, OAuth tokens or personal
account data.

Apply one of the five repeatable calendar and market scenarios:

```powershell
node tool/beta_fixtures/cli.js scenario open
node tool/beta_fixtures/cli.js scenario scheduled
node tool/beta_fixtures/cli.js scenario deadline-expired
node tool/beta_fixtures/cli.js scenario closed
node tool/beta_fixtures/cli.js scenario calculated
```

`open` opens the market and target with a future deadline. `scheduled` closes
the market and schedules the target. `deadline-expired` leaves the target open
past its deadline. `closed` closes the target. `calculated` keeps the historical
day calculated, schedules the next target and closes the market. Every apply
captures a new clock; the historical day remains calculated in every scenario
so the test 6 and test 7 score data remains usable.

Inspect the effective market status, raw market flag and close time, target
state and deadline, historical state, and the eight manifest accounts without
making writes:

```powershell
node tool/beta_fixtures/cli.js status
```

Restore the original shared documents, remove only fixture-owned data that was
originally absent, and delete only fixture Auth users recorded by the tool:

```powershell
node tool/beta_fixtures/cli.js restore
```

## Path ownership

Seed owns and may reconcile only these path families:

- `users/{uid}` for the eight fixture UIDs;
- `users/{uid}/lineups/current`;
- `users/{uid}/lineups/beta-test-history`;
- `users/{uid}/scores/beta-test-history`;
- `fantagiornate/beta-test-history/results/{playerId}`;
- `classifiche/generale/entries/{uid}`;
- `classifiche/beta-test-history/entries/{uid}`.

Scenario switching writes only `config/market`,
`fantagiornate/beta-test-target`, and `fantagiornate/beta-test-history`. These
three documents were backed up by seed. Player documents and unrelated
documents or subcollections are never changed.

## Backup and restore semantics

Before its first Firestore mutation, seed writes
`tool/beta_fixtures/.state/backup.json`. The ignored file stores raw Firestore
wire fields, including explicit missing-document markers, so existing values
can be restored losslessly. Its manifest records Auth users created by the
tool and every fixture-owned path. Reruns retain the original backup and add a
raw snapshot for any newly encountered fixture path before changing it.

Restore uses only the validated backup and manifest: it restores every
backed-up existing document byte-for-byte at the Firestore wire-field level,
removes paths originally marked missing, and deletes only Auth users recorded
as created or pending by the fixture tool. Existing Auth users reused by email
remain.

Do not edit or delete `.state/backup.json` before restore. Restore is
destructive for fixture-owned documents and fixture-created Auth accounts; it
preserves unrelated data. If seed fails while creating Auth users, before any
Firestore backup or write, `restore` can still remove the recorded partial Auth
setup. Once Firestore work has begun, restore cannot recover a damaged or
missing backup. If an operation fails partway through, the state file is
deliberately retained: correct the failure and run `restore` again. The state
file is cleared only after the full restore succeeds.
