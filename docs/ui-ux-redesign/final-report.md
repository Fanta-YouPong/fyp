# Report finale — Redesign UI/UX FantaYouPong (`fyp`)

Data: 2026-07-17 · Worktree: `C:/Users/gabri/FYPUSer/fyp-claude-ui` ·
Branch: `feature/claude-professional-ui-ux-redesign` · Base: `457ca2c` (= main)

## Executive summary

**Stato iniziale.** App funzionalmente solida (BLoC, callable server-authoritative,
regole centralizzate in `FypRules`, redirect testato) ma visivamente non
professionale: nessun design system (≈120 TextStyle inline, colori hard-coded in
ogni file, palette Tailwind `#1D4ED8` estranea al brand), tutto in
bold/MAIUSCOLO, bottom bar mobile anche su desktop 1440px, icona Squadra =
pallone da CALCIO, errori Firebase grezzi a video, dettaglio giornata con dati
MOCK, contrasti sotto AA diffusi.

**Direzione scelta.** "Blu di gara": ritorno ai blu storici del brand
(`#042E65` inchiostro/enfasi, `#0F64A6` azione), fondo chiaro, tipografia di
sistema con ruoli espliciti e numeri tabulari, semantici AA, componenti
condivisi, breakpoint semantici (600/1024) con NavigationRail su desktop.
Nessuna dipendenza aggiunta.

**Risultato.** Design system centralizzato (token+tema+14 componenti condivisi),
tutte le sezioni ridisegnate (Formazione → Mercato → Home → Classifica →
Profilo → Auth/Onboarding), mock eliminato a favore dei dati reali già
autorizzati, 98/98 test verdi (69 preesistenti + 29 nuovi), `flutter analyze`
a zero, build web release riuscita.

## Modifiche per area

### Fondazioni
- `lib/core/theme/app_colors.dart`: token semantici; alias legacy rimossi;
  fasce voto INVARIATE. `app_tokens.dart`: spacing/radius/breakpoint/layout.
- `app_theme.dart`: ColorScheme+TextTheme+temi componenti (AppBar, NavBar/Rail,
  bottoni, input, card, chip, snackbar, dialog, sheet, tab, ecc.).
- `lib/core/layout/responsive.dart`: AppSize, `context.appSize`, `ContentWidth`.
- 14 componenti condivisi in `lib/core/widgets/` (v. design-system.md).
- `friendlyError()` per i messaggi d'errore utente.

### Navigazione
- `ScaffoldWithNavBar`: NavigationBar (compact) / NavigationRail con logo
  (medium/expanded). Icona Squadra `groups` (via il pallone da calcio).
  Dialog di uscita via `showConfirmDialog`. Back behavior INVARIATO.

### Formazione (pilot)
- Deadline SEMPRE visibile in composizione/modifica (`DeadlineBanner`,
  countdown + tono warning sotto le 24h).
- Selettore: righe con media punti, blocco SPIEGATO ("Slot 1ª/2ª al completo"),
  toggle stabile invariato; guardia a finestra chiusa anche nel route pushato.
- Uscita dalla modifica con draft cambiato ⇒ conferma (prima scartava muto).
- Hint di validazione contestuale sopra Salva ("Mancano: …") + enfasi chip.
- Naming unificato "Riserve" (era Disponibili/Riserve misti); microcopy
  panchina corretto ("Scegli i 5 sostituti…", era "fino a 5").
- Skeleton al posto dello spinner full-screen; empty/error state standard.

### Mercato
- Lista Acquista con media punti reale (prima si comprava alla cieca);
  budget nell'header contatori navy; card selezionate persistenti (invariato).
- Filtri: chip riassuntive dei filtri ATTIVI a pannello chiuso + "Azzera";
  sort con label esplicite; sesso via ChoiceChip (target 48dp).
- Bottone conferma parlante: "Mancano N giocatori" invece del grigio muto.
- Warning budget minimo come StatusBanner con spiegazione.
- Riepilogo rosa: media con scala ufficiale, stream mercato-aperto creato
  una sola volta (era ricreato a ogni build).

### Home
- Gerarchia: 1) azione richiesta (mercato/formazione) 2) giornata 3) metriche
  4) approfondimenti. Saluto compatto senza emoji.
- Countdown corretto: "Bloccata" invece del falso "In corso" (R2).
- Top player con media REALE (era "SV" fisso, R4).
- **Dettaglio ultima giornata sui dati reali** (`GiornataScoreModel.dettaglio`
  + nomi via `fetchPlayersByIds`): mock eliminato (R1); badge "Sostituito"/
  "Voto d'ufficio"; query spostata in `ScoresService` (era nel widget).

### Classifica e dettaglio utente
- Punteggio dominante con numeri tabulari; podio con token dedicati;
  card focusabili (InkWell) con affordance chevron; badge "Tu".
- Dettaglio: bottom sheet su telefono, Dialog su tablet/desktop; righe
  giocatore con media in evidenza e prezzo secondario; stati standard.

