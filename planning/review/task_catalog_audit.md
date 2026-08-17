# Audit indipendente del catalogo task FantaYouPong

**Cutoff degli artefatti Claude:** 4 agosto 2026, 12:27:23 CEST  
**Branch/worktree audit:** `audit/task-catalog-independent` / worktree separato  
**Codice auditato:** `fyp@fbccad0`, `gestfyp@720deb5`  
**Esito:** **NO-GO** sia per il campione di cinque issue sia per il catalogo completo.

## 1. Esito complessivo

Il catalogo finale è **strutturalmente completo ma non importabile in sicurezza**. Contiene 203 elementi (12 Epic, 40 Feature, 14 Decisioni, 93 Task, 4 Ricerche, 2 Bug, 15 Operazioni, 14 Documentazioni, 9 Test), rappresenta tutti i 128 `roadmap_id`, passa `build_catalog.py --check`, e JSON/CSV hanno 203 ID uguali senza mismatch nei campi verificati.

Il NO-GO deriva dall'audit semantico e dall'importer: non usa GitHub Projects, non applica campi/parent/dipendenze, può creare duplicati se la ricerca fallisce, può sovrascrivere body manuali, e il rollback può chiudere issue preesistenti. Inoltre le sole tre P0 marcate `Pronta per implementazione` hanno uno stato CI falso perché derivato da un checkout `fyp` obsoleto.

La baseline del client è sana ma non equivale a prontezza per il lancio: sul commit corrente `flutter test` passa **557/557**. I blocchi reali restano pagamento/entitlement assente, formula atleta reale assente, deadline errata, sito assente, mini assenti, sicurezza/restore incompleti e decisioni di prodotto aperte.

### Ambito e limiti

- Il DOCX richiesto non era presente. Ho auditato `FYP_Roadmap_Definitiva_Lancio_Pubblico_2026.md`, derivata Markdown che dichiara di consolidare i tre handoff. Il confronto col DOCX va ripetuto quando l'originale è disponibile.
- `C:\Users\gabri\FYP\WEB` è vuota: nessun repository sito è auditabile.
- Non ho interrogato o modificato GitHub remoto; `gh` non è installato. I log Claude mostrano due tentativi apply fermati da guard/preflight, quindi nessuna mutazione remota è avvenuta.
- Non ho eseguito push, merge, deploy, migrazioni, cancellazioni o modifiche di produzione.

## 2. Top 20 problemi ordinati per severità

| # | Sev. | Problema | Impatto |
|---:|:---:|---|---|
| 1 | Critica | L'importer non importa Project, campi, parent o dipendenze | Crea issue isolate, non il sistema richiesto |
| 2 | Critica | Search error degradato a create | Possibili duplicati dopo rete/auth/rate limit |
| 3 | Critica | Scoring squadra scambiato per formula reale del voto atleta | Rischio di chiudere un gate sportivo su voti finti |
| 4 | Critica | Signup Firebase libero prima del pagamento | Bypass diretto del modello paid claim/entitlement |
| 5 | Critica | Deadline codice 15 minuti, requisito definitivo 60 | Formazioni accettate 45 minuti oltre il limite |
| 6 | Critica | Voti sintetici collegati alla pipeline senza fail-closed production | Classifiche ufficiali potenzialmente basate su dati finti |
| 7 | Critica | Rollback usa anche issue preesistenti | Può chiudere issue canoniche già revisionate |
| 8 | Alta | FYP-GOV-009 afferma falsamente che un Project personale non è trasferibile | Decisione ownership influenzata da un costo inesistente |
| 9 | Alta | 55 archi non reciproci e tre P0 bloccate da P1 | Project/grafo incoerente pur col validator verde |
| 10 | Alta | Provisioning “atomico” Auth+Firestore ambiguo e accoppiato al credito CAL | Semantica impossibile e ciclo PAY↔CAL |
| 11 | Alta | Issue Form multi-tipo sempre etichettato `[TASK]`/`fyp:task` | Gerarchia e automazioni errate alla creazione |
| 12 | Alta | `Closes #` + `closed→Completed` bypassa la review evidenze | Task completate senza DoD verificata |
| 13 | Alta | Marker-only e body senza delimitatori non preservato | Duplicazione o perdita di testo manuale |
| 14 | Alta | Push su `gestfyp/main` fa deploy beta reale | Una modifica planning può toccare un ambiente reale |
| 15 | Alta | Mini-classifiche assenti; AP-01/AP-03 aperte | Un agente inventerebbe regole sportive |
| 16 | Alta | App Check enforcement spento | Client non attestati possono raggiungere callable |
| 17 | Alta | Backup/restore provato solo in beta, senza verbale restore | Ripristinabilità production non dimostrata |
| 18 | Alta | Le sole tre P0 “Pronte per implementazione” hanno premesse CI false | Primo campione AI già stale |
| 19 | Alta | Delete account elimina Auth ma non dimostra anonimizzazione storico | Dati orfani o ancora identificabili |
| 20 | Alta | Rollback manca in 133/137 voci actionable | Agenti senza piano di ripristino |

