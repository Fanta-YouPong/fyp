# Regression review v2 — GitHub Issues + GitHub Projects

**Perimetro:** sole correzioni richieste dalla delta review; nessuna ripetizione dell'audit storico.  
**Scritture remote:** zero. Nessuna issue, Project, push, merge o deploy.  
**Verdetto sintetico:** la v2 migliora fail-closed, body, guard del campione, semantica scoring/44 e PR template, ma catalogo e importer restano **NO-GO**.

## 1. Baseline e snapshot analizzato

- v1: `gestfyp@92ac014193e72423abf61528c248e834fbd53eb7`, `fyp@ded7bb9bb35a14497a034c2f3319947589cac669`;
- v2 finale: `gestfyp@38af1321612a6dbc41fc1ddd86bc3e016a935c0a`, `fyp@da4d43804d97641ea641bb09f043ccfff71f4ee2`;
- commit contenuti catalogo/importer: `76e1f9547751effbbb2f3dc2a14254d936eddec0`; il commit successivo aggiunge il manifest;
- archivi locali da `git archive`: gestfyp SHA-256 `2FCEDE64530D69F454C28D7B73BCB2B850C3E0A34C40F7BA0294B27AC8324C8B`, fyp `9A254F7ACCFBC0BC6CEC91D48A8D1DDC3CBC00CF0E0E9B2A8F613CAE4A5ED7AE`;
- branch locali senza upstream; fyp conserva soltanto `errori.txt` untracked, estraneo alla v2.

Il manifest v2 non è un congelamento completo del commit finale: dichiara `76e1f9547751effbbb2f3dc2a14254d936eddec0`, non `38af1321612a6dbc41fc1ddd86bc3e016a935c0a`, omette sé stesso e usa path assoluti. Tutti i 34 hash coincidono nei working tree Windows di Claude, ma **23/34 divergono** negli archivi Git immutabili per conversione LF/CRLF. Gli hash non sono quindi portabili fra checkout.

## 2. Esito dei 21 finding critical/high

| Finding | Severità | Esito v2 | Evidenza |
|---|---|---|---|
| D-001 | critical | non recepito | Project v2 non viene mai chiamato. |
| D-002 | critical | recepito e testato | Search fail-closed; nessuna create dopo errore. |
| D-003 | critical | recepito nel catalogo | Il bypass signup è scomposto in superfici Auth, Rules, callable e UI; nessun fix codice era richiesto. |
| D-004 | critical | recepito | Formula atleta e motore squadra sono separati. |
| D-005 | critical | parzialmente recepito | Runbook esclude preesistenti, ma rollback eseguibile/restore/Project item sono assenti. |
| D-006 | high | recepito con dipendenza errata | Late join e no-lineup distinti; CAL-008 resta inutilmente blocked-by GOV-010. |
| D-007 | high | non recepito nei criteri | B1/B2 mantengono tutti-o-nessuno e atomicità. |
| D-008 | high | parzialmente recepito | Manifest per repo presente ma non congela esattamente i commit finali in modo portabile. |
| D-009 | high | recepito e testato | Il corpo manuale senza delimitatori causa conflitto. |
| D-010 | high | recepito | GOV-009 non usa più affermazioni assolute. |
| D-011 | high | parzialmente recepito | Campi strutturati coerenti; testo delle decisioni e Form restano incoerenti. |
| D-012 | high | recepito con numeri inesatti | Rischio non confermato e test-first; conteggio guardie nel corpo non riproducibile. |
| D-013 | high | recepito | Il v2 riporta mapping effettivi; 34 aggiunte, 10 rimozioni, +24 nette. |
| D-014 | high | recepito come decision gate | Ownership resta aperta e blocca la strategia Project. |
| D-015 | high | parzialmente recepito | Nessuna issue implementativa è pronta, ma i nuovi split CI restano duplicati. |
| D-016 | high | recepito e testato | Allowlist fissa di cinque, env ignorata, receipt richiesta; le cinque issue però non sono semanticamente pulite. |
| D-017 | high | non recepito | Label/milestone non preflightate; campi Project non applicati. |
| D-018 | high | recepito | PR senza keyword auto-close e chiusura manuale. |
| D-019 | high | recepito in modo scorretto | Decisione di riapertura esiste, ma il suo corpo e le quattro task rollout sono contaminati/duplicati. |
| D-020 | high | recepito solo per ID | Gli split esistono, ma non sono semantici né atomici. |
| D-028 | high | recepito | Preflight apply rifiuta main e ricorda il deploy beta; lo script non fa push/deploy. |

