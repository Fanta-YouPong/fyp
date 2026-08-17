# Revisione incrementale del catalogo Claude Code

**Data:** 4 agosto 2026  
**Verdetto sintetico:** catalogo strutturalmente riutilizzabile, ma snapshot e importer non sono importabili così come sono.  
**Nessuna issue, Project o configurazione dei repository GitHub remoti è stata letta o modificata.** Sono state consultate soltanto pagine pubbliche della documentazione GitHub per l'ownership.

## 1. Commit Claude analizzato e congelamento

- Commit catalogo `gestfyp`: `92ac014193e72423abf61528c248e834fbd53eb7` (`chore/github-projects-task-system`), parent `720deb51bebc83c2adea84ccdc3346264257ef81`.
- Commit template `fyp`: `ded7bb9bb35a14497a034c2f3319947589cac669`, parent `457ca2c`.
- SHA-256 di `All.zip`: `27D4641958EB990EB634238AC1BCABA71D54CDC42702738E17F722526226A7F1`.
- Il catalogo JSON/CSV e 14 altri artefatti dello ZIP coincidono byte-per-byte con il commit `92ac014193e72423abf61528c248e834fbd53eb7`.
- Eccezione: `All/FYP/config.yml` e `All/GESTFYP/config.yml` sono **etichettate al contrario** rispetto ai due commit locali. Lo ZIP è quindi un package composito, non l'export esatto di un solo tree Git. Prima dell'import serve un manifest per-repository.
- `build_catalog.py` e `build_matrix.py`, eseguiti su copia sandbox, hanno rigenerato gli stessi hash e 203/128 conteggi.

Hash principali:

| Artefatto | SHA-256 |
|---|---|
| task_catalog.json | 7BF4A81A085D3D1F7662095B13CF893C67AA278025EF045B632A31B1914908B8 |
| task_catalog.csv | 08D5E2E2025871A2C024B2B16DB76AFD390AF488868E60D96DB052CBC03709AA |
| catalog_data.py | 4C586B5B9ABC09C3FA835B977C53C9C311E21230C1E6233E4EB557107FDAA213 |
| build_catalog.py | 25E90C86EFC705737FC62406B0645117B037583FEBF82C4BB8B78255C661AC8C |
| build_matrix.py | 61A67C6AAC4CE249B0087147198DE21E4DFF3C41274A5F7873DB34AB0464A04D |
| import_github_tasks.py | 3895C05697F387ECEEC7BE4AF96A001866E1D206F70B88E9D82417228EBBDE61 |
| README.md | 7615CF18A9DF371A4BE36836FCBD36D27659470483792C981DB81C04689D0826 |
| pre_import_report.md | BE35220956E9A92154D9FBE68232FD49ECA84E3204CB8BF9965272EEB1FD131F |
| dry_run_report.md | 66EBB7150D730AF5C3C35296C13477C6A060311F35EC0CADC3789C7DA6547AAC |
| roadmap_matrix.md | CA3593571D6029661F9BDCFC8DEFFD857BC4930915969A3FD2642C5AEFA1A757 |
| TASK_MANAGEMENT_STANDARD.md | 81EEB7BE751FED5D7208C8EE2C2BE0F89045B2F1F00822519A58FDF9D56631A8 |

## 2. Sintesi dell'audit precedente e delta

L'audit precedente resta intatto in `planning/review/task_catalog_audit.md`. Aveva concluso **NO-GO** per campione e full import: 203 elementi e 128/128 ID, ma semantica, AI readiness e importer non sicuri. Baseline codice: `fyp@fbccad0` con 557 test verdi; `gestfyp` applicativo al parent `720deb5`.

