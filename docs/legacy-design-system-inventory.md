# Inventario del design system legacy — base architetturale per la migrazione

**Data:** 2026-08-17
**Branch analizzato:** `feature/claude-professional-ui-ux-redesign` (clone legacy), 17 commit del 2026-07-18
**Base del branch:** `457ca2c` (2026-07-07)
**Confrontato con:** tronco `fyp-main\fyp-main`, `main` = `4e046bd`
**Ambito:** struttura e pattern architetturali. **Nessun valore** di colore, spacing o tipografia
è riportato, come richiesto.

---

## 0. ⚠️ Correzione necessaria a quanto ho riferito al GATE A

**Questo design system non è lavoro perduto da recuperare: è già nel tronco.**

Al GATE A ho presentato i 17 commit come "esattamente la migrazione a design system che stai
per iniziare", suggerendo che fossero materiale a rischio. È vero che **i commit** non sono su
`origin`, ma **il loro contenuto è arrivato in `main` per un'altra strada** ed è già in
produzione. Verificato per hash dei blob:

| File | Legacy | Tronco | Verdetto |
|---|---:|---:|---|
| `lib/core/theme/app_theme.dart` | 369 righe | 369 | **blob identico** |
| `lib/core/theme/app_tokens.dart` | 55 | 55 | **blob identico** |
| `lib/core/layout/responsive.dart` | 54 | 54 | **blob identico** |
| `lib/core/utils/error_messages.dart` | 21 | 21 | **blob identico** |
| `lib/core/widgets/skeletons.dart` | 89 | 89 | **blob identico** |
| `lib/core/widgets/empty_state.dart` | 61 | 61 | **blob identico** |
| `lib/core/widgets/metric_card.dart` | 63 | 63 | **blob identico** |
| `lib/core/widgets/status_banner.dart` | 100 | 100 | **blob identico** |
| `lib/core/widgets/section_header.dart` | 58 | 58 | **blob identico** |
| `lib/core/theme/app_colors.dart` | 76 | **162** | evoluto (più che raddoppiato) |
| `lib/core/widgets/player_tile.dart` | 151 | 153 | evoluto |
| `lib/core/widgets/vote_badge.dart` | 73 | 73 | evoluto (stesse righe, contenuto diverso) |

**17 dei 19 file `lib/` creati dal branch sono nel tronco. Tutti gli 11 documenti
`docs/ui-ux-redesign/` sono nel tronco.**

### Conseguenza pratica per il tuo piano

- La priorità 🔴 che avevi assegnato a questo inventario **va rivista al ribasso** come
  operazione di recupero: non c'è nulla da recuperare sul lato codice.
- Il push del punto 6a **resta comunque utile**, ma per una ragione diversa da quella che ti
  avevo dato: conserva la *storia* di come il design system è nato (17 commit atomici, feature
  per feature) e i 5 file di test che non sono arrivati (§5). Non salva codice a rischio.
- **Il valore vero di questo documento cambia**: non "cosa recuperare dal legacy" ma
  **"com'è fatto il design system che hai già in `main`, e cosa lo blocca"**. È in questa
  chiave che è scritto da qui in avanti, ed è ciò che serve alle Fasi 5–7 del piano di design.

---

## 1. I 17 commit: l'ordine in cui il design system è stato costruito

L'ordine è cronologico inverso in git; qui è rimesso in ordine di costruzione. È la sequenza
più informativa del documento, perché è una migrazione già eseguita una volta con successo.

