# Mappa dell'applicazione — fyp

Base: commit `457ca2c`. 65 file Dart, ~7.600 righe.

## Entry point e bootstrap

- [lib/main.dart](../../lib/main.dart) — init Firebase (+ emulatori via
  `--dart-define=USE_FIREBASE_EMULATORS=true`), crea `AuthNotifier`, `AuthService`,
  `GoRouter`; tema minimale: `ColorScheme.fromSeed(#1D4ED8)`, light only,
  `scaffoldBackgroundColor #F8FAFC`.

## Routing e navigazione

`createRouter()` in [app_router.dart](../../lib/core/router/app_router.dart):

| Rotta | Pagina | Note |
| --- | --- | --- |
| `/splash` | spinner full-screen | mostrato finché auth non inizializzata |
| `/login` `/register` `/forgot-password` | auth | fuori dalla shell |
| `/onboarding` | OnboardingPage | forzata da redirect se `needsOnboarding` |
| `/home` | HomeDashboard | shell branch 0 |
| `/team` | TeamPage | shell branch 1 (Formazione + Squadra) |
| `/market` | MarketPage (con MarketBloc) | shell branch 2 |
| `/leaderboard` | LeaderboardPage | shell branch 3 |
| `/profile` | ProfilePage | shell branch 4 |

Shell: [scaffold_with_nav_bar.dart](../../lib/core/router/scaffold_with_nav_bar.dart) —
`StatefulShellRoute.indexedStack` + `BottomNavigationBar` fissa a 5 voci
(identica su mobile e desktop). Back: da tab ≠ Home → Home; da Home → dialog di uscita.

Rotte "fuori router" (push imperativi con `MaterialPageRoute`, URL non aggiornato):
- `LineupSelectorPage` (fullscreenDialog, da TeamPage)
- `MarketPlayersPage` (da MarketPage, rootNavigator)
- `MarketRegulationPage` (fullscreenDialog, post-conferma roster)
- `LastMatchdayPage` (da LastMatchdayCard, rootNavigator)
- `UserDetailSheet` (showModalBottomSheet, rootNavigator)

Guardia: `resolveRedirect()` pura e testata (router_redirect_test.dart).

## Feature: Team / Formazione (priorità 1)

