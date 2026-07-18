# Market notice and lineup window design

Date: 2026-07-18
Branch: `beta-prep`

## Scope

This change addresses two Android beta findings without unrelated UI or backend
refactoring:

1. The closed-market dialog must appear only once per account.
2. The lineup UI must not allow editing when the target matchday is scheduled
   but not open, and server rejections must use user-facing language.

## Closed-market notice

The consultation page keeps its compact, always-visible read-only reminder.
The blocking informational dialog loses the `Non mostrarlo piu` checkbox and is
shown only once per authenticated account.

The account document stores `marketClosedNoticeSeenAt` using a server timestamp.
A Firestore transaction claims the notice before it is displayed. This makes
the decision persistent across restarts and devices and prevents two clients
from normally showing it for the same account. A Firestore failure must not
block access to the read-only market.

The market page receives the authenticated user ID through its existing state
flow. Persistence is isolated behind a small service so widget behavior can be
tested without a live Firebase instance.

Acceptance criteria:

- The dialog contains no checkbox or `Non mostrarlo piu` control.
- The first eligible visit for an account displays the dialog.
- Later visits for the same account, including after an app restart, do not.
- A different account remains eligible for its own first display.
- Failure to read or update the flag never prevents consultation of the list.
- The compact read-only market reminder remains visible.

## Lineup availability and errors

The Flutter lineup-window calculation mirrors the authoritative backend
conditions relevant to the client: the earliest non-calculated target matchday
is editable only while its state is `aperta` and its deadline has not passed.
The stored `deadline` is preferred; the existing fifteen-minute calculation is
used only as a compatibility fallback when the field is missing.

For a `programmata` target, the team page is read-only and presents:

> Le formazioni non sono ancora aperte. Potrai schierare la tua squadra quando
> verra aperta la prossima giornata.

No edit or save action is offered in that state. Other closed states keep the
existing locked-lineup treatment. If state changes after the page was rendered,
the callable remains authoritative; its technical closed-window rejection is
mapped to the same user-facing message while preserving the current draft.

Acceptance criteria:

- A scheduled target matchday prevents editing before the user composes a draft.
- The UI contains no terms such as `target` or internal status values.
- An open target before its deadline remains editable.
- An open target at or after its deadline is locked.
- A stale-page server rejection is translated to user-facing copy.
- A rejected save preserves the current draft.
- The no-calendar fail-open behavior remains unchanged.

## Test strategy

Development follows red-green-refactor:

- Widget/service tests cover first and subsequent market-notice claims, removal
  of the checkbox, and non-blocking persistence errors.
- Pure model and widget tests cover scheduled, open, deadline-expired and empty
  calendar lineup windows and their displayed copy/actions.
- Service/BLoC tests cover translation of the backend rejection and draft
  preservation.
- Targeted tests run first, followed by the full Flutter test suite and static
  analysis before completion.

## Commits

Implementation is split into two commits after this specification:

1. Closed-market notice persistence and UI.
2. Lineup availability alignment and user-facing error handling.

No Firebase deploy, push, or merge to `main` is part of this work.