Sintesi: 10 ricevuti correttamente, 8 parziali/scorretti e 3 non chiusi; il finding critico D-001 resta aperto.

## 3. Verifica delle 25 operazioni di `claude_catalog_patch.json`

| # | Target | Esito | Evidenza |
|---|---|---|---|
| 1 | FYP-GOV-005 stato reale | parzialmente recepita | Formula atleta e scoring squadra sono separati, ma dipendenze/AC citano ancora FYP-SCO-015 rimosso. |
| 2 | merge SCO-015 + DOC-007 | recepita | Esiste FYP-SCO-VALIDATE-001; i due ID sono rimossi e la ricerca istruisce GOV-005. |
| 3 | aggiunta FYP-SCO-016 | recepita | Task P0 separata, bloccata dalla decisione formula e dai contratti input. |
| 4 | SCO-014 come Test fail-closed | recepita con evidenza inesatta | Tipo/obiettivo corretti; il corpo dichiara 9+3 chiamate assertBetaProject, mentre il codice ne mostra 5+2. |
| 5 | CAL-008 parziale + GOV-010 | recepita ma grafo eccessivo | I due 44 sono distinti; GOV-010 non dovrebbe bloccare il credito tardivo ormai separato. |
| 6 | GOV-010 a P0 | recepita | Priorità P0 verificata. |
| 7 | split GOV-013 provider/registrar | recepita in modo scorretto | GOV-013B conserva opzioni Brevo/provider e il deliverable di entrambe le decisioni. |
| 8 | saga PAY-008 senza atomicità/credito | non recepita semanticamente | B1/B2 promettono ancora atomicità, all-or-none e credito tardivo nei criteri/DoD. |
| 9 | split WEB-002 | non recepita semanticamente | Cinque ID, ma tutti richiedono ancora tutte le pagine e condividono AC/DoD. |
| 10 | split P1-UX-01 | non recepita semanticamente | Sei ID con scope, AC e DoD identici. |
| 11 | split FYP-FEAT-102 | non recepita semanticamente | Decisione e scaffold hanno contenuto operativo identico. |
| 12 | merge/rebase CI | recepita in modo scorretto | TEST-007/008 rimossi, ma TEST-008A/B sono duplicati; TEST-001 resta ricerca con obiettivo/DoD implementativo. |
| 13 | market come diagnosi | parzialmente recepita | CORE-B02 è diagnosi corretta, ma CORE-B02-FIX ne duplica integralmente scope e AC e vieta la fix. |
| 14 | App Check decisione + rollout | recepita in modo scorretto | Gate GOV-015 esiste, ma è contaminato da scoring; SEC-003/B/C/D hanno contenuto identico. |
| 15 | riparazione grafo | parzialmente recepita | Grafo strutturato reciproco e aciclico; 14 decisioni divergono nel testo e un blocked-by P1 resta come waiver non bloccante. |
| 16 | manifest/package | parzialmente recepita | Manifest per repo presente, ma punta al parent 76e1f95, omette sé stesso, usa path assoluti e hash dipendenti dal checkout CRLF. |
| 17 | apply guard | recepita e testata localmente | Solo --apply-sample/--apply-full scrivono; env ignorata; allowlist/receipt/gate presenti. |
| 18 | search fail-closed | recepita e testata localmente | Abort su errore, JSON invalido e duplicato ambiguo; nessuna create nel test indipendente. |
| 19 | corpo manuale | recepita e testata localmente | Marker senza delimitatori produce conflitto; update conserva previous.body; nessun temp file. |
| 20 | Project v2 reale | assente | Le query/mutazioni sono costanti mai invocate; niente Project, item, field, sub-issue o blocking. |
| 21 | rollback sicuro | soltanto simulata/parziale | Journal tipizzato e runbook non chiudono preesistenti, ma rollback non esegue; restore-body non è un argomento e Project item non è rimosso. |
| 22 | redazione segreti | recepita e testata localmente | github_pat_, token classici, Stripe, PEM e strutture annidate sono redatti. |
| 23 | Issue Forms | parzialmente recepita | Task/Bug migliorati; Decision invariata, Bug senza repo/blocked-by strutturato, nessun mapping nativo automatico. |
| 24 | PR template | recepita | Related issue sostituisce la keyword di chiusura; checklist impone chiusura manuale. |
| 25 | ownership GOV-009 | recepita | Transfer/copy/create sono opzioni di governance, non impossibilità assoluta. |

