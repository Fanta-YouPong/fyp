# Product decisions

These decisions define the first future implementation cycle. They are not
evidence that the features have shipped.

## Private leagues

- A user may belong to multiple private leagues while the general leaderboard
  remains available.
- The initial capacity is 20 members, configurable only by an authoritative
  server policy.
- Invites expire after seven days and use a stored hash, never a plaintext
  reusable code.
- Join approval is configurable per league and defaults to required.
- A league has a permanent identity and seasonal editions identified by
  `seasonId`; rule changes are pinned by `ruleSetVersion`.
- Owner transfer is required before the owner can leave. Archive is preferable
  to destructive deletion.
- Roles are owner, admin and member. Participation states are active, left,
  removed and banned; role and state are independent.
- The v1 fantasy roster, lineup and market remain global. League standings
  consume the general authoritative seasonal total.

## Head-to-head

- Head-to-head exists inside a private league in v1.
- Scheduling is deterministic round-robin with explicit byes and a frozen,
  versioned schedule.
- A match spans one giornata and uses the already published fantasy scores.
- It never runs the scoring engine again. Every result records the source
  `executionId`.
- Win/draw/loss points are 3/1/0.
- Missing formation uses the authoritative 44 office score and is explicitly
  marked in the match projection.
- Late joiners do not enter an already frozen schedule. Manual challenges are
  deferred until after beta evidence.

## Editorial news

- The first workflow is authored in gestfyp; no external news import exists.
- Editorial and public article records are separate.
- Lifecycle: draft → review → scheduled → published → archived.
- Categories initially cover FantaYouPong and table tennis.
- Push is a separate, optional publication intent requiring a later confirmed
  delivery operation.
- The first cycle has chronological reading, share links and cached published
  text/images, but no comments, reactions or social moderation surface.
- Home may show a compact module; the full archive remains a dedicated page.

## Open decisions for the implementation phase

- Exact seasonal migration policy for historical global scores.
- Legal/privacy copy for member discovery and article analytics.
- League ownership recovery when the only owner account is banned or deleted.
- Tie-breakers after head-to-head match points.
- Editorial role claims and final approver separation of duties.

