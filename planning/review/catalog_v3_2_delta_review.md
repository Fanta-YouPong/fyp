# Delta review indipendente — catalogo FantaYouPong v3.2

Data della review: 5 agosto 2026. Perimetro: sola lettura, v3.2 contro v3.1; importer e operazioni remote esclusi.

## A. Verdetti

- **Catalogo v3.2: NO-GO.** Snapshot, manifest, conteggi, copertura strutturale, grafo formale e PAY-008 sono dimostrati. Il gate fallisce per contraddizioni operative nelle task App Check, due cicli operativi impliciti WEB/LEG, una baseline CI `fyp` internamente contraddittoria e bypass riproducibili dei validatori.
- **Fixture delle Decisioni — idoneità strutturale: GO.** Le cinque Decisioni della fixture sono fedeli al catalogo, le regioni generate coincidono con il grafo e gli stati aperti di GOV-003/GOV-005 sono rappresentati senza valori inventati.
- **Review business delle sei Decisioni:**
  - `FYP-GOV-001`: **approvata come decisione organizzativa interna**;
  - `FYP-GOV-002`: **approvata**;
  - `FYP-GOV-003`: **Da chiarire**;
  - `FYP-GOV-005`: **Istruttoria richiesta**;
  - `FYP-GOV-006`: **approvata**;
  - `FYP-GOV-015`: **approvata**.
- **Prontezza per iniziare lo sviluppo separato dell'importer: NO-GO.** Il catalogo non è ancora un input semantico stabile. Il presente verdetto non autorizza test remoti né importazioni.

## B. Snapshot e perimetro

| Repository | Branch | HEAD verificata | Parent | Working tree | Upstream |
| --- | --- | --- | --- | --- | --- |
| gestfyp | `chore/task-catalog-v3-2-fixes` | `22d18a08c2a8e27f19eda3c22f32d2b45b3eb700` | `e00733043eed6cdc62993dc8cf0eeea176cf738d` | pulito | assente |
| fyp | `chore/task-catalog-v3-2-fixes` | `9d6ba32d5c63c9d1d685aaf7f71fb4a7fafaf3fd` | `7f4aec11ce94592ee78935ebd76a29c3fc51faf3` | solo `?? errori.txt` | assente |

Il checkout `fyp` usato è esclusivamente `C:\Users\gabri\FYP\FYPUSer\fyp`. `errori.txt` resta untracked; al controllo aveva 2.141 byte e SHA-256 `7ADDB2F81BD9BEDA4B96224785B1B6AF883A15CE67715CFC93ED78D503328B72`. Non esiste una baseline firmata del file, quindi si dimostra il valore attuale, non l'identità storica dei byte.

Il delta Git v3.1→v3.2 di `gestfyp` aggiunge 24 file, tutti sotto `planning/**`. Non modifica file applicativi, importer o artefatti storici v3/v3.1. Il repository `fyp` non ha delta v3.1→v3.2. Il comando richiesto sul test storico restituisce output vuoto:

I 24 path sono: `build_catalog_v3_2.py`, `build_manifest_v3_2.py`, `build_reports_v3_2.py`, `catalog_v3_2_bodies.py`, `catalog_v3_2_decisions.py`, `catalog_v3_2_patch.py`, la fixture, undici report Markdown/CSV, manifest e sidecar, catalogo JSON/CSV e i due file della suite `planning/tests/catalog_v3_2/`. Il dettaglio esatto è ricostruibile dal diff Git e dalle 28 entry `gestfyp` del manifest.

```text
git diff 7fd71d3a86b62226094da01144946f97e100bf27 -- planning/tests/catalog_v3_1/test_catalog_v3_1.py
```

Il no-op storico `or True` è quindi conservato come artefatto; nessuna scorciatoia `or True`, `and False`, `assertTrue(True)` o `assertFalse(False)` è presente nella suite attiva v3.2. La suite v3.2 aggiunge test reali, ma le prove avversariali indipendenti descritte sotto trovano ancora due bypass.

La dichiarazione in `catalog_v3_2_patch.py` secondo cui le issue non citate restano «byte-identiche» non è riproducibile: tutti i 240 oggetti hanno Markdown rigenerato e 108 hanno differenze strutturate anche escludendo `descrizione_markdown`. Non è una perdita di snapshot, perché il manifest congela i byte, ma rende imprecisa la descrizione del delta.

## C. Conteggi e delta

Conteggi riprodotti direttamente da `planning/task_catalog_v3_2.json`:

| Classe | Conteggio |
| --- | ---: |
| Container | 52 |
| Epic | 12 |
| Feature | 40 |
| Work item | 188 |
| Totale | 240 |
| P0 work item | 125 |
| P1 work item | 47 |
| P2 work item | 16 |
| Non pronta | 168 |
| Pronta per analisi | 20 |
| Solo review | 0 |

`Solo review=0` vale per i work item; i 52 container mantengono quella classificazione. Gli ID v3.1 e v3.2 coincidono: zero aggiunti, zero rimossi; `FYP-PAY-008H` è assente. I 128 valori canonici di `roadmap_id` presenti nel catalogo originario sono tutti presenti in v3.2, senza extra. Parent, repository, priorità, milestone, origine e mapping roadmap sono invariati dalla v3.1. La copertura strutturale è quindi **128/128**. La review delta non ripete l'audit semantico integrale dei 128 requisiti invariati; sui contenuti modificati non è emersa una perdita silenziosa, ma sono emerse le contraddizioni elencate nei finding.

## D. PAY-008

La catena richiesta è presente, reciproca e aciclica:

```text
FYP-PAY-007 → FYP-PAY-008C → FYP-PAY-008I → FYP-PAY-008J
→ FYP-PAY-008K → FYP-PAY-008G → FYP-CAL-008
```

`PAY-008C` dipende soltanto da `PAY-007`, produce email OTP verificata/password/nickname e non concede accesso. `PAY-008I` consuma esplicitamente quell'output e crea soltanto Firebase Auth; J crea i profili; K crea squadra e membership; G concede l'entitlement `ACTIVE`; CAL-008 attribuisce il solo credito tardivo dopo l'entitlement. Auth e Firestore non sono presentati come transazione unica e non compare promessa all-or-none cross-service.

Saga, idempotenza, stato persistente, compensazioni, retry e recovery restano assegnati rispettivamente a 008A/B1/B2/D/E/F. Input, output, criteri, test, evidenze, rollback e DoD sono presenti in tutte le issue del gruppo. Non risultano cicli formali o operativi impliciti. Classificazione: **completo e atomico**. Il dettaglio è in `catalog_v3_2_pay08_review.csv`.

## E. Decisioni e fixture

Per tutte le 18 issue di tipo Decisione:

- `blocks`, `blocked_by` e `related_to` sono mutuamente disgiunti;
- reciprocità e chiusura transitiva sono coerenti;
- regioni generate di opzioni, metadati, task sbloccate, outcome, scope e conseguenze coincidono con i campi strutturati;
- gli ID reali citati dal catalogo esistono.

La fixture contiene esattamente GOV-001, 002, 003, 005 e 006 e incorpora il body completo del catalogo. GOV-003 usa esclusivamente i placeholder simbolici `EARLY_BIRD_PRICE_TBD`, `STANDARD_PRICE_TBD`, `UNDER18_PRICE_TBD` e `PURCHASE_DEADLINE_TBD`; GOV-005 non contiene formula o coefficienti. Le Decisioni approvate hanno alternative concrete e una scelta; quelle aperte non hanno opzione selezionata. Nessuna delle cinque ha un deliverable di codice o deploy. Il giudizio business è solo di fedeltà rappresentativa, non fiscale, legale o sportivo.

## F. Validatori avversariali

Sedici mutazioni in memoria, senza scrittura sugli artefatti, hanno dimostrato correttamente il rifiuto di: deadline/decisore mancanti, meno di due opzioni concrete in una Decisione approvata, booleano come opzioni, task extra o mancanti nelle regioni, ID nei criteri fuori da `blocks`, intersezione `blocked_by∩blocks`, doppia relazione, deliverable implementativo, stesso `outcome_key`, approvazione senza scelta, ID inesistente e manomissione nella regione.

Due proprietà richieste non sono dimostrate:

1. due opzioni con lo stesso esito operativo ma `outcome_key` differenti passano; il validatore si fida della chiave auto-dichiarata;
2. una riga aggiunta dopo `fyp:unblocks:end` che dichiara sbloccata una issue presente soltanto in `related_to` passa, perché il controllo del perimetro ammette tutte le relazioni e verifica che la regione attesa sia una sottostringa, non l'intero contenuto.

Anche l'ownership è esatta ma non semantica: due parafrasi con artefatto, mutazione e output operativamente identici ma stringhe diverse non vengono rilevate. I controlli negativi corretti continuano a passare: lessico simile con esiti diversi, produttore/consumatore dello stesso artefatto e Decisione aperta senza scelta.

## G. GOV-015 App Check