La proprietà v2 `patch_operations_applied=64` conta trasformazioni interne del generatore, non le 25 operazioni richieste. La tabella sopra è la riconciliazione richiesta: 10 recepite, 7 parziali, 7 scorrette e 1 assente.

## 4. Conteggi v2

- elementi: **227** (`52` container + `175` non-container);
- delta v1→v2: **34 aggiunti**, **10 rimossi**, **+24 netti**;
- tipi: `{"Epic": 12, "Feature": 40, "Decisione": 18, "Task": 109, "Test": 12, "Ricerca": 5, "Bug": 2, "Operazione": 15, "Documentazione": 14}`;
- priorità: `{"P0": 164, "P1": 47, "P2": 16}`;
- AI readiness: `{"Solo review": 53, "Non pronta": 151, "Pronta per analisi": 23}`;
- P0 non-container: **112** = `{"Non pronta": 91, "Pronta per analisi": 20, "Solo review": 1}`;
- nessuna `Pronta per implementazione`; due elementi in stato `Pronta`, entrambi `Pronta per analisi`.

I conteggi dichiarati nel JSON sono riproducibili.

## 5. Copertura 128/128, mapping split e duplicati

La presenza strutturale è **128/128 ID**. Nella regression scope, 116 mapping non sono stati riaperti; dei 12 direttamente corretti, 1 è pienamente corretto, 4 sono parziali e 7 sono ancora semanticamente errati. La presenza dell'ID non dimostra quindi copertura semantica.

- pienamente corretto: `P0-SCO-08`;
- parziali: `P0-GOV-05`, `P0-CAL-04`, `P0-CAL-08`, `P0-CORE-01`;
- errati: `P0-PAY-08`, `P0-PAY-13`, `P0-SEC-03`, `P0-TEST-01`, `P0-WEB-02`, `P1-FEAT-02`, `P1-UX-01`.

Mapping 1:N v2: **14 roadmap ID → 42 elementi**. Gli split dichiarati ora esistono come ID, ma otto gruppi restano duplicati/non atomici:

| Roadmap/gruppo | Issue | Problema |
|---|---|---|
| P0-CORE-01 | FYP-CORE-B02, FYP-CORE-B02-FIX | diagnosi e fix hanno identici comportamento, perimetro, criteri e DoD |
| P0-PAY-08 | FYP-PAY-008B1, FYP-PAY-008B2 | le due figlie mantengono criteri all-or-none e credito tardivo |
| P0-PAY-13 | FYP-PAY-013A, FYP-PAY-013B, FYP-PAY-013C | query, mutazioni e correzione condividono lo stesso intero scope |
| P0-SEC-03 | FYP-SEC-003, FYP-SEC-003B, FYP-SEC-003C, FYP-SEC-003D | piano, rollout admin, rollout client e test hanno identici scope/AC/DoD |
| P0-WEB-02 | FYP-WEB-002A, FYP-WEB-002B, FYP-WEB-002C, FYP-WEB-002D, FYP-WEB-002E | ogni figlia richiede ancora tutte le pagine del sito |
| P1-FEAT-02 | FYP-FEAT-102A, FYP-FEAT-102B | decisione e scaffold hanno identici scope/AC/DoD |
| P1-UX-01 | FYP-UX-001A, FYP-UX-001B, FYP-UX-001C, FYP-UX-001D, FYP-UX-001E, FYP-UX-001F | sei aree UI hanno identici scope/AC/DoD ombrello |
| audit CI | FYP-TEST-008A, FYP-TEST-008B | secret scan e build includono entrambi build + secret scan |

In particolare WEB, UX, PAY-013, SEC-003 e leghe private cambiano quasi solo titolo/obiettivo: comportamento, scope, criteri e DoD restano quelli dell'ombrello.

## 6. Controlli semantici obbligatori