| # | Commit | Cosa fa |
|---|---|---|
| 1 | `05f6158` | `chore(gitignore)`: riga `errori.txt`, ignora config locale |
| 2 | `05d6043` | `style(format)`: normalizza model, servizi e stati con `dart format` |
| 3 | **`4a45ad1`** | **`feat(design-system)`: token, tema e layout responsive centralizzati** ← la fondazione |
| 4 | **`ac580a6`** | **`feat(ui)`: componenti condivisi per stati, tile e badge** ← gli atomi |
| 5 | `d9536a4` | `feat(core)`: messaggi d'errore utente con `friendlyError` |
| 6 | `a0d20c6` | `feat(auth)`: scrittura idempotente del flag onboarding |
| 7 | `9545894` | `feat(scores)`: dettaglio ultima giornata sui dati reali |
| 8 | `b357f42` | `refactor(navigation)`: navigazione responsive con `NavigationRail` |
| 9 | `f47aa33` | `refactor(team)`: design system a Formazione e Squadra |
| 10 | `9ac15aa` | `refactor(market)`: design system al Mercato |
| 11 | `88d9076` | `refactor(home)`: design system alla Home |
| 12 | `287423b` | `refactor(leaderboard)`: design system a Classifica e dettaglio |
| 13 | `c765daf` | `refactor(profile)`: design system al Profilo |
| 14 | `0e2e6a3` | `refactor(auth)`: design system ad Auth e Onboarding |
| 15 | `1e15e79` | `test(ui)`: copertura widget del design system |
| 16 | `8c31627` | `test`: allinea i test esistenti al design system |
| 17 | `aa8f4b0` | `docs(design)`: audit e specifiche del redesign |

**La strategia, che consiglio di riusare:** `dart format` di normalizzazione → token e tema →
widget condivisi → utility trasversali → una schermata per commit → test → docs. Il refactor
delle schermate arriva **solo dopo** che token e atomi esistono, e ogni schermata è un commit
isolato e revertibile.

Totale: **102 file, +7.614 / −3.358**. Le rimozioni sono il codice duplicato eliminato dai widget
condivisi: il rapporto ~2:1 fra aggiunte e rimozioni dà la misura della de-duplicazione ottenuta.

---

## 2. Albero dei file creati e modificati

### 2.1 Creati (39)

```
CLAUDE.md
docs/ui-ux-redesign/          11 file: accessibility-audit, application-map, baseline,
                              dependencies, design-direction, design-system, final-report,
                              responsive-audit, rules-consistency-audit, technical-ui-audit,
                              ui-ux-audit
lib/core/layout/responsive.dart
lib/core/services/scores_service.dart
lib/core/theme/app_theme.dart
lib/core/theme/app_tokens.dart
lib/core/utils/error_messages.dart
lib/core/widgets/            app_snackbar, confirm_dialog, counters_header, empty_state,
                             error_state, metric_card, player_avatar_circle, player_tile,
                             section_header, skeletons, status_banner, vote_badge
lib/features/auth/widgets/auth_scaffold.dart
lib/features/team/widgets/deadline_banner.dart
test/friendly_error_test.dart
test/widgets/                content_width_layout_test, deadline_banner_test,
                             lineup_summary_view_test, player_tile_test, responsive_test,
                             state_widgets_test, test_helpers, vote_badge_test
```

### 2.2 Modificati (62) — la superficie reale del refactor

- **Tema:** `lib/core/theme/app_colors.dart` (preesistente, esteso)
- **Router e navigazione:** `app_router.dart`, `auth_notifier.dart`, `scaffold_with_nav_bar.dart`, `main.dart`
- **Model (6):** `fantagiornata_model`, `player_model`, `player_vote_model`, `schieramento_window`, `user_model`
- **Servizi (4):** `auth_service`, `market_service`, `player_avatar`, `leaderboard_service`
- **Widget core preesistenti (2):** `custom_text_field`, `finestra_builder`
- **Auth (3 schermate):** `login_page`, `register_page`, `forgot_password_page`
- **Home (6):** `home_dashboard`, `last_matchday_page`, + 4 widget card
- **Leaderboard (8):** `leaderboard_page`, `user_detail_sheet`, 6 file di bloc
- **Market (6):** `market_page`, `market_players_page`, `market_regulation_page`, `team_summary_page`, bloc
- **Team (7):** `team_page`, `lineup_bloc`, `lineup_service`, 5 widget
- **Onboarding, Profile:** 1 + 1
- **Test (8)** allineati

