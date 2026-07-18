# Team Formation and Roster Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers-extended-cc:subagent-driven-development (recommended) or superpowers-extended-cc:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build an always-available `Formazione | Rosa` Team shell with current and historical lineups, responsive roster browsing, reusable player details, and a Home deep link to the latest report card.

**Architecture:** Keep the existing `LineupBloc` and full-screen composition flow intact, but place them behind a state-driven Team shell. Add focused widgets for section navigation, roster presentation and player details; reuse score snapshots for historical report cards and carry an optional matchday ID through the existing `/team` route.

**Tech Stack:** Flutter, Dart, flutter_bloc, go_router, Firebase Auth/Firestore, flutter_test.

**User decisions (already made):** `Formazione | Rosa` is always visible outside the composer; saved lineup opens Formation even when locked; absent lineup opens Roster; edit/insert actions disappear when closed without a lock message; current lineup is the normal Formation default; a dropdown selects historical report cards; roster filters are name/category/gender with ascending rank; player names are never ellipsized; a common bottom sheet opens from roster/current/history; W/D/L is deferred and not implemented; only Home `Ultima giornata` deep-links to the latest report card.

---

### Task 1: Build the Team shell and Formation history

**Goal:** Replace `Pagelle | Rosa` with an always-visible `Formazione | Rosa` shell that selects its initial section from lineup existence and integrates current/history selection.

**Files:**
- Create: `lib/features/team/widgets/team_section_switch.dart`
- Create: `lib/features/team/widgets/formation_content_selector.dart`
- Modify: `lib/features/team/team_page.dart`
- Modify: `lib/features/team/pagelle_squadra_view.dart`
- Modify: `lib/features/team/widgets/lineup_summary_view.dart`
- Create: `test/team_page_shell_test.dart`
- Modify: `test/lineup_lock_badge_test.dart`

**Acceptance Criteria:**
- [ ] `Formazione | Rosa` remains visible during normal loading, empty and error states and is hidden only in the existing full-screen composition/modification flow.
- [ ] A saved lineup selects Formation once; no saved lineup selects Roster once; later stream emissions do not move the selected section.
- [ ] Current Formation renders starters and bench only, never reserves.
- [ ] Existing lineup shows `Modifica formazione` only while the lineup window is open; closed state shows neither action nor lock badge/message.
- [ ] Empty Formation shows `Inserisci formazione` only while open; closed state is an actionless empty view.
- [ ] Formation dropdown defaults to `Formazione corrente` and lists calculated matchdays newest first.
- [ ] Selecting a matchday renders its snapshotted starters and bench report cards without a second competing selector.

**Verify:** `flutter test test/team_page_shell_test.dart test/lineup_lock_badge_test.dart test/lineup_bloc_test.dart test/finestra_builder_test.dart` → all tests pass.

**Steps:**

- [ ] **Step 1: Write failing shell and summary tests**

Create a widget harness with explicit `LineupActive`, `FinestraSchieramento` and calculated-day fixtures. Tests must assert keys rather than implementation types:

```dart
expect(find.byKey(const ValueKey('team-section-switch')), findsOneWidget);
expect(find.byKey(const ValueKey('team-section-formation')), findsOneWidget);
expect(find.byKey(const ValueKey('team-section-roster')), findsOneWidget);
expect(find.byKey(const ValueKey('lineup-reserves-section')), findsNothing);
expect(find.byKey(const ValueKey('lineup-edit')), open ? findsOneWidget : findsNothing);
```

Add a pure initial-selection test around the intended API:

```dart
expect(initialTeamSection(hasSavedLineup: true), TeamSection.formation);
expect(initialTeamSection(hasSavedLineup: false), TeamSection.roster);
```

- [ ] **Step 2: Verify RED**

Run the Task 1 Verify command. Expect compilation failures for `TeamSection`, `initialTeamSection`, section keys and selector widgets, plus the existing lock-badge expectation that conflicts with the new closed summary.

- [ ] **Step 3: Add the stable section switch and selector contracts**

Implement these public, testable APIs:

```dart
enum TeamSection { formation, roster }

TeamSection initialTeamSection({required bool hasSavedLineup}) =>
    hasSavedLineup ? TeamSection.formation : TeamSection.roster;

class TeamSectionSwitch extends StatelessWidget {
  const TeamSectionSwitch({
    super.key,
    required this.selected,
    required this.onSelected,
  });
  final TeamSection selected;
  final ValueChanged<TeamSection> onSelected;
}

sealed class FormationContent {
  const FormationContent();
}
class CurrentFormationContent extends FormationContent { const CurrentFormationContent(); }
class MatchdayFormationContent extends FormationContent {
  const MatchdayFormationContent(this.gid);
  final String gid;
}
```

`FormationContentSelector` exposes `Formazione corrente` and calculated days in descending order through a `DropdownButton` with key `formation-content-selector`.