- **Formula atleta vs scoring squadra:** correzione concettuale riuscita. GOV-005, SCO-VALIDATE-001 e SCO-016 distinguono i livelli. Restano riferimenti operativi al rimosso SCO-015.
- **44 tardivi vs 44 d'ufficio:** distinzione riuscita (`LATE_JOIN_CREDIT` deciso; `NO_LINEUP_DEFAULT_SCORE` aperto). È però errato lasciare CAL-008 blocked-by GOV-010.
- **App Check:** il gate GOV-015 è corretto come idea, ma il body contiene scoring e SEC-003/B/C/D sono duplicati; correzione non utilizzabile.
- **Deadline 15/60:** GOV-016 rende la contraddizione una decisione P0 e blocca strutturalmente CAL-004. La sezione 9 di GOV-016 dice però che blocca SCO-009: body incoerente.
- **Random beta fail-closed:** SCO-014 è correttamente Test e non vulnerabilità confermata. La quantità di call site è inesatta (catalogo 9+3; codice 5+2) e manca ancora la prova integrata production/no-write.
- **Market bug:** CORE-B02 è correttamente diagnosi e l'ipotesi non è fatto assoluto. La FIX ne copia il divieto di correggere e non è eseguibile.
- **Decisioni aperte:** restano Decisioni e bloccano correttamente in struttura; copy/paste in GOV-013A/B, GOV-015 e GOV-016 ne altera però il contenuto.

## 7. Grafo e priorità

Il grafo strutturato ha **0 cicli**, **0 dangling** e reciprocità completa: miglioramento reale. Restano:

- **14 Decisioni** con sezione 9 diversa da `blocks`;
- tutte le cinque Decisioni campione sono in questo insieme;
- SCO-009 P0 è `blocked_by` GOV-011 P1 con waiver che dichiara il blocker non bloccante: dovrebbe essere una relazione informativa, non blocked-by.

## 8. AI readiness

`v2_ai_readiness.csv` contiene le **112 P0 non-container**. La rimozione delle tre false `Pronta per implementazione` è prudente e corretta. Tuttavia la classificazione non intercetta corpi contraddittori: una issue può essere `Non pronta` e restare pericolosa persino per analisi o review. Sono marcate `da correggere` le issue con split ombrello, decisioni contaminate, dipendenze prose/struttura divergenti o fatti non riproducibili.

## 9. Issue Forms, PR template e manifest

- YAML parse valido in entrambi i repository: Task 31 blocchi, Bug 24, Decision 16.
- Task: repository, parent, blocked-by e rollback aggiunti; tipo non più falsamente statico.
- Bug: fuori perimetro, parent e rollback aggiunti; mancano repository primario e blocked-by dedicato.
- Decision: invariato; mancano repository, parent/blocked-by strutturati e rollback coerente col catalogo.
- I campi dei Form restano testo: l'importer non li converte in sub-issue/dependency native.
- PR template: **corretto**, usa `Related issue` e impone chiusura manuale dopo evidenze.
- Manifest: parziale e non portabile, come descritto in §1.

## 10. Importer v2 — test locali

| Controllo | Classificazione | Esito | Evidenza |
|---|---|---|---|
| ricerca fallita non crea | implementato e testato localmente | PASS | test indipendente: Abort e gh._run non chiamato |
| issue manuale non sovrascritta | implementato e testato localmente | PASS | merge_body restituisce conflict/None |
| rollback non chiude preesistenti | soltanto simulato | PARZIALE | runbook omette close per preexisting; nessun rollback eseguibile |
| campione massimo cinque | implementato e testato localmente | PASS | allowlist=frozenset di 5 e SAMPLE_MAX=5 |
| --only non aggira campione | implementato e testato localmente | PASS | --apply-sample + --only abortisce |
| env var non abilita apply | implementato e testato localmente | PASS | main con env=true invoca process_issue apply=False |
| parent/sub-issue | assente | FAIL | M_ADD_SUBISSUE è definita ma gh.graphql non è mai chiamato |
| blocked-by/blocking | assente | FAIL | nessuna mutazione addBlockedBy/addBlocking |
| campi Project v2 | assente | FAIL | PROJECT_FIELDS e M_SET_FIELD sono dichiarazioni non eseguite |
| milestone e label preflight | assente | FAIL | preflight non enumera né verifica label/milestone |
| scope token project reale | implementato ma non testabile senza accesso remoto | NON ESEGUITO | preflight ispeziona gh auth status; gh e token non disponibili |
| receipt obbligatoria | implementato e testato localmente | PASS | check_full_gate rifiuta receipt assente/non approvata/hash diverso |
| resume sicuro | assente | FAIL | --resume è dry-run e crea Journal vuoto con lo stesso ID, sovrascrivendo la storia al flush |
| secondo apply idempotente | soltanto simulato | PARZIALE | issue layer mock è noop; Project/relazioni e run remoto non esistono |
| segreti redatti | implementato e testato localmente | PASS | redazione ricorsiva su PAT, Stripe, PEM, header e key sensibili |
| Project item rollback | assente | FAIL | rollback stampa testo deleteProjectV2Item ma non invoca GraphQL |

