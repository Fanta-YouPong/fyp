# FantaYouPong — Phase B future-features foundation

## Context

This plan implements the Phase B foundation approved on 2026-07-29. It is
design and test infrastructure only. The current beta must remain unchanged.

Base commit: `a1451795cbd6bc96910fe41d67183acac7a55783`

Branch: `codex/future-features-foundation`

## User decisions already made

- Build an isolated, fake-only, default-deny foundation.
- Private leagues, head-to-head and editorial news are future capabilities.
- No user can reach these demos from the current app.
- No Firebase project, Firestore collection, Cloud Function or notification
  delivery is to be used.
- No route, navigation destination or production feature flag is to be added.
- No push, merge or deploy is authorized.
- Local atomic commits are authorized.

## Global constraints

- Everything executable lives below `lib/future_features/`.
- Production code outside `lib/future_features/` must remain byte-for-byte
  unchanged.
- Demo widgets are imported only by tests below `test/future_features/`.
- The fake feature gate denies every feature by default.
- There are no Firebase package imports below `lib/future_features/`.
- There are no route registrations, service locators or app bootstrap imports.
- Models are immutable and validate the decisions fixed in Phase A.
- UI uses the existing Material theme and remains usable at 320 px width and
  text scale 2.
- Tests are written first and observed failing for the missing behavior.
- Screenshots are deterministic Flutter test-rendered evidence, not app routes.

## Task 1: Document the future product and rollout contracts

**Goal:** Persist the approved product decisions, boundaries, rollout model,
data contracts and navigation recommendation.

**Files:**

- `docs/future-features/README.md`
- `docs/future-features/product-decisions.md`
- `docs/future-features/rollout-strategy.md`
- `docs/future-features/data-contracts.md`
- `docs/future-features/navigation.md`

**Acceptance criteria:**

- Documents distinguish approved foundation from unimplemented product.
- League membership, invites, standings and lifecycle are specified.
- Head-to-head consumes authoritative giornata scores and never recalculates.
- News draft/review/schedule/publish/archive lifecycle is specified.
- Rollout precedence starts with kill switch and ends with deterministic
  percentage rollout.
- Rollback signals, metrics, ownership and decision log are included.

**Verify:** Human review against this plan; prose is not source-grep tested.

## Task 2: Add default-deny feature-management contracts

**Goal:** Create a pure-Dart gate whose observable behavior is deny-by-default,
with typed decisions and fake policies for tests and demos.

**Files:**

- `lib/future_features/feature_management/domain/feature_key.dart`
- `lib/future_features/feature_management/domain/feature_stage.dart`
- `lib/future_features/feature_management/domain/feature_context.dart`
- `lib/future_features/feature_management/domain/feature_decision.dart`
- `lib/future_features/feature_management/domain/feature_policy.dart`
- `lib/future_features/feature_management/domain/feature_gate.dart`
- `lib/future_features/feature_management/fakes/fake_feature_gate.dart`
- `test/future_features/feature_management/feature_gate_test.dart`

**Acceptance criteria:**

- Default policy denies every future feature with a stable reason.
- Kill switch takes precedence over every other rule.
- Allow-list and deterministic percentage policies can be modeled in memory.
- No network, persistence, Firebase or global singleton is involved.

**Verify:** `flutter test --no-pub test/future_features/feature_management`

## Task 3: Add immutable league and head-to-head contracts with fixtures

**Goal:** Model private leagues and league-scoped head-to-head without providing
join, invite, scheduling or scoring operations.

**Files:**

- `lib/future_features/leagues/domain/league.dart`
- `lib/future_features/leagues/domain/league_member.dart`
- `lib/future_features/leagues/contracts/league_contract.dart`
- `lib/future_features/leagues/fakes/fake_leagues.dart`
- `lib/future_features/head_to_head/domain/head_to_head_match.dart`
- `lib/future_features/head_to_head/domain/head_to_head_standing.dart`
- `lib/future_features/head_to_head/contracts/head_to_head_contract.dart`
- `lib/future_features/head_to_head/fakes/fake_head_to_head.dart`
- `test/future_features/leagues/league_contract_test.dart`
- `test/future_features/head_to_head/head_to_head_contract_test.dart`

**Acceptance criteria:**

- Membership roles and lifecycle states are explicit.
- League limits and invite defaults match the approved Phase A decisions.
- Match scores carry `sourceExecutionId` and an explicit office-score marker.
- A draw produces equal match points; no fantasy score is recalculated.
- Fixtures are deterministic and contain no real user data.

**Verify:** `flutter test --no-pub test/future_features/leagues test/future_features/head_to_head`

## Task 4: Add editorial-news contracts and fake fixtures

**Goal:** Model the private editorial lifecycle and sanitized public projection,
without external imports, storage uploads or push delivery.

**Files:**

- `lib/future_features/news/domain/editorial_article.dart`
- `lib/future_features/news/domain/public_news_article.dart`
- `lib/future_features/news/contracts/news_contract.dart`
- `lib/future_features/news/fakes/fake_news.dart`
- `test/future_features/news/news_contract_test.dart`

**Acceptance criteria:**

- Editorial and public models are separate.
- Lifecycle supports draft, review, scheduled, published and archived.
- Public projection exposes only approved fields.
- Push intent is optional metadata and never sends anything.

**Verify:** `flutter test --no-pub test/future_features/news`

## Task 5: Add unreachable demo widgets and rendered evidence

**Goal:** Build reusable, fake-data-only visual previews for league, match,
news and rollout state, reachable only from tests.

**Files:**

- `lib/future_features/shared/presentation/future_feature_badges.dart`
- `lib/future_features/shared/presentation/user_identity_tile.dart`
- `lib/future_features/shared/presentation/season_header.dart`
- `lib/future_features/shared/presentation/activity_timeline.dart`
- `lib/future_features/shared/presentation/score_comparison.dart`
- `lib/future_features/leagues/presentation/demo/league_demo_card.dart`
- `lib/future_features/head_to_head/presentation/demo/head_to_head_demo_card.dart`
- `lib/future_features/news/presentation/demo/news_demo_card.dart`
- `lib/future_features/feature_management/presentation/demo/rollout_demo_card.dart`
- `lib/future_features/demo/future_features_gallery.dart`
- `test/future_features/demo/future_features_gallery_test.dart`
- `tool/future_features_preview.dart`
- `docs/future-features/screenshots/future-features-gallery.png`
- `docs/future-features/screenshots/future-features-gallery-continued.png`

**Acceptance criteria:**

- Demos visibly state that they are isolated previews.
- Buttons have no production side effects.
- Gallery renders at 320 px without overflow and with text scale 2.
- Screenshot is produced from the isolated Flutter web preview.

**Verify:** `flutter test --no-pub test/future_features/demo`

## Task 6: Prove isolation from the beta

**Goal:** Add a structural test that fails if future code is wired into the app
or imports Firebase.

**Files:**

- `test/future_features/isolation/future_features_isolation_test.dart`

**Acceptance criteria:**

- Production Dart files outside `lib/future_features/` do not import it.
- Future Dart files do not import Firebase packages.
- Current router/navigation files contain no future route.
- The gate remains default-deny.

**Verify:** `flutter test --no-pub test/future_features/isolation`

## Final verification

```text
dart format --output=none --set-exit-if-changed lib/future_features test/future_features
flutter analyze --no-pub
flutter test --no-pub
git diff --check
```