### 2.3 Eliminati (1)

`lib/features/team/widgets/player_row.dart` → assorbito da `lib/core/widgets/player_tile.dart`.
È l'unico file rimosso: il pattern di de-duplicazione è stato "estrai in `core/widgets`, poi
cancella il duplicato locale".

---

## 3. Struttura di `lib/core/theme/` e `lib/core/widgets/`

> **Correzione a una premessa del tuo punto 6c:** `lib/shared/widgets/` **non esiste**, né nel
> branch legacy né nel tronco. `lib/` ha due soli rami di primo livello: `lib/core/` e
> `lib/features/`. I widget condivisi stanno in **`lib/core/widgets/`**. Se nella migrazione
> vuoi introdurre `lib/shared/`, è una decisione nuova, non un allineamento all'esistente.

### 3.1 `lib/core/theme/` nel branch legacy

```
lib/core/theme/
├── app_colors.dart     ruoli colore semantici        class + costruttore privato
├── app_tokens.dart     spacing, radius, breakpoint,  4x abstract final class
│                       vincoli di layout
└── app_theme.dart      ThemeData completo            funzione top-level buildAppTheme()
```

### 3.2 `lib/core/theme/` nel tronco oggi — un file in più

```
lib/core/theme/
├── app_colors.dart     162 righe (era 76): più che raddoppiato
├── app_tokens.dart     invariato
├── app_theme.dart      invariato
└── score_colors.dart   ← NUOVO: funzione top-level scoreColor(double?) -> Color
```

`score_colors.dart` è un **secondo sistema di colore** accanto ad `AppColors`, con una firma
diversa (funzione che mappa un punteggio a un colore, non un token statico). Da unificare
concettualmente nella migrazione: sono due modi diversi di rispondere alla stessa domanda.

### 3.3 `lib/core/widgets/` — 14 file nel legacy, 20 nel tronco

Aggiunti nel tronco dopo il branch: `app_filter_chip`, `connection_gate`, `dismiss_keyboard`,
`player_detail_sheet`, `read_only_banner`, `regole_disallineate_banner`,
`sessione_scaduta_banner`.

Nota: **tre banner distinti** (`read_only_banner`, `regole_disallineate_banner`,
`sessione_scaduta_banner`) convivono con `status_banner.dart`, che è il banner generico
parametrico del design system. Probabile duplicazione da consolidare: candidato per la
migrazione.

---

## 4. Catalogo dei widget condivisi e delle schermate refactorizzate

### 4.1 I 14 widget del design system, con la loro API strutturale

| File | Tipo esportato | Parametri (struttura) |
|---|---|---|
| `player_tile.dart` | `PlayerTile` | `player` (req), `trailing` (lista, default vuota), `orderIndex?`, `selected`, `disabledReason?`, `showPrice`, `showAverage`, `onTap?` |
| `vote_badge.dart` | `VoteBadge` | `value` (req), `caption?`, `compact` |
| `empty_state.dart` | `EmptyState` | `icon` (req), `title` (req), `message?`, `action?` |
| `error_state.dart` | `ErrorState` | `message` (req), `onRetry?` |
| `status_banner.dart` | `StatusBanner` | `kind` (req, enum), `title` (req), `message?`, `action?`, `icon?` |
| `metric_card.dart` | `MetricCard` | `icon` (req), `value` (req), `label` (req), `iconColor` (**default statico**), `onTap?` |
| `section_header.dart` | `SectionHeader` | `title` (req), `count?`, `complete` |
| `counters_header.dart` | `CountersHeader` | `items` (req), `trailing?` |
| `skeletons.dart` | `SkeletonBox`, `SkeletonPlayerTile`, `SkeletonList` | `width?`, `height` (req), `radius` (default token) |
| `player_avatar_circle.dart` | `PlayerAvatarCircle` | `avatarUrl` (req), `name` (req), `radius` (default numerico) |
| `custom_text_field.dart` | `CustomTextField` (stateful) | preesistente, adeguato |
| `finestra_builder.dart` | `FinestraBuilder` (stateful) | preesistente, adeguato |
| `app_snackbar.dart` | `enum SnackKind` + `void showAppSnack(...)` | **funzione, non widget** |
| `confirm_dialog.dart` | `Future<bool> showConfirmDialog(...)` | **funzione, non widget** |