- [ ] **Step 4: Rebuild TeamPage as a state-driven shell**

Keep one `LineupBloc` alive above both sections. Decide `_selectedSection` only after the first `LineupActive` by checking whether starters or bench are non-empty. Keep the switch outside the section body. When the existing editor mode is active, render its current AppBar/TabBar/body without the section switch; otherwise render the shared Team AppBar, switch, and selected body.

Use `ScoresRepository.giornateCalcolate()` once and pass the selected gid into `PagelleSquadraView` through a new controlled API:

```dart
PagelleSquadraView(
  uid: uid,
  giornate: giornate,
  selectedGid: selectedGid,
  showSelector: false,
)
```

- [ ] **Step 5: Make the current summary truthful**

Remove the reserves section from `LineupSummaryView`. When `onModifica == null`, render no `LineupLockBadge`. For an empty draft render `Nessuna formazione inserita`; accept an optional `onInserisci` and display the keyed insertion CTA only when non-null.

- [ ] **Step 6: Verify GREEN and commit**

Format only Task 1 files, run the Verify command and `flutter analyze`. Commit with `feat(team): add formation and roster shell`.

### Task 2: Add complete roster browsing and filters

**Goal:** Render the complete roster in grouped and category-specific responsive views with name/category/gender filtering and ascending-rank ordering.

**Files:**
- Create: `lib/features/team/team_roster_section.dart`
- Create: `lib/features/team/models/roster_filter.dart`
- Modify: `lib/features/team/team_page.dart`
- Create: `test/team_roster_section_test.dart`

**Acceptance Criteria:**
- [ ] Search accepts the full player name and combines with category and gender filters.
- [ ] Results are always sorted by ascending rank, then name for equal ranks.
- [ ] `Tutte` groups players under category headers and shows avatar, complete name, gender, price and colored live average/neutral `S.V.`.
- [ ] A selected category uses larger avatars and additionally shows rank and age.
- [ ] No player name uses ellipsis at 320 px or text scale 2; content scrolls without overflow.
- [ ] Empty filtered results retain filters and the Team section switch.
- [ ] No fascia label/value appears anywhere in the roster section.

**Verify:** `flutter test test/team_roster_section_test.dart test/team_page_shell_test.dart` → all tests pass.

**Steps:**

- [ ] **Step 1: Write failing pure filter and widget tests**

Define fixture players with equal/different ranks, genders, categories, long names and null media. Assert the intended pure API:

```dart
final result = filterRoster(players, const RosterFilter(
  query: 'rossi', category: 2, gender: 'F'));
expect(result.map((p) => p.rank), orderedEquals([1, 4]));
```

Pump widths of 320 px and `TextScaler.linear(2)`, then assert `tester.takeException()` is null and the full long name is present.

- [ ] **Step 2: Verify RED**

Run the Task 2 Verify command. Expect missing `RosterFilter`, `filterRoster` and `TeamRosterSection` failures.

- [ ] **Step 3: Implement immutable filter logic**

```dart
class RosterFilter {
  const RosterFilter({this.query = '', this.category, this.gender});
  final String query;
  final int? category;
  final String? gender;
}

List<PlayerModel> filterRoster(List<PlayerModel> source, RosterFilter filter) {
  final query = filter.query.trim().toLowerCase();
  final out = source.where((p) =>
    (query.isEmpty || p.nome.toLowerCase().contains(query)) &&
    (filter.category == null || p.categoria == filter.category) &&
    (filter.gender == null || p.sesso == filter.gender)).toList();
  out.sort((a, b) => a.rank != b.rank
      ? a.rank.compareTo(b.rank)
      : a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));
  return out;
}
```

- [ ] **Step 4: Build the responsive roster section**

`TeamRosterSection` receives `players` and optional `onPlayerTap`. Use a search field plus category and gender controls. `Tutte` is a vertical list of category sections, not nested horizontal cards with clipped names. Category-specific cards use an avatar radius at least 32 and show `Rank`, formatted age, price, gender and average. Use `scoreColor(player.media)` and literal `S.V.` for null.

- [ ] **Step 5: Connect the shell and verify GREEN**

Render `TeamRosterSection(players: state.draft.roster)` for `TeamSection.roster`. Format Task 2 files, run Verify and `flutter analyze`, then commit `feat(team): add filtered complete roster`.

### Task 3: Add reusable player details across Team views

**Goal:** Open one accessible, scrollable player-detail bottom sheet from Roster, current Formation and historical report cards without exposing fascia or internal fields.