| Finding precedente | Esito delta | Evidenza |
|---|---|---|
| F-001 | confermato dal catalogo di Claude | Lo script non usa API Project/GraphQL e non applica campi, sub-issue o relazioni. |
| F-002 | confermato dal catalogo di Claude | Test mock: un errore di ricerca non ambiguo prosegue fino a `issue create`. |
| F-003 | confermato e rafforzato | AI_CONTEXT distingue esplicitamente formula atleta assente e scoring squadra esistente. |
| F-004 | confermato e rafforzato | Signup raggiungibile crea Auth+profilo; Rules e callable consentono dati e gioco senza entitlement. |
| F-005 | confermato | Codice, import script e docs usano 15 minuti; roadmap 60 configurabili. |
| F-006 | superato da nuove evidenze | La vulnerabilità non è confermata: tutti gli entry point deployati trovati sono fail-closed via assertBetaProject; manca un test integrato. |
| F-007 | confermato | La mappa `created` include issue nuove, esistenti, noop e aggiornate; il rollback chiude tutte. |
| F-008 | confermato | GitHub documenta trasferimento e copia dei Projects; l'assoluto del catalogo è falso. |
| F-009 | confermato | 55 archi non reciproci; tre P0 dipendono da Decisioni P1; nessun ciclo algoritmico. |
| F-010 | parzialmente recepito ma scorretto | Lo split introduce una saga, ma B mantiene `tutti o nessuno` e include credito tardivo. |
| F-011 | non recepito | Issue Form con label statica, senza parent nativo e rollback; Bug senza fuori perimetro. |
| F-012 | non recepito | PR template usa `Closes #`; workflow closed→Completed contraddice la review evidenze. |
| F-013 | confermato | Corpo senza delimitatori viene sostituito integralmente nonostante l'avviso di preservazione. |
| F-014 | confermato come rischio esterno allo snapshot | Push su gestfyp/main attiva deploy Hosting beta reale; il commit planning non modifica il workflow. |
| F-015 | recepito in modo scorretto | Decisioni mini create, ma CAL-008 codifica già zero nelle mini e SCO-009 resta P0 bloccata da P1. |
| F-016 | confermato e non riconciliato | Enforcement App Check è spento per decisione documentata; SEC-003 prescrive attivazione senza riaprire la decisione. |
| F-017 | non recepito | Nessuna nuova prova di restore production; la task resta generica. |
| F-018 | confermato | Le tre sole `Pronta per implementazione` sono CI task con baseline fyp obsoleta e sovrapposta. |
| F-019 | non recepito | Anonimizzazione/retention resta non dimostrata; task correttamente bloccata ma senza policy/rollback. |
| F-020 | non recepito | Rollback esplicito assente in 133 delle 137 voci non-container/non-decisione. |

La variazione più importante è F-006: il rischio di voti pseudocasuali in produzione **non è una vulnerabilità confermata**. Il call graph corrente mostra guardie fail-closed sui percorsi deployati; resta opportuno un test integrato.

## 3. Verdetto complessivo e top 20

