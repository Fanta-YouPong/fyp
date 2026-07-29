# Future features foundation

Status: **isolated design scaffold — not part of the beta**

This directory and `lib/future_features/` preserve the approved direction for
private leagues, head-to-head competitions, editorial news and gradual feature
delivery. The implementation is deliberately limited to immutable contracts,
fake fixtures, demo widgets and tests.

## Safety boundary

- No production route imports `lib/future_features/`.
- No demo talks to Firebase, HTTP, local persistence or notifications.
- The fake gate returns `foundation-default-deny` unless a test constructs an
  explicit in-memory policy.
- No current user flow, navigation item or beta behavior changes.
- The screenshots are produced by the Flutter test renderer.

## What exists

- Typed feature policies and deterministic evaluation semantics.
- Domain contracts and fake fixtures for leagues, head-to-head and news.
- Reusable visual components in an unreachable gallery.
- Structural tests that fail on accidental production wiring or Firebase
  imports.

## What does not exist

League creation, invitations, membership changes, scheduling, score ingestion,
article editing, publication, push delivery, analytics, persistence, security
rules and production feature flags are intentionally absent.

A later phase must review the decision log, implement authoritative backend
boundaries, add emulator security tests and receive separate rollout approval.