**Files:**
- Create: `lib/features/team/widgets/player_detail_sheet.dart`
- Modify: `lib/features/team/widgets/player_row.dart`
- Modify: `lib/features/team/widgets/lineup_summary_view.dart`
- Modify: `lib/features/team/team_roster_section.dart`
- Modify: `lib/features/team/pagelle_squadra_view.dart`
- Modify: `lib/features/scores/widgets/pagella_widgets.dart`
- Create: `test/player_detail_sheet_test.dart`
- Modify: `test/pagella_widgets_test.dart`
- Modify: `test/team_roster_section_test.dart`

**Acceptance Criteria:**
- [ ] Tapping a player in all three Team contexts opens the same modal sheet.
- [ ] Sheet shows complete name, avatar fallback, gender, category, rank, price, age/date of birth, live average or `S.V.`, and appearances with a vote.
- [ ] Sheet is scrollable at 320 px and text scale 2 without overflow or clipped name.
- [ ] Sheet contains no fascia, fascia order, document ID, `isActive`, W/D/L placeholder or external-data call.
- [ ] Existing row actions and pagella breakdown taps keep working without competing gestures.

**Verify:** `flutter test test/player_detail_sheet_test.dart test/team_roster_section_test.dart test/pagella_widgets_test.dart test/team_page_shell_test.dart` → all tests pass.

**Steps:**

- [ ] **Step 1: Write failing detail and entry-point tests**

Pump `showPlayerDetailSheet(context, player)` and assert semantic labels/visible values, full long name, `S.V.`, and absence of `Fascia`, `W`, `D`, `L` history labels. Add tap tests keyed by player ID in roster, lineup summary and pagella cards.

- [ ] **Step 2: Verify RED**

Run Task 3 Verify. Expect missing sheet API and missing tap callbacks.

- [ ] **Step 3: Implement the sheet API**

```dart
Future<void> showPlayerDetailSheet(
  BuildContext context,
  PlayerModel player,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => PlayerDetailSheet(player: player),
);
```

Use `DraggableScrollableSheet`/`SingleChildScrollView`, `MediaQuery` insets and wrapped text. Derive age from `dataNascita` with a pure `playerAge(DateTime birth, DateTime now)` helper and format the full date in Italian numeric form.

- [ ] **Step 4: Wire all three contexts without breaking gestures**

Pass `onPlayerTap` down rather than importing navigation into data widgets. `PlayerRow.onTap` opens details only in read-only summaries. Add an optional detail callback to pagella cards while leaving their existing breakdown affordance independently tappable.

- [ ] **Step 5: Verify GREEN and commit**

Format Task 3 files, run Verify and `flutter analyze`, then commit `feat(team): add player detail sheet`.

### Task 4: Deep-link Home to the latest Team report card

**Goal:** Make only the Home `Ultima giornata` card open Team Formation with its exact latest calculated matchday selected, then complete regression and Android-ready verification.

**Files:**
- Modify: `lib/core/router/app_router.dart`
- Modify: `lib/features/home/widgets/last_matchday_card.dart`
- Modify: `lib/features/team/team_page.dart`
- Create: `test/last_matchday_card_test.dart`
- Modify: `test/team_page_shell_test.dart`

**Acceptance Criteria:**
- [ ] `/team?giornata=<gid>` constructs TeamPage with that gid as the initial historical selection.
- [ ] `Ultima giornata` navigates to the gid from the score already displayed, not a second independently queried day.
- [ ] Normal bottom-navigation entry `/team` still defaults to current Formation when saved and Roster when absent.
- [ ] Top Players navigation is unchanged.
- [ ] Invalid/non-calculated gids fall back to `Formazione corrente` without an error or stale historical view.
- [ ] Full Flutter suite and static analysis pass with a clean working tree.

**Verify:** `flutter test test/last_matchday_card_test.dart test/team_page_shell_test.dart && flutter test && flutter analyze` → all tests pass and analysis reports no issues.

**Steps:**

- [ ] **Step 1: Write failing route and card tests**

Inject a navigation callback into `LastMatchdayCard` for widget isolation and assert it receives `score.giornataId`. Test Team initialization with a valid and invalid `initialGiornataId`.

```dart
LastMatchdayCard(uid: 'u1', onOpenMatchday: opened.add);
expect(opened, ['g03']);
```

- [ ] **Step 2: Verify RED**

Run the two targeted tests. Expect constructor/route failures for the missing gid contract.

- [ ] **Step 3: Carry the gid through router and Home**

Parse `state.uri.queryParameters['giornata']` in `/team` and pass it to `TeamPage(initialGiornataId: gid)`. In production, navigate with:

```dart
context.go('/team?giornata=${Uri.encodeQueryComponent(score.giornataId)}');
```

Inside TeamPage, validate the ID against loaded calculated days before setting `MatchdayFormationContent`; otherwise keep current content.

- [ ] **Step 4: Run final regression and commit**

Run targeted tests, full `flutter test`, `flutter analyze`, `git diff --check` and `git status --short`. Commit exact Task 4 files with `feat(team): link home to latest report card`. Do not deploy, push or merge.