### Profilo
- Sezioni piatte: identità / Sicurezza / Informazioni / Account; voce
  "Regolamento" (riusa `MarketRegulationPage` con `fromMarketFlow: false`).
- Reset password con conferma preventiva (prima inviava al tap).
- Logout con conferma; eliminazione account: flusso e sicurezza INVARIATI,
  copy e errori ripuliti.

### Autenticazione + Onboarding
- `AuthScaffold` condiviso (logo/titolo/card, max width 440 su desktop);
  errori mappati con `friendlyError` (mai più "Exception: …" a video);
  helper "Almeno 6 caratteri"; label sentence-case.
- Onboarding: scrittura `hasSeenOnboarding` spostata in
  `AuthService.markOnboardingSeen()` (stesso campo/valore, niente Firestore
  nella UI — R5); layout navy coerente.

### Accessibilità
- Contrasti AA sui token testo/semantici; gold-su-blu sostituito da
  bianco+icona check nei contatori; disabled leggibili.
- Colore mai unico segnale (check nei contatori/chip, testo nei badge voto).
- Semantics: VoteBadge, chip progresso, contatori, deadline, budget, avatar
  esclusi (decorativi), tooltip su tutte le azioni icona.
- GestureDetector interattivi → InkWell/bottoni focusabili da tastiera.
- Rimosse altezze fisse sui testi; test textScaler 1.3 su PlayerTile.

### Performance
- Skeleton statici (niente shimmer), liste virtualizzate invariate, cache
  categoria mercato conservata, stream creati una sola volta ovunque
  (fix TeamSummaryPage), avatar con errorBuilder (niente eccezioni CORS).

### Test
- +29 test: VoteBadge (4), PlayerTile (8, incl. text scaling), stati
  Empty/Error/StatusBanner (4), LineupSummaryView (4), DeadlineBanner (2),
  responsive/breakpoint (3), friendlyError (4). Totale suite: **98 verdi**.

## File

- **Creati (22)**: `core/theme/app_tokens.dart`, `core/theme/app_theme.dart`,
  `core/layout/responsive.dart`, `core/utils/error_messages.dart`,
  `core/services/scores_service.dart`, 10 widget in `core/widgets/`
  (section_header, status_banner, empty_state, error_state, skeletons,
  player_avatar_circle, vote_badge, app_snackbar, confirm_dialog, player_tile,
  counters_header, metric_card), `features/team/widgets/deadline_banner.dart`,
  `features/auth/widgets/auth_scaffold.dart`, `CLAUDE.md`,
  `.claude/settings.json`, 7 file di test, 10 documenti in
  `docs/ui-ux-redesign/`.
- **Eliminati (1)**: `features/team/widgets/player_row.dart` (sostituito da
  `core/widgets/player_tile.dart`).
- **Riscritti/adeguati**: tutte le pagine feature + shell + main; motivazioni
  nelle sezioni sopra.
- **Solo formattazione** (`dart format .`): modelli, bloc, servizi, test
  preesistenti — verificato con confronto token-level (identici a meno di
  whitespace/virgole finali). Eccezioni intenzionali: `app_router.dart`
  (spinner splash senza colore hard-coded), `auth_service.dart` (graffe su if
  + metodo `markOnboardingSeen`), `custom_text_field.dart` (helperText).

## Verifiche (risultati reali)