Osservazioni sull'API, utili per definire l'ordine degli atomi:

- **Convenzione coerente e buona:** un solo parametro obbligatorio semantico, il resto
  opzionale con default. Gli slot di composizione (`action`, `trailing`) sono `Widget?` /
  `List<Widget>`, non stringhe: i widget non impongono la loro gerarchia.
- **Due helper imperativi** (`showAppSnack`, `showConfirmDialog`) invece di widget: feedback
  transitorio gestito con funzioni + `enum` di variante. Pattern da mantenere.
- **`StatusBanner.kind`** e **`SnackKind`** sono due enum di variante separati per lo stesso
  concetto semantico (success/error/info): candidati all'unificazione.
- **`MetricCard.iconColor` ha un colore statico come valore di default.** È l'unico caso nel
  tronco (verificato: 1 occorrenza su 11 riferimenti `AppColors` in posizione di default), ma è
  strutturalmente significativo — vedi §6.2.
- **Numeri magici residui:** `SkeletonPlayerTile` usa dimensioni in pixel non tokenizzate
  (40, 140, 14, 90, 11), `PlayerAvatarCircle.radius` e diverse `Icon(size:)` pure. La
  tokenizzazione di `app_tokens.dart` copre spacing e radius ma **non** dimensioni di icone,
  avatar e skeleton.

### 4.2 Le 7 aree di schermata refactorizzate

Un commit per area, nell'ordine effettivamente usato:

| # | Area | Commit | Schermate toccate |
|---|---|---|---|
| 1 | **Navigation** | `b357f42` | `scaffold_with_nav_bar` → `NavigationRail` responsive |
| 2 | **Team** | `f47aa33` | `team_page`, `lineup_selector_page`, `lineup_summary_view`, `swap_sheet`, `add_cta`, `lineup_lock_badge`, + `deadline_banner` (nuovo) |
| 3 | **Market** | `9ac15aa` | `market_page`, `market_players_page`, `market_regulation_page`, `team_summary_page` |
| 4 | **Home** | `88d9076` | `home_dashboard`, `last_matchday_page`, `incomplete_lineup_card`, `last_matchday_card`, `next_matchday_card`, `rank_info_card`, `top_players_slider` |
| 5 | **Leaderboard** | `287423b` | `leaderboard_page`, `user_detail_sheet` |
| 6 | **Profile** | `c765daf` | `profile_page` |
| 7 | **Auth + Onboarding** | `0e2e6a3` | `login_page`, `register_page`, `forgot_password_page`, `onboarding_page`, + `auth_scaffold` (nuovo) |

**Navigation per prima, Auth per ultima.** Ha senso: la navigazione è la cornice che tutto il
resto abita, l'auth è la più isolata. Il tronco oggi ha però **molte più aree** di allora —
`calendar`, `notifications`, `top_players`, `scores`, `account_blocked`, `maintenance`,
`bootstrap`, `future_features` — quindi la mappa va riespansa: vedi §7.

---

## 5. Cosa il tronco NON ha preso dal branch

10 file esistono nel branch e non in `main`:

| File | Tipo | Valutazione |
|---|---|---|
| `test/widgets/test_helpers.dart` | **helper di test** | ⚠️ **il più importante**: infrastruttura condivisa dei widget test |
| `test/widgets/player_tile_test.dart` | widget test | ⚠️ copertura di `PlayerTile` — **ma vedi §9.3: `PlayerTile` è codice morto nel tronco** |
| `test/widgets/vote_badge_test.dart` | widget test | ⚠️ |
| `test/widgets/state_widgets_test.dart` | widget test | ⚠️ copre `EmptyState`/`ErrorState`/`StatusBanner` |
| `test/widgets/deadline_banner_test.dart` | widget test | dipende da `deadline_banner.dart`, pure assente |
| `test/widgets/lineup_summary_view_test.dart` | widget test | — |
| `test/friendly_error_test.dart` | unit test | copre `friendlyError`, che **è** nel tronco |
| `lib/features/team/widgets/deadline_banner.dart` | widget | probabilmente sostituito da altro |
| `lib/core/services/scores_service.dart` | servizio | probabilmente rifattorizzato altrove |
| `lib/features/home/widgets/top_players_slider.dart` | widget | il tronco ha una feature `top_players` dedicata |

**Il buco reale è la copertura di test dei widget del design system.** Il tronco ha preso
`test/widgets/content_width_layout_test.dart` e `responsive_test.dart` (i test di layout) ma
**non** i 5 test dei componenti né `test_helpers.dart`. Il design system è quindi in
produzione **con la sua copertura widget dimezzata**.

Per il piano di migrazione: quei 5 file sono il candidato più concreto da recuperare dal
branch legacy — non come merge, ma come riferimento per riscrivere i test sui componenti
attuali. Sono l'unica cosa in questo inventario che valga un recupero attivo.

---

## 6. Pattern architetturali — la sezione che conta per la migrazione

### 6.1 Le risposte dirette alle tue domande

| Domanda | Risposta |
|---|---|
| **`ThemeExtension`?** | **NO. Zero occorrenze**, né nel branch né nel tronco. |
| **Classi statiche?** | **SÌ, è il pattern dominante.** `AppColors` (`class` + costruttore privato `AppColors._()`), `AppSpacing`/`AppRadius`/`AppBreakpoints`/`AppLayout` (`abstract final class` + `static const`). |
| **Extension su `BuildContext`?** | **SÌ, ma solo per il responsive**, non per il tema: `extension AppSizeContext on BuildContext` con `AppSize get appSize`, `bool get isCompact`. Nessuna extension per colori o spacing. |
| **Altro** | `buildAppTheme()` è una **funzione top-level**, non un membro statico di classe. Due incoerenze di stile: `AppColors` usa `class` + costruttore privato mentre i token usano `abstract final class`; il tema è una funzione mentre tutto il resto è classe. |

`app_theme.dart` configura **24 sotto-temi Material** (`useMaterial3`, `colorScheme`,
`textTheme`, `appBarTheme`, `cardTheme`, `chipTheme`, `dialogTheme`, `dividerTheme`,
`inputDecorationTheme`, `listTileTheme`, `navigationBarTheme`, `navigationRailTheme`,
`snackBarTheme`, `tabBarTheme`, `bottomSheetTheme`, `progressIndicatorTheme`,
`floatingActionButtonTheme`, `iconTheme`, `selectedIconTheme`, `unselectedIconTheme`, i 5
temi di bottone, `scaffoldBackgroundColor`). La copertura Material è **seria e completa**: è
il pezzo migliore dell'impianto e va conservato.

### 6.2 Il difetto strutturale centrale: token statici invece che dal `Theme`

Il docstring di `app_theme.dart` dichiara:

> "UNICA fonte di verità per colori, tipografia e stile dei componenti Material. I widget
> leggono da qui (`Theme.of`/context) e non definiscono valori propri."

e poi:

> "La dark mode futura si otterrà con un secondo `ThemeData` che ridefinisce `ColorScheme` e
> superfici, senza toccare le schermate."

**Misurato sul codice, la prima affermazione è falsa e la seconda è quindi irrealizzabile.**