Il decision contract di GOV-015 contiene tutti gli elementi richiesti: monitor-only; Android e iOS; esclusione di gestionale e sito; 1.000 richieste per piattaforma; 99% di richieste ufficiali riconosciute; zero errori critici e blocchi riproducibili; rollout graduale con autorizzazione per fase; kill switch; rollback immediato e soglia anomala >1%; audit; esiti positivo/negativo; permanenza monitor-only se le soglie non sono soddisfatte.

Il grafo distingue telemetria (`SEC-003`), backend (`003B`), client (`003C`), enforcement (`003D`), kill switch (`003E`) e device test (`003F`). Il body delle figlie contraddice però quel contratto:

- SEC-003B esclude il gestionale in obiettivo/perimetro/DoD, ma criteri, test e deliverable richiedono callable, console e traffico **admin**;
- SEC-003C esclude il web in obiettivo/perimetro/DoD, ma procedura, criteri e deliverable richiedono Android, iOS **e web**;
- SEC-003E conserva «interruttori admin e client» nonostante l'esclusione del gestionale;
- l'outcome generico negativo di GOV-015 rinvia/annulla tutte le task a valle, mentre il contratto specifico richiede che telemetria e monitor-only continuino.

Il report Claude `catalog_v3_2_appcheck_coverage.md` dichiara invece admin/web rimossi: la dichiarazione è smentita dal catalogo generato. È il principale finding bloccante.

## H. Ownership e scoring layers

- PAY-013D è l'unico owner dello smaltimento coda; PAY-013C è separata.
- CORE-006, PAY-017, SEC-008 e TEST-009 hanno superfici distinte (router UX, callable, Rules, test trasversali).
- WEB-007 dichiara di non pubblicare web, ma il suo criterio richiede di dimostrare che Web e PDF derivino dalla stessa fonte. Poiché WEB-002C, unico renderer web, è bloccata da WEB-007, il criterio crea un ciclo operativo implicito.
- LEG-005 dichiara di non scrivere l'entitlement, ma il criterio richiede che ogni entitlement riporti la versione dei consensi. PAY-008G è bloccata da LEG-005: secondo ciclo operativo implicito.
- SCO-004 dichiara correttamente `scoring-squadra`, ma il criterio «Ogni movimento» e il deliverable generico di PR non rendono l'ownership inequivocabile in tutte le sezioni. Non definisce comunque la formula atleta.

## I. LAUNCH-005

**PASS.** Readiness `Non pronta`; nessuna checklist firmata è inventata. Il body specifica che potrà diventare `Solo review` soltanto quando esisterà un artefatto reale identificato da path, link, hash e versione.

## J. CI cross-repository

### gestfyp

La lettura di `.github/workflows/ci.yml`, `deploy-beta-hosting.yml`, `functions/package.json` e `firebase.json` conferma TEST-008A: Flutter ha pub/get, format, analyze e test; Functions JavaScript ha `npm ci`, lint e test ma nessun build/transpile; le Rules usano emulatore, Node 22 e Java 21; il solo build web è nel deploy beta. Il gate proposto `flutter build web --dart-define=GESTFYP_ENV=beta` produce `build/web/index.html` e non inventa un build Functions.

### fyp

Nel solo checkout autorizzato: CI con `flutter pub get`, `flutter analyze`, `flutter test`; nove file di test; nessuna `functions/`; `google-services.json` tracciato; firma release con fallback debug; nessun hosting Firebase. Il comando non mutante di format ha restituito exit 1 e «61 file su 74» senza cambiare il working tree. `flutter build apk --debug` e il target `build/app/outputs/flutter-apk/app-debug.apk` sono coerenti con Gradle/Flutter, ma non sono stati eseguiti. La versione JDK del futuro job non è determinata dal repository. TEST-008C resta correttamente `Non pronta`.

TEST-001B è invece contraddittoria: dichiara fonte già fissata e altri cloni fuori perimetro, ma sezione repository, criteri, test e deliverable chiedono ancora di scegliere/confrontare cloni. Non è affidabile con il prompt minimo e contraddice l'autorizzazione dello snapshot.

Il remote locale `https://github.com/Giovanni0797/fyp.git` è un rischio di ownership/trasferimento da risolvere prima di attività future; non è stato contattato e non causa da solo NO-GO del catalogo.

## K. Audit delle quindici Decisioni

