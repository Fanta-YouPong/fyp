# Audit di coerenza col regolamento — fyp

Fonte di verità disponibile nel repo: `FypRules` (vincoli), `finestraSchieramento()`
(deadline), `scoreColor()` (fasce voto), testi di `MarketRegulationPage` e
`OnboardingPage` (regolamento mostrato all'utente). Non esiste un documento
"regolamento.md" separato nel repo: il testo utente in-app è l'unico riferimento.

## Verifiche superate (codice ↔ regolamento coerenti)

| Regola | Codice | Esito |
| --- | --- | --- |
| Budget 350 CR | `FypRules.maxBudget = 350` + onboarding "Hai 350 Crediti" | OK |
| Rosa 25 (3/7/10/5) | `rosterCategoryLimits {1:3, 2:7, 3:10, 4:5}` (somma 25) | OK |
| 11 titolari = 5 di 1ª/2ª + 6 di 3ª/4ª | `FypRules` + `LineupDraft.isLineupValid` | OK |
| Panchina 5 ordinata | `maxPanchina = 5` + ReorderableListView + salvataggio ordinato | OK |
| Blocco 15' prima dell'inizio | `kAnticipoBlocco = 15min` + testo regolamento "fino a 15 minuti prima" | OK |
| Riapertura a fine giornata | `prossimaApertura = dataFine ?? dataInizio` | OK |
| Fasce voto (rosso ≤4 … verde scuro ≥10, SV grigio) | `scoreColor()` con test dedicati | OK (vedi nota 1) |
| Validazione server-authoritative | callable `saveRoster`/`saveLineup`; client solo UX | OK |
| Voto politico 4 / sostituzioni | `ScoreDetail.sostituito`/`votoPolitico` (calcolo lato server) | OK (client sola lettura) |

Nota 1 — Il brief del redesign indica "voto <4 rosso, 4–6 arancione"; il codice usa
`<=4` rosso (confine 4.0 incluso nel rosso), con test espliciti che lo dichiarano
scelta dell'utente. Si mantiene il comportamento del codice (fonte di verità);
solo-UI, nessuna azione.

## Problemi rilevati

### R1 — Dati mock in produzione (potenziale bug / problema di dati)

`LastMatchdayPage` mostra 5 giocatori finti hard-coded ("Dati mockati temporanei"),
mentre la card che la apre mostra il punteggio REALE da `users/{uid}/scores`.
L'utente vede un totale vero e un dettaglio falso.

- Classificazione: **potenziale bug (dati)** — ma i dati reali esistono già
  (`GiornataScoreModel.dettaglio` + nomi giocatori recuperabili con
  `fetchPlayersByIds`). Sostituire il mock con il dettaglio reale è lettura di
  dati già autorizzati dalle rules (il client legge già `scores`).
- Azione nel redesign: ricostruita la pagina sul dettaglio reale dello score
  (stessi dati della card). Nessuna modifica a struttura Firestore o regole.

### R2 — Countdown "In corso" fuorviante (solo UI)

In `NextMatchdayCard`, a finestra chiusa il chip countdown mostra "In corso" anche
quando la giornata non è ancora iniziata (finestra chiusa nei 15' precedenti
l'inizio). Solo microcopy: da correggere in redesign.

### R3 — Testo panchina "Fino a 5 sostituti" vs validazione "esattamente 5" (solo UX)

`AddCta` recita "Fino a ${maxPanchina} sostituti", ma `isLineupValid` richiede
panchina completa (esattamente 5) per salvare. Il microcopy suggerisce opzionalità
inesistente. Da riallineare ("Scegli i 5 sostituti in ordine di subentro").

### R4 — `punteggioMedio` come "voto" (dubbio da chiarire, non bloccante)

`UserDetailSheet` e `TeamSummaryPage` mostrano `player.punteggioMedio` con la scala
voti. È il punteggio medio stagionale del giocatore, non il voto della giornata:
semanticamente corretto finché l'etichetta lo chiarisce. Il redesign etichetta
il badge come "Media" dove il contesto non è ovvio. `TopPlayersSlider` invece
mostra SEMPRE "SV" fisso anche quando `punteggioMedio > 0` esiste: incoerenza
solo-UI, da correggere usando lo stesso dato delle altre viste.

### R5 — Onboarding scrive Firestore direttamente dalla UI (solo tecnico)

`OnboardingPage._completeOnboarding` scrive `users/{uid}.hasSeenOnboarding` con
`FirebaseFirestore` diretto in pagina, unico caso del genere (il resto passa dai
servizi). Nessun impatto regole (campo già scrivibile dal client); nel redesign
la scrittura viene spostata in `AuthService` per coerenza architetturale, stesso
identico campo e valore.

### R6 — Fail-open della finestra senza calendario (documentato, nessuna azione)

Senza giornate future la finestra risulta APERTA per scelta esplicita (commento nel
codice: il lock server-side arriverà col motore di gioco). È una decisione di
prodotto già presa: il redesign non la altera; la UI continua a mostrare lo stato
in modo comprensibile.

## Modifiche che RICHIEDEREBBERO approvazione (non eseguite)

Nessuna necessaria per il redesign. Restano fuori perimetro e non toccate:
struttura Firestore, Security Rules, callable, calcolo punteggi, deadline,
vincoli rosa/formazione, autenticazione.
