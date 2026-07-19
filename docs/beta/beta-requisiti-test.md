# Matrice requisito → test

Copre le regole **effettivamente applicabili** a questa beta tecnica. Le regole del regolamento non implementate sono elencate a parte: non sono coperte da test perché non sono implementate, e fingere il contrario renderebbe la matrice inutile.

> Il regolamento (`REGOLAMENTO_FYP_2627_v1.0.docx`) era marcato "bozza per approvazione" nell'audit e **non è presente su questa macchina**. I riferimenti §x sono quelli citati dall'audit, non una verifica diretta del documento.

---

## Regole applicate e coperte

| Regola | Requisito | Dove è implementata | Test |
|---|---|---|---|
| §7 | Rosa di 25 giocatori | `validators.js`, `MarketDraft` | `validators.test.js`, `market_draft_test.dart` |
| §7 | Ripartizione 3/7/10/5 per categoria | `FYP_RULES.rosterCategoryLimits` | `validators.test.js` (18 casi) |
| §7 | Budget massimo 350 | `validateRoster` | `validators.test.js` |
| §7 | Rosa confermata immutabile a mercato chiuso | `planRosterSave` | `roster_save_plan.test.js` |
| §7 | La modifica non invalida la rosa attiva | `planRosterSave` + transazione | `roster_save_plan.test.js` |
| §8 | 11 titolari = 5 (cat. 1/2) + 6 (cat. 3/4) | `validateLineup`, `LineupDraft` | `validators.test.js`, `lineup_draft_test.dart` |
| §8 | Panchina esattamente 5, ordinata | `validateLineup` | `validators.test.js`, `lineup_bloc_test.dart` |
| §8 | Deadline server-authoritative | `finestraSchieramento` + `deadlineEnforced` | `lineup_window_strict.test.js` (T−1/T/T+1) |
| §8 | Deadline = `dataInizio − 15min` se non impostata | `lineup_window.js` | `lineup_window_strict.test.js` |
| §8.7 | Nessuna formazione ⇒ voto d'ufficio 44 | `scoring.js` | `scoring.test.js` |
| §9 | Sostituzioni per blocco di categoria | `scoring.js` | `scoring.test.js` |
| §9 | Voto politico 4 se lo slot non è riempibile | `scoring.js` | `scoring.test.js` |
| §5.4 | Cancellazione completa dei dati | `cleanupUserData` + `user_cleanup.js` | `user_cleanup.test.js` |
| §13 | Dense ranking (1,1,2,3) | `dense_rank.js` | `publish_pure.test.js`, `dense_rank_poison.test.js` |
| §17 | Le mutazioni admin producono audit | `admin_ops.js` + `audit.js` | `audit.test.js` (parziale, vedi sotto) |
| — | Idoneità per giornata | `eligibility.js` | `eligibility.test.js`, `roster_save_plan.test.js` |
| — | Isolamento produzione/beta | `environment.dart` (×2), `ops.js`, `_target.js` | `environment_guard_test.dart`, `production_guard_test.dart`, `script_target.test.js` |
| — | Schema profilo e campi server-owned | `firestore.rules` | `rules.test.js` (allowlist, tipi, lunghezze) |
| — | Privacy formazione pre-deadline | `firestore.rules` | `rules.test.js` |
| — | Ownership delle fasi automatiche | `orchestrator.js` | `orchestrator_lease.test.js` (11 casi) |

---

## Regole NON applicate in questa beta

Nessun test le copre, perché non c'è nulla da testare.

| Regola | Requisito | Stato | Perché |
|---|---|---|---|
| §10 | Calcolo punteggio da risultati reali | **Non implementato** | Nessuna fonte di risultati; i voti sono pseudocasuali |
| §10 | Bonus e malus | **Non implementato** | Il punteggio è la somma degli 11 slot, senza modificatori |
| §13.2 | Spareggi a parità di punti | **Non implementato** | Il rank dipende solo dal punteggio; serve una decisione di prodotto |
| §5.1 | Email verificata obbligatoria | **Non applicato** | Decisione esplicita per questa beta |
| §18 | Notifiche all'utente | **Non implementato** | Nessuna dipendenza FCM |
| §11, §12, §14 | Tornei, macro bonus, riparazione | **Non implementati** | Rinviati dalla bozza di regolamento |

---

## Copertura parziale dichiarata

| Area | Cosa è coperto | Cosa non lo è |
|---|---|---|
| §17 audit admin | Forma dell'audit, `statoComplessivo`, blocco delle write dirette su collezioni competitive | **Atomicità** fra mutazione e audit: sono commit separati, un fallimento intermedio lascia mutazioni non registrate |
| Publish | Helper puri, percorso felice su emulatore, resistenza ai record corrotti | **Fallimento a metà**: nessun test inietta un errore fra le ondate di commit |
| Concorrenza | Lease, CAS, claim concorrenti, conferme rosa concorrenti | Concorrenza reale su Firestore vero, oltre l'emulatore |

---

## Nota di metodo

Questa matrice non dichiara conformità al regolamento. Dichiara **quali regole sono implementate e verificate**, e quali no. La beta è etichettata come tecnica proprio perché il secondo elenco non è vuoto.