Il dettaglio machine-readable, con evidenze e remediation, è in `task_catalog_findings.json` (`findings`).

## 3. Matrice di copertura e copertura per area

`coverage_matrix.csv` contiene **168 righe**:

- 128 requisiti P0/P1/P2 della roadmap §10;
- 13 decisioni aperte della roadmap §15.1;
- 12 decisioni O-PAY, 4 AP calendario e 11 OA sito.

La matrice finale mostra **120 requisiti coperti strutturalmente** e **48 decisioni ancora aperte** (8 GOV del backlog + 40 righe decisionali/alias cross-source). Nessun requisito del backlog è assente a livello ID; questo non equivale a correttezza semantica o AI readiness.

| Area | Requisiti roadmap | Rappresentati nel draft | Importabili | Valutazione |
|---|---:|---:|---:|---|
| GOV P0 | 8 | 8 Decisioni | 8 | Aperte; priorità/grafo errati |
| PAY P0 | 15 | 15, in 17 Task | 15 | Coperto; alcuni split/deps da correggere |
| CAL P0 | 8 | 8, in 10 Task | 8 | Coperto; CAL-008 stato errato |
| SCO P0 | 10 | 10, in 12 voci | 10 | Coperto; formula atleta conflata |
| CORE P0 | 5 | 5, più Bug audit | 5 | Coperto; evidenze su checkout stale |
| WEB P0 | 7 | 7 | 7 | Coperto; repo sito ancora inesistente |
| LEG P0 | 6 | 6 | 6 | Coperto |
| SEC P0 | 6 | 6, in 8 Task | 6 | Coperto; 55 archi globali non reciproci |
| TEST P0 | 6 | 6, in 10 voci | 6 | Coperto; tre ready errate |
| LAUNCH P0 | 5 | 5 | 5 | Coperto |
| P1 | 37 | 37 | 37 | Coperto; stato generico/non AI-ready |
| P2 | 15 | 15 | 15 | Coperto; stato generico/non AI-ready |

### Difetto strutturale del validatore

`planning/build_catalog.py:364-451` valida vocabolari, parent, sezioni e cicli. Il risultato finale è verde e i 128 ID sono presenti, ma il validatore non:

- richiede esattamente i 128 ID roadmap;
- vieta `roadmap_id` mancanti o duplicati senza uno `split_group` dichiarato;
- riconcilia decisioni equivalenti tra roadmap e handoff;
- verifica reciprocità `blocks`/`blocked_by`;
- verifica coerenza priorità, milestone e repository;
- rileva duplicati semantici.

Una versione precedente dello stesso sorgente con 52 soli Epic/Feature e zero Task restituiva `OK — 52 elementi validi`: prova concreta che la copertura attuale è accidentale, non un'invariante. Nel JSON finale esistono inoltre **55 mismatch di reciprocità** e tre P0 bloccate da P1 senza che il check fallisca.

Altri indicatori di qualità: 144/203 elementi risultano P0 perché tutti i contenitori ereditano il default P0, inclusa la Feature stretch post-lancio; 52 voci P1/P2 hanno stato corrente generico “non verificato in dettaglio”; 133/137 voci actionable non esplicitano rollback. Nessuna voce è inizialmente `Completata`, quindi il catalogo non commette il difetto di dichiarare completato senza evidenze.