Evidenza eseguita:

- suite Claude locale: **61/61 pass**;
- suite indipendente: **16/16 pass**; diversi PASS dimostrano esplicitamente assenze/simulazioni;
- suite remota Claude: **18/18 skipped**, con `self.fail('da implementare')` in ogni test;
- GitHub CLI assente; nessun test remoto tentato.

Il difetto decisivo è semplice: `M_CREATE_PROJECT`, `M_ADD_ITEM`, `M_SET_FIELD`, `M_ADD_SUBISSUE` e `M_DELETE_ITEM` esistono come stringhe, ma il modulo non chiama mai `gh.graphql`. Il `plan` stampa ciò che farebbe, non lo implementa.

## 11. Finding nuovi della regression

| ID | Sev. | Problema | Impatto |
|---|---|---|---|
| V2-R001 | critical | Importer Project v2 non implementato | Nessun Project, item, campo, sub-issue o relazione verrebbe creato. |
| V2-R002 | critical | Split nominali, non semantici | Duplicati reali e task non atomiche; un agente eseguirebbe lavoro di altre issue. |
| V2-R003 | critical | PAY-008 conserva atomicità e credito tardivo | Contraddice la saga compensabile e può produrre implementazioni impossibili/cross-scope. |
| V2-R004 | critical | Resume non riprende la run | La storia può essere sovrascritta e il rollback perde mutazioni precedenti. |
| V2-R005 | critical | Rollback non è eseguibile | Non dimostra ripristino di update o Project item. |
| V2-R006 | high | Label, milestone e fields senza preflight/apply | Apply può fallire su label assenti e non realizza lo schema Project. |
| V2-R007 | high | Decisioni nuove contaminate da copy/paste | Agenti e reviewer ricevono istruzioni contraddittorie. |
| V2-R008 | high | Campione di cinque non AI-ready | Il primo test remoto importerebbe issue con dipendenze incoerenti. |
| V2-R009 | high | Manifest non congela la v2 finale in modo portabile | Un revisore non può riprodurre gli SHA direttamente dal commit su altra piattaforma. |
| V2-R010 | high | App Check split inutilizzabile | La decisione aperta può essere scavalcata o implementata quattro volte. |
| V2-R011 | high | Grafo strutturato corretto, testo incoerente | GitHub relation e prompt della issue raccontano due grafi diversi. |
| V2-R012 | high | Market fix duplica la diagnosi | La causa è correttamente non assoluta, ma non esiste una task di fix eseguibile. |
| V2-R013 | high | Issue Forms solo parzialmente corretti | Issue manuali non seguono lo stesso contratto del catalogo. |
| V2-R014 | high | CAL-008 bloccata da decisione non pertinente | Una decisione aperta congela lavoro già definito. |
| V2-R015 | high | Test remoti Claude sono placeholder | Anche con gh/autorizzazione il piano Claude fallirebbe senza testare il sistema. |
| V2-R016 | high | AI readiness non rileva contraddizioni interne | La label conservativa evita implementazione, non rende le issue assegnabili o revisionabili. |
| V2-R017 | medium | SCO-014 usa conteggi di guardia non riproducibili | Conclusione fail-closed corretta, evidenza quantitativa da correggere. |
| V2-R018 | medium | Riferimenti a ID rimossi nei criteri | Acceptance criteria non risolvibili dopo import. |

## 12. Verdetti

### A. Catalogo v2 — **NO-GO**

Condizioni per riaprire: rendere atomici gli otto gruppi di split, eliminare atomicità/credito da PAY-008, correggere le Decisioni contaminate e riallineare tutte le sezioni 9 al grafo strutturato; rigenerare conteggi/readiness/manifest.

### B. Cinque issue campione — **NO-GO**

Non è ancora ammesso il test remoto sandbox: tutte le cinque issue hanno dipendenze testuali incoerenti e l'importer non crea Project/relations. Riaprire come **GO per test remoto sandbox** solo dopo correzione del campione, implementazione dei call site GraphQL, preflight label/milestone, resume e rollback locali verdi.

### C. Project completo — **NO-GO**

Riaprire solo dopo un campione remoto sandbox con receipt approvata, secondo apply a zero mutazioni, fault injection/resume riusciti e rollback che ripristina issue e rimuove esclusivamente gli item Project della run.

