# Proposed data contracts

No collection in this document has been created.

## Private league aggregate

`leagues/{leagueId}` contains stable identity, owner, state, visibility,
capacity and current seasonal edition. It never embeds a mutable member list.

Authoritative subcollections:

- `members/{uid}`: role, participation state, joined/left timestamps and actor.
- `invites/{inviteId}`: code hash, expiry, remaining uses, creator and state.
- `joinRequests/{uid}`: request state, timestamps and deciding actor.
- `events/{eventId}`: immutable, server-written audit events.

Derived projections:

- `standings/{uid}`: seasonal totals and source execution/version.
- `users/{uid}/leagueMemberships/{leagueId}`: navigation projection only.

Membership changes are callable-only transactions. Rules permit member reads
only to eligible league users and deny direct authoritative writes.

## Head-to-head

Nested below a league:

- `competitions/{competitionId}`: season, format, scoring-points version, state.
- `rounds/{roundId}`: immutable schedule version and giornata mapping.
- `matches/{matchId}`: participants, byes, fantasy scores, match points,
  office-score markers and `sourceExecutionId`.
- `standings/{uid}`: derived wins/draws/losses and match points.

The input is the published global score projection. Idempotency keys combine
league, competition, round, match and score execution. Recalculation creates a
new result version and audit event; it never silently mutates provenance.

## Editorial news

- `editorialArticles/{articleId}`: private workflow, author/reviewer, structured
  blocks, internal notes and scheduling intent.
- `editorialArticles/{articleId}/revisions/{revisionId}`: immutable snapshots.
- `newsArticles/{articleId}`: sanitized public projection only.

Dynamic editorial images may later use a dedicated Cloud Storage path with
content-type, size, ownership and malware validation. Static application
assets remain bundled/hosted.

## Version and deletion rules

Every aggregate carries `schemaVersion`; scoring-dependent records also carry
`ruleSetVersion`, `seasonId` and source `executionId`. User deletion removes or
pseudonymizes personal projections without erasing league audit integrity.
Derived records are rebuildable; authoritative records require explicit
retention and recovery procedures.