| Pattern di accesso | Branch legacy | **Tronco oggi** |
|---|---|---|
| `AppColors.` (statico) | 246 usi / 37 file | **673 usi / 60 file** |
| `Theme.of(context)` | 51 / 23 | 47 / 24 |
| `colorScheme` | 2 / 1 | 16 / 5 |
| `textTheme` | 66 / 25 | 45 / 20 |
| `AppSpacing.` | 256 / 34 | 139 / 29 |
| `ThemeExtension` | **0** | **0** |

Lettura:

1. **La tipografia passa dal `Theme`** (`textTheme` 45 usi in 20 file) — questa metà funziona.
2. **Il colore no.** `AppColors.` è usato **673 volte in 60 file**, contro 16 usi di
   `colorScheme` in 5 file: un rapporto di **42:1**. I widget *definiscono* il colore
   riferendo costanti compilate, non lo *leggono* dal contesto.
3. `AppColors` è `static const`: **non può rispondere alla brightness**. Un secondo
   `ThemeData` cambierebbe solo ciò che passa da `colorScheme` — cioè quasi nulla.
4. Il caso `MetricCard.iconColor = AppColors.brandBlue` mostra il vincolo in forma pura: un
   default di parametro **deve** essere `const`, quindi non potrà mai venire da
   `Theme.of(context)`. Ogni API di questa forma va ridisegnata (a `Color?` risolto nel
   `build`), non solo riassegnata.
5. **Il problema è peggiorato**, non migliorato: da 246 usi in 37 file a 673 in 60. La densità
   per file è quasi triplicata.

**Conseguenza per le Fasi 5–7 del piano di design.** Il dark mode — o qualunque
ri-tematizzazione — non è una modifica a `app_theme.dart`: è **la sostituzione di 673 punti di
accesso in 60 file**. Va pianificato come tale. È esattamente il lavoro che rende necessario il
tronco unico di questa sessione.

### 6.3 Il responsive: pattern da conservare così com'è

```
enum AppSize { compact, medium, expanded }          3 stati semantici
extension AppSizeContext on BuildContext            appSize, isCompact
class ContentWidth extends StatelessWidget          vincolo di larghezza massima
abstract final class AppBreakpoints                 soglie
abstract final class AppLayout                      max-width per size, form, padding, touch target
```

Il commento nel codice — i breakpoint "cambiano il LAYOUT, non i componenti" — è una regola di
progetto corretta e rispettata. `minTouchTarget` fra i token di layout indica che
l'accessibilità è stata considerata come vincolo dimensionale, non aggiunta dopo. **Da tenere.**

Nota: `context.appSize` ha solo **2 usi in 2 file**. Il responsive passa quasi tutto per
`ContentWidth` e per il `NavigationRail`, non per rami condizionali nelle schermate — che è il
modo giusto, ma significa che l'adattamento vero è concentrato in pochissimi punti.

### 6.4 Utility trasversali

- `lib/core/utils/error_messages.dart` → `String friendlyError(Object error)`, funzione
  top-level. Presente nel tronco, ma **il suo test non c'è** (§5).
- `lib/core/utils/date_format_it.dart`, `score_format.dart`, `validators.dart` — nel tronco,
  stesso pattern a funzioni top-level. Coerente.

---

## 7. Raccomandazioni per la migrazione

Ordinate per rapporto valore/rischio. Sono proposte: nessuna è stata applicata.

1. **Non ripartire dal branch legacy.** Il design system è già in `main` ed è più avanzato
   (`app_colors.dart` 162 righe contro 76). Il branch serve come **riferimento storico** e per
   i 5 test mancanti, non come sorgente.
2. **Riusa l'ordine dei 17 commit** (§1): normalizza → token → atomi → utility → una schermata
   per commit → test → docs. È già stato validato su questa codebase.
