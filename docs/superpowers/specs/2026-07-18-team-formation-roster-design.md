# Team formation and roster design

Date: 2026-07-18
Branch: `beta-prep`

## Goal

Replace the current mixed `Pagelle | Rosa` experience with one stable Team
shell whose primary sections are `Formazione | Rosa`. The shell must make the
saved lineup easy to inspect, keep the complete roster always reachable, and
integrate historical matchday report cards inside Formation.

## Navigation and initial state

The `Formazione | Rosa` segmented bar is always visible in normal Team views,
including loading, empty and error states. It is hidden only while the user is
inside the full-screen lineup composer.

The initial section is selected once after lineup data is loaded:

- saved lineup exists: open `Formazione`;
- no saved lineup exists: open `Rosa`;
- Home opens Team with a matchday ID: open `Formazione` and select that
  calculated matchday.

After initial selection, Firestore updates do not move the user between
sections automatically.

## Formation section

The current-lineup view contains only starters and bench players. Reserves do
not appear in its summary.

- When lineup editing is open, show `Modifica formazione` for an existing
  lineup and `Inserisci formazione` for an empty lineup.
- When lineup editing is closed, omit those actions entirely. Do not show a
  lock badge or technical blocking message.
- An existing lineup remains the initial Team view even when editing is closed.
- With no lineup and a closed window, Team initially shows the complete roster.
  If the user manually selects Formation, show only the empty state without an
  insertion action.

A dropdown inside Formation selects:

- `Formazione corrente` (default when entering Team normally);
- every calculated matchday in descending order.

Historical matchdays show report cards for the snapshotted starters and bench
only. The current lineup remains the normal default even when historical data
exists. The Home `Ultima giornata` card deep-links to the most recent report
card; Top Players navigation does not change.

## Roster section

The roster section contains search by player name, category filter and gender
filter. Default ordering is ascending rank. No user-facing fascia data appears.

The `Tutte` view groups the complete roster by category. Each compact row/card
shows:

- avatar;
- complete player name;
- gender;
- price;
- live average, colored using the existing score scale, or neutral `S.V.`.

A single-category view uses a larger avatar and also shows rank and age. Player
names may wrap and must never be truncated with ellipsis. An empty filtered
result keeps filters and section navigation visible.

## Player details

Tapping a player from Roster, current Formation or historical report cards
opens the same scrollable modal bottom sheet. It shows all meaningful current
user data:

- avatar and complete name;
- gender and category;
- rank and price;
- age and date of birth;
- live average or `S.V.`;
- appearances with a vote.

It never shows fascia, fascia order, document IDs, internal flags or the legacy
static average when a live average is available. Missing avatars use the
existing fallback.

The last-five real matches W/D/L bar is explicitly deferred. It will require an
automatic external data source and a stable player mapping. This implementation
adds no placeholder, temporary Firestore field, scraper or backend change.

## Architecture

`TeamPage` becomes a light state-driven shell. Focused components own the two
sections and the reusable player sheet:

- a Formation section coordinates current lineup and historical matchday
  selection;
- a Roster section owns grouping, filters, search and rank sorting;
- a Player detail sheet renders one consistent public-data presentation.

Existing BLoC, lineup service, scores repository, matchday snapshots and
server-authoritative save/deadline behavior are reused. The Home route carries
an optional matchday ID rather than duplicating report-card loading.

No Firebase schema, rule, Function, deployment or remote data mutation is
required for this feature.

## States and errors

- Initial loading keeps the section bar visible and disables actions.
- Load failures use user-facing copy and a retry action; Firebase details are
  not shown.
- A missing live average is `S.V.` with neutral styling.
- A missing/incomplete matchday report shows an honest empty state and invents
  no scores.
- Cached Firestore data may remain readable offline; writes retain existing
  server validation and network error handling.

## Test strategy

Implementation is test-first. Automated coverage must prove:

- initial section selection for saved/absent lineup and Home matchday link;
- persistent section bar in normal loading/empty/error states;
- CTA presence only while editing is open;
- current/historical dropdown selection and starter/bench-only content;
- name, category and gender filtering plus ascending-rank ordering;
- grouped all-category and enlarged single-category layouts;
- complete names at narrow widths and enlarged text;
- common player details from Roster, Formation and report cards;
- absence of every user-facing fascia reference in the new Team flow;
- no regressions in lineup saving, deadline transitions and historical
  snapshots.

Manual Android verification covers section defaults, filtering, long names,
keyboard/scroll behavior, detail-sheet accessibility and the Home deep link.

## Commit boundaries

Implementation is divided into independently testable commits:

1. State-driven Team shell and Formation current/history navigation.
2. Complete roster browsing, filters and responsive layouts.
3. Reusable player detail sheet across all Team player presentations.
4. Home latest-matchday deep link and final regression coverage.

No push, Firebase deploy or merge to `main` is part of this work.
