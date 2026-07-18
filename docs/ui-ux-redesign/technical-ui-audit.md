# Audit tecnico UI — fyp (baseline 457ca2c)

## Hard-coding

- Colori inline: `Color(0xFFF8FAFC)` in 10 file; `Colors.white` per AppBar/card in
  tutti i file di pagina; `Colors.green/orange/red/grey.shadeXXX` diretti ovunque;
  `#1D4ED8` duplicato in `main.dart` (FantaYouPongApp.electricBlue) e `AppColors`.
- Text style: ~120 `TextStyle(...)` inline; zero usi di `Theme.of(context).textTheme`
  (eccetto colorScheme.primary nel mercato).
- Radius: 8/10/12/16/20/24 sparsi; padding 12/14/16/20/24 sparsi; nessuna scala.
- `AppColors.glassBackground`/`glassBorder` e `darkBg`: definiti e MAI usati
  (codice morto).

## Duplicazioni

- Section header (titolo + badge conteggio): implementato identico 2 volte
  (team_page e lineup_summary_view).
- Header contatori su fondo blu: duplicato (market_players_page e
  lineup_selector_page) con piccole differenze.
- Card giocatore: 6 varianti non condivise — `PlayerRow` (team), ListTile mercato,
  `_PlayerCard` (user_detail), compact/rich card (team_summary), card slider (home).
- AppBar bianca con titolo blu w900: ripetuta in 8 pagine.
- Stato errore centrato con icona + retry: 3 implementazioni simili.
- Pattern "stream creato in didChangeDependencies con flag `_didInitDeps`":
  ripetuto in 4 widget (candidato a piccolo helper/mixin, non urgente).

## Architettura UI

- Positivo: business logic centralizzata (FypRules, finestraSchieramento, blocs);
  callable server-authoritative; `resolveRedirect` puro e testato; nessun singleton
  mutabile; ordinamenti stabili nel selettore.
- `OnboardingPage` scrive Firestore direttamente (unico caso; R5) — spostare in
  AuthService.
- `LastMatchdayCard` esegue query Firestore inline nel widget — spostare in servizio.
- `LeaderboardPage` legge `FirebaseAuth.instance` direttamente invece di
  `AuthServiceScope` (incoerenza DI, complica i test).
- `TeamSummaryPage` istanzia `MarketService()` dentro build per lo stream FAB
  (nuova istanza a ogni build; il servizio è stateless a parte la cache statica,
  ma lo stream si risottoscrive a ogni rebuild).

## Performance

- Liste virtualizzate dove serve (catalogo 1400 con ListView.builder + cache
  categoria + `minRequiredBudget` late-final): buono.
- Flusso guidato formazione: children non virtualizzati ma n≤25: irrilevante.
- `FinestraBuilder` fa rebuild del sottoalbero ogni minuto: accettabile (scope
  piccoli); da non allargare a pagine intere nel redesign.
- `NetworkImage` avatar senza gestione errori in PlayerRow/_PlayerCard/market:
  su web (CORS) genera eccezioni non gestite e cerchi vuoti → componente avatar
  condiviso con errorBuilder/fallback iniziali.
- Nessuna immagine pesante in bundle (solo logo.png). Font: default Roboto.

## Test

- Buona base pura (69 test su regole/bloc/redirect/finestre/colori).
- ZERO widget test e golden test: le regressioni visive non hanno rete di
  protezione. Il redesign aggiunge widget test mirati (stati, testo, semantics)
  sulle superfici nuove.

## Package

- Presenti e usati: flutter_bloc, equatable, go_router, firebase_*, image_picker,
  image_cropper, cupertino_icons (solo transitive di fatto).
- Nessun package UI aggiuntivo necessario per il redesign (Material 3 basta).

## Piano tecnico conseguente

1. `lib/core/theme/`: `app_theme.dart` (ThemeData+ColorScheme+TextTheme),
   `app_tokens.dart` (spacing/radius/breakpoint come costanti semantiche),
   estensione `AppColors` esistente → token semantici; `scoreColor` INVARIATO.
2. `lib/core/widgets/`: componenti condivisi (StatusBadge, SectionHeader,
   EmptyState, ErrorState, Skeleton, PlayerAvatar, VoteBadge, MetricCard,
   AppSnackbar helper, PageScaffold/ContentWidth wrapper).
3. Shell responsive: `ScaffoldWithNavBar` → NavigationBar/NavigationRail per
   breakpoint.
4. Refactor pagine per gruppi (B→H) riusando i componenti; nessun cambiamento
   a bloc/servizi/modelli salvo gli spostamenti dichiarati (onboarding write,
   last-matchday query) e la sostituzione del mock con dati reali già letti.
