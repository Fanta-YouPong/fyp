# Commit creati — ciclo beta readiness 2026-07-20

Nessun commit è stato pubblicato, mergiato o deployato. Entrambi i branch sono **solo locali** e attendono autorizzazione esplicita.

---

## fyp — `claude/beta-readiness-2026-07-20`

Base: `consolidation/design-ready` @ `be3e059` · Tip: `53be20a`

| SHA | Commit | Task |
|---|---|---|
| `3a84e11` | `fix(env): rendi impossibile una build beta che punta a produzione` | BLK-02 |
| `4a07376` | `fix(release): build release beta costruibile e firma fail-closed` | BLK-01, REL-02 |
| `2151cde` | `fix(roster): ripristina la bozza di modifica dal campo dedicato` | BLK-04 (client) |
| `0c09453` | `fix(market): "Salva ed esci" attende l'ack del server prima di uscire` | FUN-02 |
| `7d6ba91` | `fix(lineup): congela il draft durante il salvataggio e mostra il payload server` | BLK-07 (client) |
| `53be20a` | `ci(beta): copri branch, fixture e build release fail-closed` | TST-02, REL-01 |

---

## gestfyp — `claude/backend-beta-readiness-2026-07-20`

Base: `consolidation/design-ready` @ `6c033a0` · Tip: `a9b8b39`

| SHA | Commit | Task |
|---|---|---|
| `e6d515d` | `chore(eol): forza LF nel checkout dei sorgenti` | baseline lint |
| `839ec4e` | `fix(admin): impedisci al pannello GestFYP di scrivere in produzione` | BLK-03 |
| `d11531a` | `fix(roster): separa la bozza dalla rosa confermata e congela l'idoneita'` | BLK-04 |
| `ceda474` | `fix(rules): allowlist di schema su users e blocco di rosterCompletatoAt` | BLK-05 |
| `085f7fd` | `fix(publish): isola i record corrotti invece di abbattere la classifica` | BLK-05 (poison record) |
| `ec793b0` | `fix(deadline): rendi la finestra server-authoritative e non disattivabile` | BLK-06 |
| `25e7cde` | `fix(lineup): saveLineup restituisce la formazione confermata` | BLK-07 (server) |
| `246f84c` | `fix(orchestrator): lease piu' lungo del runtime, rinnovabile e con CAS` | DAT-04 |
| `fc5def7` | `fix(rules): nascondi la formazione corrente altrui prima della deadline` | SEC-01 |
| `20667b8` | `fix(privacy): rimuovi le entry di classifica alla cancellazione account` | SEC-05 |
| `a9b8b39` | `ci(beta): copri i branch di lavoro e proteggi le credenziali` | TST-02, REL-01 |

---

## Criteri seguiti

- **Un commit per blocker.** I difetti indipendenti non sono mai stati raggruppati.
- **Test-first.** Ogni blocker riproducibile ha almeno un test scritto prima del fix e verificato rosso.
- **Nessun refactor estetico.** Nessun aggiornamento di dipendenze, nessuna modifica non collegata ai gate beta.
- **Secret scan prima di ogni commit.** Nessun file sensibile è tracciato in nessuno dei due repository.
- **Redesign UI/UX non toccato.** `C:\Users\gabri\FYPUSer\fyp-claude-ui` e gli altri worktree sono rimasti intatti.

## Stato di pubblicazione

| Azione | Stato |
|---|---|
| Push remoto | **non eseguito** — richiede autorizzazione |
| Pull request | **non aperta** |
| Merge su `main` | **non eseguito** — vietato senza nuovo ordine |
| Deploy Firebase | **non eseguito** |
| Play Console | **non usata** |
| Invito tester | **non effettuato** |