| Verifica | Esito |
| --- | --- |
| `dart format .` | applicato, nessun residuo |
| `flutter analyze` | **No issues found** |
| `flutter test` | **98/98 passati** (baseline 69/69, nessuna regressione) |
| `flutter build web --release` | **riuscita** (exit 0, output `build/web`) |
| `flutter build apk --debug` | **riuscita** (exit 0, NON installata su device — priorità Codex) |
| iOS | non disponibile su Windows (limite d'ambiente) |
| Verifica visiva browser | TENTATA: build web servita in locale, primo load riuscito (`GET / 200` + bootstrap), ma il renderer della preview integrata non ha prodotto screenshot (timeout ripetuti). Nessuna verifica visiva completa dichiarabile: restano widget test, analyze e build come rete di protezione. |
| Verifica su device fisico | NON eseguita (dispositivo assente/priorità Codex) |

Errori preesistenti: 0 · risolti: n/a · introdotti: 0 · aperti: v. Debito.

## Correzioni dopo il test su device (2026-07-18)

1. **Mercato: pagina bianca (bloccante).** Il wizard mostrava un body vuoto e
   l'etichetta del bottone di conferma sopra la status bar.
   *Causa*: `ContentWidth` usa un `Align` senza `heightFactor`; con vincoli
   **loose** (quelli che `Scaffold` passa al `bottomNavigationBar`) l'Align si
   espande all'altezza MASSIMA disponibile, così il footer occupava tutti gli
   800dp lasciando zero spazio al body.
   *Fix*: `heightFactor: 1` in `ContentWidth` (dentro `Expanded` i vincoli sono
   tight e il comportamento resta invariato).
   *Regressione bloccata*: `test/widgets/content_width_layout_test.dart`
   (4 test, incluso lo scheletro completo della pagina Mercato).
   *Portata*: il Mercato era l'unica schermata con `ContentWidth` in
   `bottomNavigationBar`; le altre lo usano come `body` o dentro `Expanded` e
   non erano interessate.
2. **Mercato: densità.** Le tre fasce impilate (progress, "Categoria X di 4",
   budget) sono diventate un header unico (passo + budget sulla stessa riga,
   progress 4dp sotto); riga "Acquistati" e footer alleggeriti. ~90-100dp
   restituiti alla lista su telefono.

**Lezione registrata**: `flutter analyze`, i widget test sui singoli componenti
e la build che riesce NON intercettano un layout rotto a runtime. Serve
l'esecuzione reale su device/browser prima di dichiarare una schermata
verificata (v. riga "Verifica visiva" nella tabella sopra).

## Decisioni UX NON implementate (richiederebbero approvazione)

Nessuna modifica a regole, dati, sicurezza, autenticazione o compatibilità
`gestfyp` è risultata necessaria. Restano documentate (non implementate):

1. **Fail-open della finestra senza calendario** (R6): scelta di prodotto
   esistente, non alterata; valutare un lock server-side col motore di gioco.
2. **Fascia voto ≤4 rossa** (codice) vs "<4" (brief): mantenuto il codice,
   che i test dichiarano scelta ufficiale; eventuale cambio è regola di gioco.
3. Countdown della card Home aggiornato al minuto (tick esistente): un
   aggiornamento al secondo richiederebbe un timer più fitto — non necessario.

## Debito residuo

| Problema | Gravità | Impatto | Soluzione proposta | Priorità |
| --- | --- | --- | --- | --- |
| Nessun widget test sui flussi Market/Team completi (serve fake di Firebase) | media | regressioni di flusso non coperte | introdurre interfacce servizio + fake per testare MarketPage/TeamPage | media |
| Golden test assenti | bassa | drift visivo non intercettato | golden su PlayerTile/VoteBadge/StatusBanner a design stabilizzato | bassa |
| `IconButton` annidato dentro `InkWell` in PlayerTile (tap area sovrapposta) | bassa | doppio feedback in rari casi | separare zona azioni dal tap riga | bassa |
| Home su desktop resta colonna singola (max 720) | bassa | spazio non sfruttato su >1440 | griglia 2 colonne per approfondimenti | bassa |
| `errori.txt` non tracciato nel worktree principale | info | — | decisione dell'utente | — |

## Integrazione successiva con il lavoro di Codex

- Worktree Claude: `C:/Users/gabri/FYPUSer/fyp-claude-ui`;
  branch `feature/claude-professional-ui-ux-redesign`; base `457ca2c` (= main
  = origin/main alla partenza).
- Aree modificate: TUTTA la UI (`lib/features/**`, `lib/core/theme|layout|widgets`,
  router shell, main), più `.gitignore`, `CLAUDE.md`, `.claude/settings.json`,
  test, docs. Business logic solo riformattata (v. sopra).
- File a maggior rischio conflitto con un audit parallelo: `team_page.dart`,
  `market_players_page.dart`, `home_dashboard.dart`, `app_colors.dart`,
  qualunque file toccato da `dart format` (praticamente tutti).
- Worktree potenzialmente in uso da Codex: `.claude/worktrees/formazione-ux`
  (branch `claude/unifica-finestra-card`) — NON toccato.
- Dopo il merge ripetere: `dart format .`, `flutter analyze`, `flutter test`,
  build web; ricontrollare Formazione end-to-end e la scala voti.
- Ordine consigliato: 1) integrare l'audit di Codex su main, 2) rebase/merge di
  questo branch A CURA DELL'UTENTE, 3) risolvere i conflitti preferendo i
  componenti condivisi del design system.
- Confermo: nessun merge/rebase/cherry-pick da branch di Codex; nessun altro
  worktree modificato; nessun push eseguito; dispositivo Android fisico mai
  utilizzato.

## Proposta di commit atomici (da eseguire SOLO su autorizzazione)

```text
chore(repo): fix .gitignore malformato e ignora config locale Claude
docs(claude): istruzioni permanenti di progetto (CLAUDE.md, settings)
refactor(theme): design tokens semantici e tema Material 3 completo
feat(ui): componenti condivisi del design system (PlayerTile, VoteBadge, stati)
feat(nav): shell responsive con NavigationBar/NavigationRail
feat(formation): redesign flusso formazione con deadline visibile e guardie
feat(market): ricerca e filtri trasparenti, media punti nel listino
feat(home): dashboard con gerarchia d'azione e dettaglio giornata reale
feat(leaderboard): classifica e dettaglio utente responsive
refactor(profile): profilo a sezioni con conferme e regolamento
feat(auth): pagine auth e onboarding coerenti col prodotto
refactor(services): ScoresService e markOnboardingSeen fuori dalla UI
test(ui): widget test su componenti, stati, responsive e text scaling
docs(ui): documentazione completa del redesign (audit, sistema, report)
```