| # | Sev. | Problema | Evidenza/Impatto |
|---|---|---|---|
| 1 | critical | L'importer non crea né aggiorna GitHub Project v2 | Stampa il titolo ma non usa GraphQL/API Project, campi, item, sub-issue o dipendenze. |
| 2 | critical | Errore di ricerca degradato a creazione | Il test locale conferma che rete/auth/rate-limit nella ricerca può portare a una nuova issue duplicata. |
| 3 | critical | Signup pre-pagamento consente anche dati e funzioni di gioco | Non è solo Auth: profilo Firestore, letture autenticate e saveRoster/saveLineup non verificano entitlement. |
| 4 | critical | Formula atleta assente confusa con scoring squadra | Il catalogo rischia di chiudere GOV-05 validando il livello sbagliato. |
| 5 | critical | Rollback può chiudere issue preesistenti | La stessa mappa contiene create/update/noop; il runbook emette `gh issue close` per tutte. |
| 6 | high | Decisione sui 44 nelle mini codificata e aperta insieme | CAL-008 impone zero nelle mini mentre GOV-010 resta Da chiarire. |
| 7 | high | Provisioning descritto come transazione atomica cross-service | Firebase Auth e Firestore richiedono saga idempotente/compensazioni, non un vero all-or-none. |
| 8 | high | Lo ZIP non rappresenta un singolo tree Git esatto | 16 artefatti coincidono con 92ac014; le directory FYP/GESTFYP delle config.yml risultano invertite rispetto ai due commit. |
| 9 | high | Corpo manuale senza delimitatori viene perso | Il test mock osserva l'edit con body gestito privo del testo manuale. |
| 10 | high | Affermazione ownership GitHub assoluta e falsa | Projects personali possono essere trasferiti o copiati; copia e trasferimento hanno però contenuti/permessi diversi. |
| 11 | high | Grafo dichiarativo incoerente | 55 relazioni blocks/blocked_by non reciproche e tre P0 dipendono da P1; cicli tecnici zero. |
| 12 | high | Rischio random in produzione presentato su evidenza incompleta | Il call graph corrente mostra guardie fail-closed; la vulnerabilità non è dimostrata. |
| 13 | high | Conteggio `7 XL → 28 figlie` non riproducibile | Il report propone aritmetica incoerente; il catalogo finale mappa 7 ID a 17 issue, +10 nette. |
| 14 | high | Ownership non decisa prima dell'architettura Project | Owner, permessi, link repo e continuità operativa restano gate reali, anche se migrazione/copia sono possibili. |
| 15 | high | Le tre issue pronte sono stale e sovrapposte | TEST-001/007/008 non riflettono la CI corrente e duplicano format/build/secret-scan. |
| 16 | high | Campione di cinque non è sicuro né rappresentativo | Include GOV-005 con premessa falsa, CORE-B02 non riprodotto e task bloccate; nessun Project/relazione sarebbe creato. |
| 17 | high | Label, milestone e campi non sono preflightati o aggiornati | Create può fallire a metà per label mancanti; update modifica solo titolo/body. |
| 18 | high | `Closes #` può produrre Completed senza audit DoD | La chiusura automatica della issue attiva il workflow closed→Completed. |
| 19 | high | SEC-003 contraddice una decisione documentata su App Check | Prima di enforcement serve una nuova decisione per il contesto di lancio pubblico e un rollout reversibile. |
| 20 | high | Split promessi ma non applicati | WEB-02 e P1-UX-01 restano task ampie; pre-report e catalogo finale divergono. |

## 4. Conteggi verificati e passaggio 128 → 203

Tutti i conteggi di tipo e priorità dichiarati sono riproducibili:

