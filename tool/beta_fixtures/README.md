# Beta Firebase fixtures

This utility prepares eight repeatable test accounts in Firebase project
`fanta-youpong-beta`. It refuses every other project. It does not deploy
Firebase resources and it must never be used against production.

## Accounts

All accounts use password `tester`.

| Account | Purpose |
| --- | --- |
| `test1@test.it` | Onboarding incomplete; no roster, lineup or score |
| `test2@test.it` | Onboarding complete; empty roster |
| `test3@test.it` | Incomplete five-player roster |
| `test4@test.it` | Valid 25-player roster; no lineup |
| `test5@test.it` | Valid roster and current lineup |
| `test6@test.it` | Valid roster, current and historical lineups, calculated score and ranks |
| `test7@test.it` | Valid roster and office score, without a lineup snapshot |
| `test8@test.it` | Valid roster and current lineup, without score or leaderboard entry |

The canonical roster contains `3/7/10/5` active players from categories 1–4,
costs at most 350 credits, and is selected deterministically from beta player
documents. A lineup has 11 starters (five from categories 1–2 and six from
categories 3–4) plus five distinct bench players.

## Commands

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

Scenario switching and restore are implemented by the next fixture-tool task.
Its restore preview command will be:

```powershell
node tool/beta_fixtures/cli.js restore --dry-run
```

The preview must read the local manifest, report only recorded fixture paths
and created Auth UIDs, and perform zero writes. Until that command is
implemented, do not delete `.state/backup.json` after a real seed.

## Path ownership

Seed owns and may reconcile only these path families:

- `users/{uid}` for the eight fixture UIDs;
- `users/{uid}/lineups/current`;
- `users/{uid}/lineups/beta-test-history`;
- `users/{uid}/scores/beta-test-history`;
- `fantagiornate/beta-test-history/results/{playerId}`;
- `classifiche/generale/entries/{uid}`;
- `classifiche/beta-test-history/entries/{uid}`.

`config/market`, `fantagiornate/beta-test-target`, and
`fantagiornate/beta-test-history` are backed up during seed but are not created
or changed yet. Scenario switching owns those writes in the next task. Player
documents are read-only inputs.

## Backup and restore semantics

Before its first Firestore mutation, seed writes
`tool/beta_fixtures/.state/backup.json`. The ignored file stores raw Firestore
wire fields, including explicit missing-document markers, so existing values
can be restored losslessly. Its manifest records Auth users created by the
tool and every fixture-owned path. Reruns retain the original backup and add a
raw snapshot for any newly encountered fixture path before changing it.

Restore must use only this manifest: restore every backed-up existing document,
remove paths originally marked missing, and delete only Auth users recorded as
created by the fixture tool. Existing Auth users reused by email must remain.
