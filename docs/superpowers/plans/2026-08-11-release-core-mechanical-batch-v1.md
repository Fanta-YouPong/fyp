# Release Core Mechanical Batch V1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use
> `superpowers-extended-cc:test-driven-development` for code changes,
> `superpowers-extended-cc:systematic-debugging` for B02, and
> `superpowers-extended-cc:verification-before-completion` before final claims.

**Goal:** Complete the deterministic market-loading diagnosis and only the
missing release quality gates across the isolated `fyp` and `gestfyp`
worktrees, while leaving CORE-003 formally blocked and unimplemented.

**Architecture:** Preserve the existing market architecture. Treat diagnostics
and catalog gap reports as evidence artifacts; make narrow workflow-only
changes for missing CI gates. A single pinned secret scanner policy is applied
consistently in both repositories.

**Tech stack:** Flutter 3.44.1, Dart 3.12.1, GitHub Actions, Node functions,
Firebase emulator rules tests, pinned secret-scanning CLI/action.

### Task 1: Establish exact isolated baselines

**Acceptance criteria:**

- [x] `fyp` worktree is at `fbccad08e6a2eaf5786211096798e6185e3f7014`.
- [x] `gestfyp` worktree is at `720deb51bebc83c2adea84ccdc3346264257ef81`.
- [x] Both worktrees are on dedicated branches and baseline suites pass.

**Verify:** `git rev-parse HEAD`, `git branch --show-current`, format, analyze,
and complete Flutter tests in each worktree.

### Task 2: Complete B02 diagnosis without crossing CORE-003

**Files:** Market BLoC/service tests and the batch evidence report only when
needed. Production files are changed only if a local deterministic fix is
proven in scope.

**Acceptance criteria:**

- [x] Record trigger, call path, pending state, and confirmed failure mechanism;
  keep the production root cause formally blocked pending tracing.
- [x] Reproduce the non-terminal state with a controlled unresolved future.
- [x] Cover existing terminal success, empty, error, and relevant network-error
  paths with focused tests.
- [x] Leave B02-FIX blocked because the production phase is not isolated and a
  timeout/recovery choice would require CORE-002/CORE-003 decisions.

**Verify:** Targeted market BLoC tests, followed by the full client suite.

### Task 3: Produce the CORE-003 blocker package

**Acceptance criteria:**

- [x] State `BLOCKED BY FYP-CORE-002` explicitly.
- [x] Identify missing tracing phases, benchmark devices/dataset/protocol, and
  undefined P50/P95 targets without inventing values.
- [x] Explain why full-catalog substring search and client-side filters/order
  prevent mechanical pagination.
- [x] List the decisions required for a future implementation.
- [x] Confirm no partial CORE-003 implementation or production-code change.

**Verify:** Diff review contains no timeout, retry, cache, pagination, index, or
market search architecture change.

### Task 4: Close catalog gap analyses and add only missing CI gates

**Files:** Both repositories' `.github/workflows/ci.yml`, optional scanner
configuration, and evidence reports.

**Acceptance criteria:**

- [x] `FYP-TEST-001` and `FYP-TEST-001B` map every catalog gate to current
  repository evidence.
- [x] Existing triggers, analyze, test, functions, rules, and builds are not
  duplicated.
- [x] Client format gate is scoped to owned Dart roots.
- [x] Backoffice beta web build runs in CI without deploy.
- [x] Both repositories scan current checkout and full history, fail on a fake
  secret, and pass a legitimate fixture.
- [x] Workflows remain fail-fast for failed required steps.

**Verify:** YAML parse, local gate commands, disposable scanner red/green tests,
and relevant full repository suites/builds.

### Task 5: Close SEC-007 through evidence

**Acceptance criteria:**

- [x] Confirm canonical client lacks `errori.txt` and ignores it.
- [x] Confirm backoffice release baseline does not track the empty ignored file.
- [x] Confirm no secret is present in the historical legacy diagnostic.
- [x] Do not change or remove the legacy archive.

**Verify:** `git ls-files`, `git check-ignore -v`, byte/line/hash inspection,
and prior legacy classification evidence.

### Task 6: Final non-regression and local commits

**Acceptance criteria:**

- [x] Run all relevant format/analyze/test/functions/rules/build/scan gates.
- [x] Review every diff against the stated exclusions.
- [x] Create neutral local Conventional Commits; do not push.
- [x] Report which task IDs are closed and which remain open.

**Verify:** clean status after commits, exact branch/HEAD evidence, and no remote
mutation.