Le 18 sezioni sono formalmente non vuote in tutte le voci, ma i default mascherano qualità insufficiente: 125 procedure iniziano col generico “mappare i componenti”, 41 rischi sono boilerplate, e i test sono scelti solo dal repository primario. Una task cross-repo primaria `gestfyp` esegue test nel checkout `gestfyp` ma non i test `fyp`, e viceversa. Quindi non risultano sezioni “mancanti”, ma esistono stato/test/rischio non specifici e criteri non sufficienti per il prompt minimo.

## 4. Requisiti assenti e confronto col codice

**Requisiti assenti dal catalogo per ID: nessuno.** Requisiti assenti nel codice: 33 P0; requisiti solo parziali: 31 P0. Le assenze semantiche più gravi sono pagamento/entitlement, sito, mini, formula atleta reale, E2E commerciale e release production.

Il confronto completo per tutte le **76 P0** è in `task_catalog_findings.json` (`p0_code_comparison`). Distribuzione:

| Stato codice | Conteggio |
|---|---:|
| Implementata | 1 |
| Parziale | 31 |
| Assente | 33 |
| Obsoleta | 1 |
| Non verificabile | 10 |

L'unica P0 classificata implementata è `P0-CAL-08` (44 tardivo generale), con una riserva: le mini non esistono, quindi “zero nelle mini” non è ancora esercitabile. `P0-CAL-04` è obsoleta perché implementa 15 minuti invece di 60.

### Verifiche minime richieste dalla missione

| Area | Stato | Evidenza concreta |
|---|---|---|
| Pagamento/entitlement | Assente | Zero Stripe, paid claim, entitlement; `fyp/lib/core/services/auth_service.dart:74` crea Auth liberamente |
| Calendario/scoring | Parziale/obsoleto | Modello beta presente; `lineup_window.js:76` usa 15m; formula atleta reale assente |
| 44 punti | Parziale | `functions/scoring.js:28,56` NO_LINEUP; `functions/phases/calcolo.js:65-73` late credit |
| Mini-classifiche | Assente | Nessuna implementazione; AP-01/AP-03 aperte |
| Mercato | Parziale | `market_service.dart:77` timeout callable; letture Firestore e tre await BLoC possono restare pending |
| Sito/news | Assente | cartella WEB vuota; news dichiarate fuori v1 in `fyp/docs/AI_CONTEXT.md:100` |
| UI/UX | Parziale | molte schermate esistono, ma `fyp/docs/AI_CONTEXT.md:124-125` segnala test assenti su Profile/Login/Register/Calendar/Home |
| Profilo/privacy | Parziale | profilo e link legal presenti; `auth_service.dart:187-195` elimina Auth senza workflow anonimizzazione |
| Loading | Sostanzialmente implementato | `fyp_loader_spec.dart:132-142`, `bootstrap_gate.dart:62`, `app_prefetch.dart:162` + test bootstrap/loader |
| Sicurezza | Parziale | Rules/test maturi; App Check enforcement false (`docs/app-check.md:36-37`) |
| Amministrazione | Parziale | admin roles/audit/correzioni presenti; entitlement panel assente |
| Backup/rollback | Parziale | runbook beta, dry-run e set idempotente; restore production non provato |
| QA/store | Parziale/assente | 557 test Flutter verdi; E2E commerciale, device matrix e pacchetto store assenti |
| Leghe private/H2H | Correttamente post-P0 | `fyp/docs/AI_CONTEXT.md:100` le pone fuori v1; roadmap P1/P2. Non promuoverle prima dei P0 verdi |

## 5. Contraddizioni tra fonti

