# Navigation recommendation

## Information architecture

Do not add a sixth bottom-navigation destination.

1. During private testing, expose Community only through a gated Home card.
2. Community becomes a root-level page containing leagues and competitions.
3. News appears as a compact Home module and opens a dedicated chronological
   archive.
4. Consider grouping Community under Classifica only after evidence shows that
   users interpret leagues primarily as ranking rather than membership.

The current beta has no card, route or destination for these concepts.

## Future screens

- Community overview: memberships, pending invitations and empty state.
- League detail: season header, role badge, members, standings and activity.
- Competition detail: schedule, current round, standings and match history.
- Match detail: authoritative score comparison and provenance.
- News archive/article: category, publication metadata and share action.

## Reusable components

Prefer existing cards, status banners, empty/error states, section headers,
avatars, responsive width and confirmation patterns. New primitives should be
limited to user identity, feature/role/match badges, season header, activity
timeline and score comparison.

All future screens require narrow-width and text-scale-2 tests, semantic labels,
keyboard/focus behavior and explicit loading/empty/error/offline states before
route approval.