`planning/reports/catalog_v3_2_decision_audit.csv` contiene tutte le quindici GOV-001…014 richieste (oltre a tre Decisioni ulteriori). Per GOV-004, 007–014 la v3.1 non aveva uno `status` strutturato; v3.2 lo normalizza a `istruttoria richiesta`, coerente con lo stato aperto preesistente. Decision maker, deadline, conseguenze, selezione, `blocks` e `blocked_by` restano invariati. `related_to` perde soltanto archi ridondanti verso task già bloccate: GOV-004/PAY-004, GOV-007/LAUNCH-003+TEST-004, GOV-008/LAUNCH-005, GOV-010/SCO-009, GOV-012/CAL-005, GOV-013A/WEB-004 e GOV-013B/WEB-001.

La lettura specifica di GOV-011, GOV-013A e GOV-014 mostra modifiche alle regioni generate/normalizzazione, non rimozione di requisiti canonici. Le sei Decisioni autorizzate hanno invece le modifiche business dichiarate e sono state giudicate separatamente.

## L. Manifest

**PASS.** Catena verificata:

- contenuti `5c748b2c58add3b849da93a8afabb51bcc7a55ed`;
- contenitore `e00733043eed6cdc62993dc8cf0eeea176cf738d`;
- checksum/HEAD `22d18a08c2a8e27f19eda3c22f32d2b45b3eb700`;
- blob manifest `802e0522a742b1aa9e5a4d64d4b7a14362e178f7`;
- SHA-256 canonico `c781f22c8d3b74eb1d7bcaa67b5f2056a18867d6f2eb739b01f6ad6964a2b6d7`.

Tutte le 33 entry (28 gestfyp, 5 fyp) sono state ricostruite con `git cat-file`: path relativi/portabili, repository distinti, OID e SHA-256 corretti. Sidecar coerente. Il manifest v3.1 e il relativo sidecar sono byte-identici alla baseline e conservano SHA-256 `81e69e97b085fae83ddd04fda10ce62ebfe8a14664f5eebe0b1c3b10cffa58c0`.

## M. Test

```text
python -m unittest discover -s planning/tests
Ran 343 tests — OK (skipped=18)

python planning/build_catalog_v3_2.py --check
240 elementi v3.2 validi
```

Inventario indipendente: 31 v2 catalogo, 30 importer v2 fuori perimetro, 18 placeholder remoti, 37 v3, 61 v3.1, 166 v3.2 = 343. Gli ID unittest sono 343 e tutti univoci; nessuna doppia discovery, ereditarietà duplicante o parametrizzazione nascosta. Tutti e soli i 18 test remoti sono skipped; nessun test remoto è stato eseguito. La suite verde non supera i bypass avversariali e le contraddizioni semantiche reali.

## N. Findings ordinati per severità

| ID | Sev. | Area | Sintesi | Blocca A | Blocca B | Blocca D |
| --- | --- | --- | --- | --- | --- | --- |
| V32-R001 | Critical | App Check | Le figlie reintroducono admin/web esclusi e l'esito negativo contraddice monitor-only | sì | no | sì |
| V32-R002 | High | Ownership/grafo | WEB-007 e LEG-005 hanno criteri di output posseduti da task che esse bloccano | sì | no | sì |
| V32-R003 | High | Validator Decisioni | Una falsa task sbloccata dopo il marker passa se è soltanto `related_to` | sì | no | sì |
| V32-R004 | High | Validator Decisioni | Pseudo-opzioni equivalenti passano con `outcome_key` diverse | sì | no | sì |
| V32-R005 | High | CI/readiness | TEST-001B fissa il clone ma continua a richiederne scelta e confronto | sì | no | sì |
| V32-R006 | Medium | Ownership/scoring | Ownership parafrasata non rilevata; SCO-004 non è inequivoca in tutte le sezioni | no | no | sì |
| V32-R007 | Medium | Auditabilità | Il claim «issue non citate byte-identiche» è falso (240 render, 108 strutturate) | no | no | no |
| V32-R008 | Low | Ownership repo | Remote locale fyp ancora personale; rischio prima del trasferimento | no | no | no |

Evidenza, impatto e correzione richiesta sono strutturati in `catalog_v3_2_findings.json`. Nessun problema è stato corretto durante la review.

## O. Limiti della review

- Nessun server remoto, GitHub API/CLI, Firebase o Stripe è stato contattato.
- Importer, GraphQL e comportamento remoto sono esclusi.
- I comandi Flutter che potrebbero risolvere dipendenze o produrre build non sono stati eseguiti; la verifica CI è statica, salvo `dart format --output=none`.
- L'identità storica di `errori.txt` non è dimostrabile senza una baseline precedente.
- La copertura semantica integrale dei 128 requisiti non è stata ripetuta: la review verifica invarianti strutturali e delta v3.1→v3.2, come richiesto.