| Contraddizione | Fonte A | Fonte B | Esito audit |
|---|---|---|---|
| Account solo dopo pagamento vs signup libero | Handoff pagamento:392; Roadmap §4.1/PAY-02 | `auth_service.dart:65-100`, `register_page.dart` | Codice non conforme |
| Deadline 60m vs 15m | Handoff CAL-07:97; Roadmap CAL-04 | `lineup_window.js:76`, `import_fantagiornate.js:107-111` | Codice obsoleto |
| Formula atleta aperta/assente vs “già implementata” | Roadmap GOV-05; `gestfyp/docs/AI_CONTEXT.md:35-51` | `catalog_data.py:421-451`; pre-report:200-206 | Catalogo errato |
| Nessun random/synthetic production vs pipeline synthetic | Roadmap SCO-08 | `votes_gen.js`, `phases/votes.js` | Bloccante |
| Project personale “non trasferibile” | `catalog_data.py:560-570` | [GitHub Docs — Moving your work to an organization](https://docs.github.com/en/account-and-profile/how-tos/account-management/moving-your-work-to-an-organization) | Affermazione Claude falsa |
| CI fyp solo main/no build vs configurazione corrente | pre-report:117 | `fyp/.github/workflows/ci.yml:7-9,83-129` | Audit Claude stale |
| Password recovery da decidere/P2 vs reset già esposto | O-PAY-010; Roadmap P2-PAY-02 | `auth_service.dart:178-180`, `forgot_password_page.dart` | Decisione incorporata nel codice |
| Loading da costruire vs loader/bootstrap già presenti | Roadmap P1-LOAD | `fyp_loader_spec.dart`, `bootstrap_gate.dart`, test | Catalogo deve verificare, non duplicare |
| Sito necessario vs repo assente | Roadmap §7/P0-WEB | `C:\Users\gabri\FYP\WEB` vuota | P0 assenti/non assegnabili |
| No deploy automatico desiderato vs deploy beta su main | Divieti operativi/task standard | `deploy-beta-hosting.yml:18-27` | Rischio integrazione |

Nessuna contraddizione è stata “risolta” scegliendo al posto del prodotto.

## 6. Duplicati e task da unificare

Il catalogo ha 203 ID unici e nessun titolo duplicato dopo normalizzazione semplice. Sette `roadmap_id` sono mappati 1:N: PAY-02, PAY-08, CAL-02, SCO-03, SEC-01 e TEST-02 sono split sostanzialmente motivati; GOV-05 contiene invece una Decisione e una Ricerca basata sulla falsa premessa “formula già implementata”. Restano queste sovrapposizioni semantiche:

- `P0-PAY-10`, `P0-TEST-03` e i criteri concurrency di PAY-05..09: rendere PAY-10 una matrice Test, non una terza implementazione.
- `P0-PAY-15` e `P0-LAUNCH-03`: unificare pacchetto reviewer/store; separare solo l'eventuale callable `admin_grant`.
- `P0-WEB-02` ingloba news, regolamento e legal già coperti da WEB-06/07 e LEG-02..04: limitarla a shell/navigation/composizione.
- 13 decisioni roadmap, 12 O-PAY, 4 AP e 11 OA si sovrappongono per sostanza: creare decisioni canoniche con alias di fonte, non 40 issue.
- CORE-01/02/03 non sono duplicati se ordinati tracing→fix→performance; con le dipendenze roadmap attuali il tracing viene dopo il fix ed è incoerente.

## 7. Task da dividere

Priorità di split:

1. `FYP-GOV-013`: provider email e registrar sono due decisioni.
2. `FYP-PAY-002`: API/storage backend e form nel repo sito.
3. `FYP-PAY-008B`: Auth idempotente, transazione Firestore, bootstrap rosa, resume/compensazioni.
4. `FYP-PAY-009`: Rules e callable Functions.
5. `FYP-PAY-011`: refund, dispute/sospensione, riattivazione.
6. `FYP-PAY-013`: callable/RBAC/audit e UI admin.
7. `FYP-PAY-014`: preparazione AI-safe e cancellazione umana autorizzata.
8. `P0-CAL-02`: ingest raw, normalize, diff/approve, import.
9. `P0-SCO-09`: aggregazione, UI/projection, badge/premi.
10. `P0-WEB-02`: repo/shell, contenuti pubblici, legal/assistenza.
11. `P0-SEC-05`: policy backup, automazione, prova restore.
12. `P0-TEST-02`: E2E commerciale ed E2E sportivo.
13. `P0-LAUNCH-01`: Firebase, Stripe, email, dominio, signing/store.

La patch machine-readable propone ID e confini in `task_catalog_patch.json`.

## 8. Decisioni irrisolte

Restano aperte almeno:

- qualificazione fiscale/contrattuale e rimborsi;
- conformità store Stripe esterno e piano B;
- prezzi, finestre, timezone e ultima data;
- under 18;
- formula del voto atleta/scoring v1;
- fonte/formato/parser FITeT;
- 44 NO_LINEUP nelle mini;
- terzo tie-break mini;
- carry-forward di formazione invalida;
- giornata annullata e late credit;
- provider email e registrar;
- versioni OS/device;
- data di lancio e stop criteria;
- password recovery;
- retention backup/contabile;
- staging/redazione/legale sito;
- manutenzione post-lancio.

`FYP-GOV-011` è P1 ma blocca `FYP-SCO-009` P0; `FYP-GOV-013` è P1 e non codifica i blocchi verso OTP/email P0. Entrambe vanno riallineate o accompagnate da un waiver di prodotto scritto.

## 9. Dipendenze errate e cicli

Il grafo finale è aciclico secondo il DFS del generatore, quindi **non risultano cicli espliciti**. Non è però coerente: 55 archi non sono reciproci tra `blocks` e `blocked_by`, e tre P0 dipendono da P1. Problemi principali:

- `FYP-GOV-005`: il testo elenca molte task bloccate, il campo `blocks` solo `FYP-SCO-015`.
- `FYP-GOV-008`: manca `blocked_by` GOV-001..007.
- `FYP-PAY-003`: manca il gate provider email.
- `FYP-PAY-006`: il test “un solo paid claim” appartiene anche a PAY-007.
- `FYP-PAY-008B`: il late credit va emesso post-provisioning; aggiungere CAL-008 come dipendenza creerebbe PAY↔CAL.
- `FYP-PAY-008C`: cita la rimozione signup libero ma non la codifica nel grafo.
- `P0-CORE-02`: il tracing deve precedere CORE-01, non dipenderne.
- `P0-LAUNCH-05: Tutti P0` include se stessa se tradotto letteralmente: self-cycle.
- `P0-LAUNCH-01: Gate chiusi/P0 completi` può ciclare con SEC-05/LAUNCH-02; servono ID espliciti.

Il validatore ha DFS per i cicli, ma non verifica reciprocità, priorità o dipendenze descritte solo nel testo.

## 10. Repository errati

Il loop Feature (`planning/catalog_data.py:218-222`) assegna tutte le Feature a `gestfyp`+`fyp`, primario `gestfyp`. È semanticamente errato:

- WEB-01..04 → `fyp-web (da creare)` o `nessuno` per dominio/decisioni;
- UX/LOAD → `fyp`;
- decisioni → `nessuno` con valore controllato, non `nessuno (processo/decisione)`;
- PAY-002 → split `gestfyp`/`fyp-web`;
- PAY-015 → release/operazione, non primariamente `gestfyp`;
- backend/scoring/calendar/admin → `gestfyp`;
- client/profilo/market/UI → `fyp`.

Il catalogo deve distinguere “repository coinvolti” da “repository primario”; il form manuale oggi non raccoglie il secondo.

## 11. Simulazione agenti AI — P0 non AI-ready

Nessuna Issue `#N` esiste ancora. Con il solo prompt `Lavora sulla GitHub Issue #N.` un agente non può determinare il repository senza contesto (i numeri sono per-repo). Ho simulato 17 P0 usando i body del catalogo finale; il CSV riporta gli ID effettivi. Nessuna delle 17 è pienamente pronta e le sole tre P0 globalmente marcate `Pronta per implementazione` (TEST-001/007/008) hanno premesse CI stale.

| P0 | Info sufficienti? | Decisione che potrebbe inventare | Scope creep principale | Correzione |
|---|---|---|---|---|
| GOV-05 | No | Formula atleta = scoring squadra esistente | Parser+ledger+mini | Correggere stato e bloccare SCO |
| PAY-03 | Parziale | Provider/schema OTP; storage in chiaro | Onboarding completo | Contratto API/hash/rate-limit/test/rollback |
| PAY-06 | No | Eventi/transizioni Stripe | Claim+entitlement+reconcile | Raw body, eventi, DLQ, test isolato/integrato |
| PAY-08 | No | “Atomicità” cross-service | Riscrittura auth completa | Split Auth/Firestore/compensazioni/UI |
| CAL-02 | No | Scraping vs CSV e mapping | Costruire anche giornate/scoring | Bloccare GOV-06; split ingest/diff/import |
| CAL-04 | Parziale | Cambiare solo la costante | Rifare finestra/UI | Migrazione 15→60, config e boundary test |
| CAL-05 | No | Sostituzioni per rosa invalida | Scoring+mini | Chiudere AP-02; split snapshot/NO_LINEUP |
| SCO-03 | No | Usare voti SHA-256 come reali | Import+ledger+UI | Formula approvata e motore puro soltanto |
| SCO-08 | Parziale | Lasciare fallback synthetic | Riscrivere scoring | Fail-closed prod e test CI |
| SCO-09 | No | 44 nelle mini/tie-break | Leghe/H2H | Chiudere AP-01/AP-03; split backend/client |
| CORE-01 | No | Timeout casuali/refactor BLoC | Refactor mercato intero | Prima tracing e riproduzione, poi fix |
| CORE-05 | No | Quali dati cancellare | Privacy+profilo interi | Policy retention, callable e anon separati |
| WEB-02 | No | Next.js come decisione definitiva | Email+CMS+Stripe+legal | Repo prima; split shell/contenuti/funnel |
| SEC-03 | Parziale | Enforcement globale immediato | Rules/RBAC | Canary beta, soglie e rollback |
| SEC-05 | No | Promuovere runbook beta a prod | Osservabilità intera | RTO/RPO, target isolato, verbale restore |
| TEST-02 | No | E2E con confini mockati | Tutti i test P0 | Due journey, fixture/oracle/cleanup |
| LAUNCH-02 | No | Eseguire migrazione/restore prod | Creare ambiente/deploy | Solo piano+dry-run; apply umano separato |

## 12. Audit del generatore, importer e sicurezza

### Generatore locale

`planning/build_catalog.py` non usa rete, token o API remote. Scrive solo JSON/CSV locali; `--check` è read-only. Ha un marker stabile (`:219`) e controllo cicli, ma non copertura, reciprocità, semantica duplicati o coerenza repo/priorità.

### Importer

L'importer è presente, ma fallisce i controlli fondamentali:

| Controllo | Stato |
|---|---|
| Dry-run predefinito | Coperto; senza flag simula. Senza `gh` è però una simulazione locale parziale |
| Apply esplicito | **Fallito**: `APPLY_GITHUB_PROJECTS=true` abilita scrittura senza `--apply` |
| Marker stabile | Coperto |
| Ricerca/dedup | **Fallito**: marker-only; search error viene ignorato e può seguire create |
| Errori/retry | Parziale: retry 3/backoff; search failure degradato; nessun resume journal |
| Log | Parziale: JSON e regex redaction; non ricorsiva e non copre `github_pat_` |
| Rollback | **Fallito**: può chiudere issue preesistenti; non rimuove realmente item Project |
| Issue estranee/manuali | **Fallito/parziale**: body senza delimitatori viene sovrascritto |
| Parent/dipendenze | **Fallito**: `link_relations` stampa/logga, non applica commenti o relazioni native |
| Campi Project | **Fallito**: nessuna GraphQL/API Project; il titolo è solo stampato |
| Label/milestone | **Fallito**: non crea/verifica label; sugli update non le riallinea; milestone non applicate |
| Stop dopo cinque | **Fallito**: `--only --apply` bypassa; `--confirm-full` non prova sample revisionato |
| Rilancio sicuro | **Fallito** per search failure, marker-only e rollback non discriminante |

Contratto minimo proposto:

- dry-run predefinito, `--apply` unico modo di scrittura;
- nel primo apply massimo cinque non aggirabile da `--only` o variabili ambiente;
- token solo da ambiente/`gh auth`, mai CLI/log;
- marker + catalog ID + registry locale; stop su match multipli;
- create-only default; update con flag e allowlist;
- backoff per 429/5xx e journal di resume;
- rollback basato su `newly_created`, mai su issue preesistenti;
- parent/dependency in seconda fase dopo mapping numeri issue;
- vera fase Project v2: create/find Project, add item, campi, parent e dipendenze idempotenti;
- receipt del campione revisionato prima del full apply; log JSON redatto ricorsivamente.

I log `import-20260804-122427-apply.json` e `...122428-apply.json` mostrano rispettivamente guard rifiutato e preflight fallito per `gh` assente: **nessuna modifica remota è avvenuta**.

### Template e workflow

- `fyp-task.yml` ha buone 18 sezioni, ma manca rollback, parent e repository primario; multi-tipo con label fissa errata.
- `fyp-bug.yml` non esplicita fuori perimetro/rollback.
- `fyp-decision.yml` separa correttamente decisione e implementazione.
- I template esistono solo come file non tracciati in `gestfyp`, non in `fyp`.
- Nessun template espone token.
- `deploy-beta-hosting.yml` usa `contents: read` e secrets tramite espressioni, senza evidenza di stampa del valore; tuttavia il deploy automatico su `main` è un rischio e `FirebaseExtended/action-hosting-deploy@v0` non è pinato a SHA.

## 13. Rischi dell'importazione e patch proposta

Rischi principali:

1. nessun Project/campo/parent/dipendenza viene applicato;
2. search error o marker rimosso può creare duplicati;
3. rollback può chiudere issue preesistenti;
4. body manuale senza delimitatori può essere sovrascritto;
5. `--only`/env possono aggirare il campione o l'apply esplicito;
6. task create nel repo sbagliato, in particolare sito/decisioni;
7. 55 archi non reciproci e tre P0 bloccate da P1;
8. chiusura/Completed automatica senza evidenze;
9. descrizioni stale che inducono agenti a modifiche errate;
10. deploy beta attivato al merge di soli file planning/template.

`task_catalog_patch.json` contiene 35 operazioni proposte, **non applicabili automaticamente**: regole di validazione, correzioni fattuali, split/merge, dipendenze, repository, form, importer/Project, completion workflow e hardening deploy. La patch non prende decisioni di prodotto.

## 14. Go/No-Go

### Importare cinque issue: **NO-GO**

Catalogo e importer ora esistono, ma il campione non deve partire: FYP-GOV-005 contiene una premessa falsa, l'importer non crea Project/relazioni, search failure può duplicare, il rollback non discrimina issue nuove e il guard a cinque è aggirabile.

Rivalutare solo quando:

- JSON/CSV rigenerati dopo le patch hanno hash stabile e validator esteso verde;
- l'importer passa test sandbox su issue, Project fields, relazioni, body manuali, retry e rollback;
- F-003, F-008, F-009, F-010, F-011, F-012 e F-013 sono risolti;
- il campione contiene solo decisioni o task read-only/non-prod;
- l'apply si ferma automaticamente dopo cinque, non è attivabile via env e produce un receipt da approvare.

Campione consigliato **dopo** le correzioni: GOV-001, GOV-002, GOV-003, GOV-005 corretto e GOV-006. Sono decisioni, non implementazioni o operazioni distruttive.

### Importare il catalogo completo: **NO-GO**

Rivalutare solo dopo:

- review positiva del campione di cinque;
- copertura dimostrata di tutti i 128 ID e riconciliazione delle 40 decisioni cross-source;
- grafo aciclico, reciproco e senza inversioni non approvate;
- ogni P0 AI-ready oppure `Non pronta` con una Decisione bloccante esplicita;
- resume e rollback provati in sandbox;
- impossibilità che modifiche solo planning/template attivino deploy;
- nuova simulazione AI sui body finali e numeri issue reali del campione.

### Controlli da ripetere prima di qualsiasi import

1. Congelare i nuovi hash dopo le correzioni.
2. Ripetere JSON↔CSV (al cutoff: 203/203 ID uguali) e body Markdown.
3. Ricalcolare la matrice 128+40 (al cutoff: 120 coperti, 48 decisioni aperte).
4. Eseguire duplicate detection semantica e cardinalità degli split.
5. Validare parent, reciprocità, priorità, milestone, repository e cicli.
6. Dry-run senza token su issue preesistenti, marker rimosso e match multipli.
7. Simulare 429/5xx, crash a metà e resume.
8. Provare stop a cinque e rollback in sandbox.
9. Verificare che nessuna issue estranea venga aggiornata/chiusa.
10. Ripetere le 17 simulazioni AI.

---

Artefatti collegati:

- `task_catalog_findings.json`: evidenze, 20 finding, confronto di tutte le 76 P0 e checklist importer;
- `task_catalog_patch.json`: patch proposta non eseguibile automaticamente;
- `coverage_matrix.csv`: 128 requisiti + 40 decisioni;
- `p0_ai_readiness.csv`: 17 simulazioni P0.
