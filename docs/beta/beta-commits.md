# Commit creati — ciclo beta readiness 2026-07-20

Nessun commit è stato pubblicato, mergiato o deployato. Entrambi i branch sono **solo locali** e attendono autorizzazione esplicita.

---

## fyp — `beta/readiness-2026-07-20`

Base: `consolidation/design-ready` @ `be3e059` · Tip: `f111360`

| SHA | Commit | Task |
|---|---|---|
| `1fde7e8` | `fix(env): rendi impossibile una build beta che punta a produzione` | BLK-02 |
| `0ab2083` | `fix(release): build release beta costruibile e firma fail-closed` | BLK-01, REL-02 |
| `5e7f652` | `fix(roster): ripristina la bozza di modifica dal campo dedicato` | BLK-04 (client) |
| `0aa2665` | `fix(market): "Salva ed esci" attende l'ack del server prima di uscire` | FUN-02 |
| `6f4458e` | `fix(lineup): congela il draft durante il salvataggio e mostra il payload server` | BLK-07 (client) |
| `f111360` | `ci(beta): copri branch, fixture e build release fail-closed` | TST-02, REL-01 |

---

## gestfyp — `beta/backend-readiness-2026-07-20`

Base: `consolidation/design-ready` @ `6c033a0` · Tip: `fe6de15`

| SHA | Commit | Task |
|---|---|---|
| `ddf89b5` | `chore(eol): forza LF nel checkout dei sorgenti` | baseline lint |
| `bc63bd0` | `fix(admin): impedisci al pannello GestFYP di scrivere in produzione` | BLK-03 |
| `be64351` | `fix(roster): separa la bozza dalla rosa confermata e congela l'idoneita'` | BLK-04 |
| `ed02a67` | `fix(rules): allowlist di schema su users e blocco di rosterCompletatoAt` | BLK-05 |
| `7b976ab` | `fix(publish): isola i record corrotti invece di abbattere la classifica` | BLK-05 (poison record) |
| `87e709c` | `fix(deadline): rendi la finestra server-authoritative e non disattivabile` | BLK-06 |
| `ff20489` | `fix(lineup): saveLineup restituisce la formazione confermata` | BLK-07 (server) |
| `a88c347` | `fix(orchestrator): lease piu' lungo del runtime, rinnovabile e con CAS` | DAT-04 |
| `1408048` | `fix(rules): nascondi la formazione corrente altrui prima della deadline` | SEC-01 |
| `2376d79` | `fix(privacy): rimuovi le entry di classifica alla cancellazione account` | SEC-05 |
| `fe6de15` | `ci(beta): copri i branch di lavoro e proteggi le credenziali` | TST-02, REL-01 |

---

## Criteri seguiti

- **Un commit per blocker.** I difetti indipendenti non sono mai stati raggruppati.
- **Test-first.** Ogni blocker riproducibile ha almeno un test scritto prima del fix e verificato rosso.
- **Nessun refactor estetico.** Nessun aggiornamento di dipendenze, nessuna modifica non collegata ai gate beta.
- **Secret scan prima di ogni commit.** Nessun file sensibile è tracciato in nessuno dei due repository.
- **Redesign UI/UX non toccato.** `C:\Users\gabri\FYPUSer\fyp-ui-redesign` e gli altri worktree sono rimasti intatti.

## Stato di pubblicazione

| Azione | Stato |
|---|---|
| Push remoto | **non eseguito** — richiede autorizzazione |
| Pull request | **non aperta** |
| Merge su `main` | **non eseguito** — vietato senza nuovo ordine |
| Deploy Firebase | **non eseguito** |
| Play Console | **non usata** |
| Invito tester | **non effettuato** |