3. **Decidi presto sui 673 `AppColors.`** (§6.2). È il vincolo che determina se il dark mode è
   possibile. Tre strade:
   - `ThemeExtension` con i token (idiomatico Material 3, oggi a zero usi);
   - extension su `BuildContext` che risolve i token dal tema (coerente con `AppSizeContext`
     già presente, quindi la meno estranea alla codebase);
   - restare statici e rinunciare al dark mode, dichiarandolo.
   La scelta va fatta **prima** di toccare le schermate, altrimenti si rifà il lavoro.
4. **Recupera i 5 widget test + `test_helpers.dart`** dal branch legacy (§5): è l'unico
   recupero attivo che consiglio.
5. **Estendi la mappa alle aree nuove.** Il refactor del 18 luglio copriva 7 aree; il tronco
   oggi ha 160 file in `lib/` e in più `calendar`, `notifications`, `top_players`, `scores`,
   `account_blocked`, `maintenance`, `bootstrap`, `future_features`, `animations/fyp_loader`.
   L'elenco completo è nell'item 04 del bundle (`git ls-files lib/`).
6. **Consolida i duplicati concettuali** già individuati: i 3 banner specifici contro
   `StatusBanner`; `AppColors` contro `score_colors.dart`; `StatusBanner.kind` contro
   `SnackKind`.
7. **Tokenizza le dimensioni mancanti**: icone, avatar, skeleton (§4.1). `app_tokens.dart`
   copre spacing/radius/breakpoint/layout ma non queste.
8. **Sana le due incoerenze di stile** (§6.1) mentre tocchi quei file: `AppColors` a
   `abstract final class` come gli altri token, e `buildAppTheme()` deciso come funzione o
   membro statico, una volta per tutte.

---

## 8. Nota di metodo

Tutte le misure sono da `git grep`/`git show`/`git rev-parse` sui ref, non da checkout: **nessun
file di lavoro è stato modificato** per produrre questo inventario, e il branch legacy non è
stato estratto su disco. I conteggi di occorrenze sono per riga (`grep -c` sommato sui file),
quindi due usi sulla stessa riga contano uno: sono indicatori di ampiezza, non totali esatti.

---

## 9. Come il design system è arrivato in `main` — meccanismo accertato

Aggiunto il 2026-08-17, durante la Fase B del consolidamento. La §0 stabiliva **che** il
contenuto era già in `main` senza saperne la strada. Ora la strada è nota.

### 9.1 È stato RI-APPLICATO, non mergiato

Il tramite è **`origin/consolidation/design-ready`**, tip `be3e059` del
**2026-07-18 alle 23:53** — sedici minuti dopo `aa8f4b0`, il tip del branch legacy
(23:37 dello stesso giorno).

| Verifica | Comando | Esito |
|---|---|---|
| `be3e059` è antenato di `main`? | `merge-base --is-ancestor` | ✅ **SÌ** |
| `aa8f4b0` (tip legacy) è antenato di `main`? | `merge-base --is-ancestor` | ❌ **NO** |
| blob `lib/core/theme/app_theme.dart` | `rev-parse` su entrambi | **identico**, `5dd0074f` |
| blob `lib/core/theme/app_tokens.dart` | `rev-parse` su entrambi | **identico**, `88ba357b` |

Due branch nati lo stesso giorno dalla stessa base (`457ca2c`, 2026-07-07) con **contenuto
di file identico ma identità di commit diverse**: il lavoro è stato riportato su una seconda
linea — cherry-pick o ri-applicazione — e quella seconda linea è confluita in `main`. Il branch
legacy è rimasto indietro, mai pushato fino al 2026-08-17
(ora `origin/archive/design-system-2026-07-18`, tag `legacy-design-system-v1`).

Questo chiude la domanda aperta in §0 e conferma la conclusione: **i 17 commit non erano lavoro
perduto.**

### 9.2 La cancellazione di `player_row.dart` NON è stata propagata

Verifica richiesta esplicitamente, in sola lettura. Presenza del file
`lib/features/team/widgets/player_row.dart` nei quattro punti rilevanti:

| Ref | Stato | Righe |
|---|---|---|
| `457ca2c` (base comune, 2026-07-07) | presente | 93 |
| `aa8f4b0` (branch legacy) | **ASSENTE** — cancellato | — |
| `be3e059` (`consolidation/design-ready`) | **presente** | 99 |
| `main` (oggi) | **presente** | 171 |

`git diff --stat 457ca2c..be3e059 -- <path>` → **`10 insertions(+), 4 deletions(-)`**:
su `design-ready` il file è stato **modificato e mantenuto**, non rimosso.
Sullo stesso path, `git diff --stat 457ca2c..aa8f4b0` → **`93 deletions(-)`**.

**Conclusione: `player_row.dart` non è un duplicato ritornato, e non è una regressione
successiva. Su questa linea non è mai stato rimosso.** Il 18 luglio due branch paralleli hanno
preso decisioni opposte sullo stesso file — il legacy l'ha assorbito in `PlayerTile`,
`design-ready` l'ha tenuto e fatto evolvere — e ha vinto `design-ready`. Da allora il file è
cresciuto da 99 a 171 righe.

Questo **corregge la diagnosi** del consolidamento duplicati: non c'è nulla da "ripulire", c'è
una scelta architetturale mai completata.

### 9.3 ⚠️ Correzione a §4.1 e §5: è `PlayerTile` l'orfano, non `PlayerRow`

Conseguenza diretta di §9.2, misurata sul tronco:

| Componente | Righe | Call-site in `lib/features` | File che lo importano |
|---|---:|---:|---:|
| `PlayerRow` (`lib/features/team/widgets/`) | 171 | **14** | 6 |
| `PlayerTile` (`lib/core/widgets/`) | 153 | **0** | 0 |

`PlayerRow` è il cavallo da lavoro dell'area Formazione: usato in `team_page.dart` (5 volte),
`lineup_selector_page.dart`, `lineup_summary_view.dart`, `swap_sheet.dart`.

**`PlayerTile` non è usato da nessuna parte.** Gli unici due riferimenti nel codice sono la sua
stessa dichiarazione e un **commento** in `skeletons.dart` («Riga giocatore fantasma: stessa
struttura di PlayerTile»). È **codice morto**: un componente del design system arrivato in
`main` senza che nessuna schermata lo adottasse, perché le schermate hanno continuato a usare
`PlayerRow`.

Dove questo documento diceva che `PlayerTile` è «il widget più usato» (§5), **era sbagliato**:
lo era sul branch legacy, dove il refactor aveva sostituito `PlayerRow` con `PlayerTile` in
tutte le schermate. Su `main` quel refactor non è mai avvenuto.

Implicazioni per la migrazione, che vanno lette prima di pianificare:

1. **La copertura di test di `PlayerTile` ha valore quasi nullo oggi.** Testerebbe un widget che
   nessun utente raggiunge. È il motivo per cui il recupero di `player_tile_test.dart` in Fase B
   è stato interrotto e il file lasciato fuori dall'indice: i suoi 2 fallimenti su 8 non valeva
   la pena adattarli prima di questa decisione.
2. **Il componente da coprire e da ridisegnare è `PlayerRow`**, che non ha alcun test.
3. **La scelta vera** non è "consolidare un duplicato" ma: completare l'adozione di `PlayerTile`
   sostituendo le 14 chiamate a `PlayerRow`, oppure dichiarare `PlayerRow` il componente
   ufficiale ed eliminare `PlayerTile`. Sono due direzioni opposte, entrambe legittime, e la
   migrazione del design system è il momento giusto per deciderlo.
4. Nota: `SkeletonPlayerTile` imita la struttura di `PlayerTile`, non di `PlayerRow`. Se
   sopravvive `PlayerRow`, lo skeleton mostra il layout sbagliato durante i caricamenti.

Nessuna modifica al codice è stata fatta per produrre questa sezione.