- [team_page.dart](../../lib/features/team/team_page.dart) (698 righe, StatefulWidget con
  3 modalità: `composizione` (flusso guidato CTA), `modifica` (3 tab Titolari/Panchina/
  Disponibili), `riepilogo` (read-only, forzato a finestra chiusa).
- Widgets: `PlayerRow` (riga condivisa), `AddCta`, `LineupSelectorPage` (selettore
  full-screen a toggle con contatori), `LineupSummaryView` (riepilogo + header stato),
  `LineupLockBadge` (finestra chiusa), `swap_sheet` (scambio a reparto pieno).
- BLoC: `LineupBloc` — eventi Load/MoveToTitolari/MoveToPanchina/MoveToRiserve/
  Reorder/Save; stati `LineupLoading` / `LineupActive(draft, errorMessage, saveStatus)` /
  `LineupError`. Draft: `LineupDraft` (roster/titolari/panchina; riserve derivate).
- Servizio: `LineupService` — roster per id, lineup salvata (`users/{uid}/lineups/current`),
  salvataggio via callable `saveLineup` (server-authoritative, timeout 20s).
- Finestra schieramento: `FinestraBuilder` (stream calendario + tick 1min) →
  `finestraSchieramento()` (blocco a dataInizio−15min, fail-open).

## Feature: Market

- [market_page.dart](../../lib/features/market/market_page.dart) — wizard a 4 categorie
  (PageView non swipabile), progress bar, header budget, warning budget minimo
  (`minRequiredBudget`), bottoni Indietro/Conferma categoria/Conferma roster,
  PopScope con dialog bozza sporca. A stato completed → `TeamSummaryPage`.
- [market_players_page.dart](../../lib/features/market/market_players_page.dart) — pagina
  "Acquista": ricerca nome, pannello filtri collassabile (sesso, RangeSlider prezzo,
  4 sort chip), lista con card selezionate verdi/disabilitate in opacity, contatori in
  header blu. Filtri con stato locale (StatefulWidget), cache sottoinsieme categoria.
- [team_summary_page.dart](../../lib/features/market/team_summary_page.dart) — riepilogo
  roster a 5 tab (Tutte + 4 categorie), card compatte orizzontali / griglia, FAB
  "Modifica" visibile solo con mercato aperto (stream `config/market.isMercatoAperto`).
- [market_regulation_page.dart](../../lib/features/market/market_regulation_page.dart) —
  regole base post-conferma (3 tile), CTA verso `/team`.
- BLoC: `MarketBloc` — Load/Add/Remove/SaveDraft/ConfirmCategory/ConfirmMarket/Edit/
  Previous; `MarketState` (draft, allPlayers, currentCategoryIndex, status, isDirty,
  isEditMode, `minRequiredBudget` late-final). Salvataggi via callable `saveRoster`.
- `MarketService`: catalogo attivi (cache 5min), roster utente, stream mercato aperto,
  rosterCompletato.

## Feature: Home

- [home_dashboard.dart](../../lib/features/home/home_dashboard.dart) — stream profilo:
  saluto, banner mercato incompleto, card mercato, `IncompleteLineupCard` (CTA
  formazione, si nasconde da sola), Row `RankInfoCard`+card Punteggio,
  `NextMatchdayCard` (countdown + CTA schieramento), `LastMatchdayCard` (ultimo score,
  apre `LastMatchdayPage`), `TopPlayersSlider` (5 per rank, badge SV fisso).
- **`LastMatchdayPage` usa dati MOCK hard-coded** (lista nomi/voti finti) — unico mock
  rimasto in app.

## Feature: Leaderboard

- [leaderboard_page.dart](../../lib/features/leaderboard/leaderboard_page.dart) — top 50
  (`role == 'user'`, orderBy punteggioTotale), card con posizione (oro/argento/bronzo),
  badge "TU", riga sticky per utente fuori top 50 con rank da query count().
- [user_detail_sheet.dart](../../lib/features/leaderboard/user_detail_sheet.dart) —
  DraggableScrollableSheet: header squadra/mister/punti, sezioni Titolari/Panchina/
  Riserve con `_PlayerCard` + `_VoteBadge` (usa `scoreColor`, semanticsLabel).
  Riusa `LineupService` + `UserDetailBloc` (no logica duplicata).

## Feature: Profile

- [profile_page.dart](../../lib/features/profile/profile_page.dart) — avatar editabile
  (picker+cropper+upload Storage), sezioni Sicurezza (reset password) e Account
  (logout, elimina account con re-auth via dialog password).

## Feature: Auth + Onboarding

- `LoginPage` (logo, card form, CTA registrazione), `RegisterPage` (5 campi + avatar
  opzionale), `ForgotPasswordPage`, `OnboardingPage` (fondo blu, 3 regole, CTA
  "Inizia mercato"/"Fallo dopo" — scrive `hasSeenOnboarding` DIRETTAMENTE su Firestore).

## Core condiviso

- Tema: `AppColors` (electricBlue #1D4ED8, rubberRed, metallicGold, token voto),
  `scoreColor()`. NIENTE TextTheme/spacing/token centralizzati.
- Widget condivisi: solo `CustomTextField` e `FinestraBuilder`.
- Utils: `date_format_it` (countdown + scadenza it), `Validators.isValidEmail`.
- Modelli: `PlayerModel`, `UserModel` (+factory public senza email),
  `FantagiornataModel`, `FinestraSchieramento`, `GiornataScoreModel`+`ScoreDetail`,
  `PlayerVoteModel`, `LineupDraft`, `MarketDraft`.
- Servizi: `AuthService` (auth+profilo+storage), `MarketService`, `LineupService`,
  `LeaderboardService`, `SeasonService`, `players_query` (fetch per id),
  `PlayerAvatar` (URL avatar).

## Collezioni Firestore lette dal client

- `users/{uid}` (+ `lineups/current`, + `scores/{giornataId}`)
- `players` (attivi)
- `fantagiornate` (+ `votes/{playerId}` via modello, non ancora usato in UI)
- `config/market`

Scritture client dirette: SOLO `users/{uid}.hasSeenOnboarding` (onboarding),
`profileImageUrl` (via AuthService), account delete. Roster e formazione passano
dalle callable.

## Test esistenti (69)

`fantagiornata_model_test`, `lineup_bloc_test`, `lineup_draft_test`,
`market_draft_test`, `player_avatar_test`, `router_redirect_test`,
`schieramento_window_test`, `score_colors_test`, più `test/core`.
Nessun widget/golden test.

## Dipendenze tra sezioni

- Home dipende da: LineupService, LeaderboardService, FinestraBuilder, MarketService
  (indirettamente via user.rosterCompletato).
- Team dipende da: FinestraBuilder, LineupBloc/Service, profilo utente (roster).
- Leaderboard detail riusa LineupService e LineupDraft.
- Tutte le sezioni dipendono da AppColors/scoreColor per il linguaggio dei punteggi.