- tipi: `{"Epic": 12, "Feature": 40, "Decisione": 14, "Task": 93, "Ricerca": 4, "Bug": 2, "Operazione": 15, "Documentazione": 14, "Test": 9}`;
- priorità: `{"P0": 144, "P1": 43, "P2": 16}`;
- stati: `{"Inbox": 104, "Da chiarire": 36, "Bloccata": 60, "Pronta": 3}`;
- AI readiness: `{"Solo review": 53, "Non pronta": 124, "Pronta per analisi": 23, "Pronta per implementazione": 3}`;
- `da_verificare=true`: **11** (è un flag distinto dall'AI readiness);
- origine: `{"Roadmap": 191, "Scoperta da audit": 12}`.

La decomposizione esatta è:

```text
128 slot canonici della roadmap
+ 52 contenitori gerarchici (12 Epic + 40 Feature)
+ 10 elementi netti per mapping 1:N (7 ID → 17 issue)
+ 13 elementi standalone senza roadmap_id (5 decisioni roadmap + 8 audit)
= 203 elementi
```

I 12 elementi `Scoperta da audit` sono riproducibili: 8 standalone e 4 collegati a ID roadmap esistenti. Non equivalgono quindi a “12 nuovi requisiti indipendenti”.

Il claim **“7 task XL divise in 28 figlie” non è riproducibile**:

- il pre-report elenca split la cui somma è 26 o 27 a seconda di come si interpreta WEB-02, non 28;
- il catalogo finale non divide WEB-02 né P1-UX-01;
- la matrice finale chiama “split XL” sette mapping che producono **17** issue, cioè **10** elementi aggiuntivi.
- il pre-report parla di 34 Feature, il catalogo finale ne contiene 40.

Il valore **144 P0** è formalmente corretto ma fuorviante: comprende 12 Epic e 40 Feature tutte P0. Le P0 non-container sono **92**, non 144 attività originali bloccanti.

## 5. Copertura semantica reale

`claude_coverage_matrix.csv` contiene tutte le 128 righe con titolo originale, issue risultanti, parent, repository, alterazioni e problemi.

Sintesi: `{"coperta": 109, "alterata": 4, "parziale": 12, "decisione ancora aperta": 3}`. Nessun ID è assente, ma presenza dell'ID non equivale a copertura corretta.

| Area | Totale | Coperta | Parziale | Alterata | Decisione aperta |
|---|---|---|---|---|---|
| CAL | 8 | 6 | 1 | 1 | 0 |
| CORE | 5 | 3 | 2 | 0 | 0 |
| DOC | 6 | 6 | 0 | 0 | 0 |
| FEAT | 7 | 5 | 1 | 0 | 1 |
| GOV | 8 | 7 | 0 | 1 | 0 |
| LAUNCH | 5 | 5 | 0 | 0 | 0 |
| LEG | 6 | 6 | 0 | 0 | 0 |
| LOAD | 4 | 4 | 0 | 0 | 0 |
| OPS | 9 | 9 | 0 | 0 | 0 |
| PAY | 19 | 18 | 1 | 0 | 0 |
| SCO | 10 | 7 | 2 | 1 | 0 |
| SEC | 6 | 5 | 0 | 1 | 0 |
| TEST | 6 | 5 | 1 | 0 | 0 |
| UX | 11 | 10 | 1 | 0 | 0 |
| WEB | 18 | 13 | 3 | 0 | 2 |

Alterazioni più gravi:

- GOV-05: formula atleta assente scambiata per scoring squadra esistente;
- CAL-08: codice già presente dichiarato assente e decisione mini trasformata in requisito;
- SCO-08: guardia esistente non riconosciuta;
- SEC-03: implementazione prescritta nonostante decisione documentata di rinvio;
- TEST-01: tre issue sovrapposte e stato CI obsoleto;
- WEB-02 e P1-UX-01: split promessi non applicati.

## 6. Duplicati e sovrapposizioni

| Elementi | Classificazione | Motivo |
|---|---|---|
| FYP-SCO-015 + FYP-DOC-007 | duplicato reale | Entrambe cercano/ricostruiscono il regolamento citato da scoring.js; unificare ricerca ed evidenza. |
| FYP-TEST-001 + FYP-TEST-007 + FYP-TEST-008 | duplicato reale/parziale | Stessa baseline CI; mantenere una verifica dello stato e issue gap-only separate. |
| FYP-PAY-015 + FYP-LAUNCH-003 | sovrapposizione accettabile da delimitare | Reviewer account/backend versus metadati/screenshot store; confini oggi non netti. |
| FYP-PAY-010 + FYP-TEST-003 | requisito trasversale | Implementazione delle race versus test indipendente; evitare doppia ownership dei medesimi test. |
| FYP-SCO-003 + FYP-SCO-012 | sovrapposizione accettabile | Motore versus prova di determinismo; cambiare SCO-012 in Test. |
| FYP-SEC-001 + FYP-SEC-007B | parent/child corretto | Rules e Functions sono superfici diverse. |
| FYP-PAY-002 + FYP-CORE-B01 | sovrapposizione accettabile | Nuovo flusso e rimozione/regressione signup; coordinare senza fondere. |
| FYP-CAL-002A + FYP-CAL-002B + FYP-CAL-002C | parent/child corretto | Staging, normalizzazione e diff sono split atomico coerente. |
| FYP-TEST-002A + FYP-TEST-002B + FYP-TEST-002C | parent/child corretto | Tre segmenti E2E distinti. |
| FYP-WEB-002 + FYP-WEB-006 + FYP-WEB-007 + FYP-LEG-002 + FYP-LEG-004 | sovrapposizione non risolta | WEB-002 è ancora una task-ombrello che include sezioni con task/autori separati. |
| Epic/Feature + Task figlie | parent/child corretto | Contenitori non sono duplicati se non vengono trattati come lavoro implementativo. |
| Documentazione nelle DoD + FYP-DOC-* | requisito trasversale | Accettabile solo se la task DOC possiede il documento e le task tecniche lo aggiornano/linkano. |

Conclusione: “zero duplicati” è vero solo per ID/titoli normalizzati. Esistono almeno due gruppi da unificare (`SCO-015/DOC-007`, baseline CI) e varie sovrapposizioni da delimitare.

## 7. Task mancanti, da dividere, da unificare e repository/priorità

Nessun ID roadmap manca strutturalmente. Mancano però lavori semanticamente distinti:

1. motore **voto atleta reale** versionato, separato dal motore squadra;
2. test fail-closed dell'intero call graph random in configurazione prod;
3. decisione di riapertura App Check per il contesto pubblico;
4. importer Project v2 reale con campi/sub-issue/dipendenze;
5. manifest dello snapshot per commit/repository/hash;
6. prova di restore production e rollback verificato;
7. diagnosi riproducibile del loading mercato con fault injection.

Da dividere: WEB-002, GOV-013, PAY-008B, SEC-003, PAY-013, P1-UX-01, FYP-FEAT-102 e TEST-008.  
Da unificare/ribasare: SCO-015 con DOC-007; TEST-001/007/008 sulla CI corrente; delimitare PAY-015 rispetto a LAUNCH-003.

Repository errati o routing errato:

- le `config.yml` dello ZIP sono sotto directory invertite;
- l'importer forza `fyp-web (da creare)`, `nessuno` e tutte le Decisioni su `gestfyp` senza una decisione ownership;
- update di issue esistenti non riallinea label/repository/project fields;
- le Feature sono tutte P0 e per default hub `gestfyp`, anche quando contengono solo sito/UX: accettabile come contenitore solo dopo una scelta esplicita del repository hub.

Priorità incoerenti: FYP-GOV-010 e FYP-GOV-013 sono P1 ma bloccano P0. Il grafo ha **55** inverse mancanti e **0** cicli algoritmici.

## 8. Decisioni codificate impropriamente e decisioni irrisolte

- FYP-CAL-008 stabilisce “zero nelle mini” mentre FYP-GOV-010 resta aperta.
- FYP-SEC-003 ordina l'enforcement mentre `docs/app-check.md` registra “non si integra ora”.
- FYP-SCO-015 è bloccata da GOV-005, ma dovrebbe istruire GOV-005: dipendenza semanticamente invertita.
- FYP-GOV-013 accorpa provider email e registrar, due decisioni con owner e impatti diversi.
- P1-FEAT-04 e P2-WEB-04 sono decisioni/ricerche, non codice.
- P2-WEB-03 presuppone una soglia di volume mai decisa.

Contraddizioni fonti:

| Contraddizione | Fonte A | Fonte B |
|---|---|---|
| 44 nelle mini | Roadmap P0-CAL-08 dice zero | Roadmap §5.3 e FYP-GOV-010 la lasciano aperta |
| App Check | Roadmap P0-SEC-03 richiede enforcement | `gestfyp/docs/app-check.md:3-30` decide rinvio |
| scoring | Roadmap P0-GOV-05 richiede formula v1 | `AI_CONTEXT.md:35-51` dice atleta assente, squadra esistente |
| deadline | Roadmap P0-CAL-04 = 60 minuti | `lineup_window.js`, import e docs = 15 minuti |
| Project personale | standard/catalogo: ricostruzione obbligatoria | GitHub Docs: transfer e copy supportati |

## 9. P0 AI-ready

La dichiarazione Claude va letta correttamente: su tutti i 203 elementi ci sono 124 `Non pronta`, 53 `Solo review`, 23 `Pronta per analisi`, 3 `Pronta per implementazione`; le 11 `Da verificare` sono un flag separato. Sulle 92 P0 non-container: 68 Non pronta, 20 analisi, 3 implementazione, 1 review.

La simulazione di 19 issue è in `claude_p0_ai_readiness.csv`. Nessuna delle tre issue `Pronta per implementazione` è affidabile sul codice corrente; le classificazioni `Non pronta` sono in genere prudenti e corrette, ma spesso per motivi incompleti. Le issue più pericolose con il solo prompt `Lavora sulla GitHub Issue #N` sono PAY-008B, CAL-008, SCO-003, SEC-003 e WEB-002.

## 10. Reperti tecnici

### Signup senza pagamento — confermato e più ampio

1. **Creazione Auth:** confermata in `fyp/lib/core/services/auth_service.dart:65-100`; la RegisterPage la chiama e la route `/register` è raggiungibile dal login.
2. **Profilo Firestore:** lo stesso metodo scrive `users/{uid}`; `firestore.rules:236-244` consente la create al proprietario autenticato.
3. **Accesso dati:** le Rules concedono a ogni signed-in user lettura di `players`, `config`, `fantagiornate`, risultati e classifiche. Non esiste controllo `paid/entitlement`.
4. **Funzioni di gioco:** `saveRoster` e `saveLineup` verificano Auth, appMode e moderazione, non entitlement.
5. **Guardie UI:** il router controlla login, onboarding, manutenzione e sospensione, non pagamento.

Se il codice/rules corrente è quello deployato, un account gratuito può entrare nei flussi di gioco. Non è stato verificato da remoto quale commit sia in produzione: severità **critica nel codice**, sfruttabilità production **non attestata remotamente**.

### Voti pseudocasuali — vulnerabilità production non confermata

- `votes_gen.js` è pseudocasuale deterministico e `phases/votes.js` lo usa.
- `orchestratorTick` chiama `assertBetaProject` prima di `tick` e torna senza scritture su progetto non-beta.
- `adminPreviewVoti` e `adminGeneraVoti` chiamano la stessa doppia guardia; `phases/forced.js` la ripete.
- `retryPhase` cambia solo failed→pending; il tick production resta inerte.
- `votes()` non ha guardia propria, ma non è esportato come Function; gli script diretti trovati sono emulator/local tooling.
- `.firebaserc` distingue `fanta-youpong-beta` e `fanta-youpong`; il fail-closed usa project suffix più uguaglianza con `config/ops.betaProjectId`.

Esito: **rischio non dimostrato**, finding Claude da trasformare in test di prova, non patch immediata. I 59 test mirati su scoring/eligibility/votes/window sono verdi, ma non esiste un test dedicato che attraversi tutti gli entry point prod e asserisca zero scritture.

### Scoring esistente

`functions/scoring.js` implementa il punteggio squadra: 44 senza lineup, sostituzione dal primo panchinaro dello stesso blocco, 4 politico, somma degli slot, override per utente. `functions/test/scoring.test.js` copre esempi e idempotenza. `phases/calcolo.js` applica anche il 44 tardivo.

Non esistono: formula del voto atleta da risultati reali, versione regole persistita nello score run, file regolamento autorevole citato dai commenti, golden fixture versionata contro documento approvato. Quindi:

- niente sostituzione indiscriminata del motore squadra;
- prima **validazione** contro fonte autorevole;
- poi **versionamento, golden test e documentazione**;
- nuova implementazione separata per il voto atleta dopo GOV-005.

### Loading infinito mercato

`MarketBloc._onLoadMarketDraft` esegue tre await sequenziali. `getUserRoster`, `getAllActivePlayers` e `isRosterCompleted` usano letture Firestore senza timeout; il timeout da 20s esiste solo per la callable di salvataggio. Gli errori completati entrano nel catch, ma una Future che non completa lascia lo stato `loading`.

Classificazione: **altamente probabile**, non confermata. Restano possibili auth/sessione, query/index, rete, mapping/rendering e stream. Prima della fix servono tracing e test con Future non completante.

## 11. Audit importer e sicurezza

Sono stati eseguiti 18 test `unittest` con mock, tutti verdi, più tre invocazioni CLI reali senza `gh`: dry sample exit 0, full apply senza conferma exit 2, sample apply exit 3. “Verdi” significa che i test hanno riprodotto anche i difetti attesi; nessuna chiamata remota è stata effettuata.

| Controllo | Esito | Evidenza |
|---|---|---|
| dry-run predefinito | PASS | CLI reale senza gh: exit 0, 5 simulazioni, nessuna rete. |
| necessità di --apply | FAIL | APPLY_GITHUB_PROJECTS=true abilita apply senza flag. |
| seconda autorizzazione full | PARZIALE | --apply senza --confirm-full exit 2; --only --apply aggira il gate e non esiste receipt del campione. |
| marker stabile | PASS | Marker deterministico e ricerca exact nel body. |
| idempotenza | PARZIALE | Marker funziona se ricerca remota riesce; search failure degrada a create. |
| issue esistente | PASS con mock | Rilevata per marker; update/noop inseriti nella stessa mappa del rollback. |
| issue modificata manualmente | FAIL | Fuori delimitatori preservata; body interamente manuale viene sovrascritto. |
| duplicato ambiguo | PASS con mock | Due marker esatti sollevano GhError e interrompono. |
| token assente / gh assente | PASS fail-closed in apply | CLI reale exit 3; dry-run continua localmente. |
| token senza scope project | PASS solo mock | Preflight rifiuta stringa scope senza project; non verificabile su token reale. |
| errore rete e retry | PARZIALE | 3 tentativi solo su pattern selezionati; dopo errore search process() può comunque creare. |
| interruzione parziale e rilancio | PARZIALE | Journal esiste e marker può riprendere, ma non c'è stato/receipt transazionale né test remoto. |
| log JSON | PASS | Journal serializzabile e flush anche su vari abort. |
| rollback | FAIL | Chiude anche issue esistenti; non rimuove davvero Project item e non ripristina update. |
| parent/sub-issue | FAIL | link_relations non invoca gh anche con apply. |
| blocked-by / blocks | FAIL | Solo print/journal; 55 relazioni del catalogo non reciproche. |
| campi Project/milestone | FAIL | Nessuna API Project; milestone ignorate. |
| campione cinque | PASS cardinalità / FAIL qualità | Sono esattamente cinque, ma il set contiene premesse false e task bloccate. |
| protezione segreti | FAIL parziale | ghp e Stripe comuni redatti; github_pat_ e strutture annidate no. |
| issue estranee | PASS condizionato | Issue senza marker non cercate/modificate; una issue marcata ma manuale può essere sovrascritta. |

Non completabile senza GitHub CLI/accesso remoto: scope reale del token, label/milestone esistenti, search su issue reali, idempotenza al secondo apply, rate limit/API outage reale, Project GraphQL, permessi organization, interruzione e resume su mutazioni reali. Non sono stati tentati.

Sicurezza artefatti:

- nessun token hardcoded trovato; workflow usa secrets e `contents: read`;
- lo script non esegue deploy/merge/produzione, ma può creare/modificare/chiudere issue quando apply;
- alias env per apply, redazione incompleta e rollback sono rischi;
- Issue Forms vietano deploy/merge, ma PR template + workflow di stato possono completare una issue senza review;
- workflow preesistente `deploy-beta-hosting.yml` effettua deploy beta reale a ogni push su main: non è stato creato dal commit Claude, ma rende rischiosa l'integrazione non isolata dei soli file planning/template.

## 12. Git e worktree

- `gestfyp`: branch Claude `92ac014193e72423abf61528c248e834fbd53eb7`, pulito, senza upstream, nessun remote branch contiene HEAD.
- `fyp`: branch Claude `ded7bb9bb35a14497a034c2f3319947589cac669`, senza upstream/push; working tree non pulito per `errori.txt` untracked.
- Entrambi partono dai tip locali allora nominati main (`720deb5` e `457ca2c`). Il checkout fyp originale era detached su `457ca2c`; Claude lo ha portato su un branch nominato senza push.
- La baseline applicativa corrente fyp è `fbccad0`, quindi le osservazioni CI del catalogo basate su `457ca2c` sono stale.
- I worktree `prunable` sono ora **cinque**, non quattro: uno gestfyp, due nel clone fyp Claude, due nel clone fyp corrente. I cinque commit e branch esistono (`git show-ref`/`cat-file`), quindi il recupero è possibile. Non è stato eseguito prune o repair.

## 13. Ownership

L'owner remoto corrente è `Giovanni0797`; l'organization YouPong ASD non è dimostrata localmente. La raccomandazione è decidere governance, almeno due amministratori, 2FA/recupero, visibilità e permessi **prima** del Project completo.

Non è corretto dire che un Project personale debba necessariamente essere ricostruito:

- GitHub documenta il [trasferimento di repository e Projects da account personale a organization](https://docs.github.com/en/account-and-profile/how-tos/account-management/moving-your-work-to-an-organization).
- GitHub consente di [copiare un Project](https://docs.github.com/en/issues/planning-and-tracking-with-projects/creating-projects/copying-an-existing-project); copia viste, campi, draft, workflow salvo auto-add e insights, ma **non** item, collaboratori, link team/repository.
- Un Project può essere [collegato a repository con lo stesso owner/org](https://docs.github.com/en/issues/planning-and-tracking-with-projects/managing-your-project/adding-your-project-to-a-repository).
- I Project organization supportano ruoli/base permissions/team; i Project personali hanno collaboratori individuali: [gestione accessi](https://docs.github.com/en/issues/planning-and-tracking-with-projects/managing-your-project/managing-access-to-your-projects).

Scelta consigliata: se l'organization è imminente e i repository devono essere intestati all'ASD, creare direttamente lì riduce il rischio operativo. Se serve un campione prima, creare solo cinque issue nei repository attuali e nessun Project, oppure usare un Project temporaneo esplicitamente sacrificabile; non fondare la decisione sull'affermazione falsa “impossibile trasferire/copiare”.

## 14. Patch strutturata proposta

`claude_catalog_patch.json` contiene 25 operazioni proposal-only: correzioni fattuali, merge/split, nuovo task atleta, grafo, importer, template, manifest e ownership. Non codifica prezzi, formule o policy aperte e non è stata applicata agli artefatti Claude.

Attività obbligatorie prima di importare:

1. applicare la patch a `catalog_data.py`, rigenerare e produrre manifest commit/hash;
2. riconciliare GOV-05, CAL-08, SCO-08 e SEC-03 con codice/fonti;
3. rendere il grafo reciproco e riallineare priorità;
4. correggere importer fail-closed, manual body, Project v2, labels, rollback e redazione;
5. rimuovere `Closes #` come completion automatica;
6. decidere owner/organization e repository hub;
7. ripetere i 18 test locali e aggiungere test remoto in sandbox controllato;
8. importare cinque decisioni sicure, fermarsi e ottenere review/receipt;
9. ripetere copertura semantica, duplicati e AI simulation sugli ID/numeri reali.

## 15. Verdetti finali

### Verdetto A — Catalogo: **GO con correzioni**

La struttura 128/128, la gerarchia e la generazione riproducibile sono una base valida. Condizioni: applicare la patch, rigenerare/hashare, correggere le alterazioni semantiche e rieseguire la matrice. Non autorizza alcun import nello stato corrente.

### Verdetto B — Cinque issue campione: **GO dopo correzioni**

Condizioni: sostituire il campione con decisioni/read-only affidabili (GOV-001, GOV-002, GOV-003, GOV-005 corretto, GOV-006), owner/repository espliciti, label preflightate, search fail-closed, body/rollback sicuri, stop non aggirabile e receipt dopo cinque. Nessun Project finché l'ownership non è decisa.

### Verdetto C — Importazione completa: **NO-GO**

Riaprire il verdetto solo dopo campione revisionato, importer Project v2 realmente testato, decisione ownership, grafo reciproco, patch semantica completa e prove remote controllate di idempotenza/interruzione/rilancio/rollback. Lo script corrente non può realizzare il sistema GitHub Projects dichiarato.
