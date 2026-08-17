# Revisione indipendente — catalogo semantico FantaYouPong v3

## Verdetti

- **A. Catalogo v3: NO-GO.** La copertura per ID e il grafo strutturale sono corretti, ma PAY-08 perde requisiti, la formula incrocia livelli diversi, CI non copre fyp e restano duplicati/dipendenze mancanti.
- **B. Fixture delle cinque decisioni: NO-GO.** Tutte e cinque hanno divergenze body-wide sulle task sbloccate; nessuna ha una data limite e tre non hanno alternative concrete.
- **C. Prontezza per iniziare l'importer separato: NO-GO.** Il catalogo non e' ancora un input semanticamente stabile e il checksum esterno del manifest non verifica il blob approvato. Questo verdetto non valuta ne' autorizza l'importer o operazioni remote.

## 1. Snapshot verificato

| Repository | Branch | Commit analizzato | Parent | Working tree | Upstream |
| --- | --- | --- | --- | --- | --- |
| gestfyp | chore/task-catalog-v3-semantic | 7e62030e28e7f33745b4b43368c7915ddf7765be | ba5930ef725ea5d9e623aa6a686d76fdd62f8c94 | pulito | assente |
| fyp | chore/task-catalog-v3-semantic | 7f4aec11ce94592ee78935ebd76a29c3fc51faf3 | da4d43804d97641ea641bb09f043ccfff71f4ee2 | untracked preesistente errori.txt | assente |

Le refs remote locali non contengono i due commit e nessun branch ha upstream. Senza fetch/ls-remote — vietato dal perimetro — l'assenza assoluta di un push remoto non e' dimostrabile; localmente non vi e' evidenza di push. Il diff v2→v3 tocca solo `planning/**` e gli Issue Forms in gestfyp, e solo due Issue Forms in fyp: **zero file applicativi**.

Blob Git richiesti: `a030ffd7…`, `a302c18a…`, `4fcd4182…`, `2c9eab86…`, `9a5c20e…`: **5/5 coincidenti**, verificati con `git rev-parse COMMIT:path` sui byte Git, non sul working tree.

## 2. Differenze v2 → v3 e conteggi

- Totale: **227 → 235** (+8); container invariati a 52; work item **175 → 183**.
- Aggiunte: FYP-FEAT-102C, FYP-PAY-008D, FYP-PAY-008E, FYP-PAY-008F, FYP-PAY-008G, FYP-PAY-008H, FYP-SEC-003E, FYP-SEC-003F; rimosse: nessuna.
- Tipi v3: {"Bug": 2, "Decisione": 18, "Documentazione": 14, "Epic": 12, "Feature": 40, "Operazione": 15, "Ricerca": 11, "Task": 110, "Test": 13}.
- Priorita' work item: {"P0": 119, "P1": 48, "P2": 16}; readiness work item: {"Non pronta": 152, "Pronta per analisi": 30, "Solo review": 1}.
- Le 8 aggiunte sono 5 responsabilita' provisioning (D–H), 2 App Check (E/F) e 1 specifica leghe private (102C). Ventotto ID esistenti degli split sono stati riscritti; PAY-008C e' rimasta la versione v2.

## 3. Riconciliazione dei finding v2 nel perimetro semantico

| Finding v2 | Esito v3 | Evidenza |
| --- | --- | --- |
| V2-R002 | parzialmente recepito | 36 righe autoriali e split distinti, ma restano sovrapposizioni e perdite semantiche. |
| V2-R003 | parzialmente recepito | Negazione dell'atomicita' presente; PAY-08 perde passi espliciti e 008H e' artificiale. |
| V2-R007 | non recepito completamente | GOV-015 e i deliverable GOV-013 restano contaminati. |
| V2-R008 | non recepito | Fixture formalmente coerente in sezione 9, ma non idonea alla review umana. |
| V2-R009 | parzialmente recepito | 26/26 blob portabili; checksum esterno del manifest errato. |
| V2-R010 | parzialmente recepito | Task rollout distinte; Decisione ancora contaminata. |
| V2-R011 | parzialmente recepito | Sezione 9=grafo, ma altre sezioni contengono dipendenze/liste incoerenti. |
| V2-R012 | recepito | Diagnosi e fix mercato sono separati e corretti. |
| V2-R013 | recepito con parent facoltativo | Bug e Decision Forms hanno tutti i campi richiesti; parent resta optional. |
| V2-R014 | recepito | CAL-008 non e' bloccata da GOV-010; relazione related_to corretta. |
| V2-R016 | non recepito | Readiness ancora incoerente con blocker e body. |
| V2-R017 | recepito | Rimossi conteggi di call site; rischio qualificato correttamente. |
| V2-R018 | recepito per gli ID | Zero riferimenti a SCO-015; resta un self-reference semantico in VALIDATE-001. |

I finding importer V2-R001/R004/R005/R006/R015 sono intenzionalmente fuori perimetro e non sono stati riesaminati.

## 4. Findings v3 ordinati per severita'

| ID | Severita' | Problema |
| --- | --- | --- |
| V3-R001 | CRITICAL | P0-PAY-08 e' presente per ID ma perde Auth, profilo e squadra |
| V3-R002 | CRITICAL | La fixture dichiara idonee cinque decisioni che non lo sono |
| V3-R003 | HIGH | PAY-008H crea una divisione artificiale e un grafo incompleto sul credito tardivo |
| V3-R004 | HIGH | Il validatore di similarita' misura lessico, non equivalenza semantica |
| V3-R005 | HIGH | Formula atleta e scoring squadra sono distinti nel testo ma intrecciati nel grafo |
| V3-R006 | HIGH | Lo split CI e' atomico nel risultato ma assegnato al solo gestfyp |
| V3-R007 | HIGH | Le sei ricerche UX perdono la Definition of Done della roadmap |
| V3-R008 | HIGH | La Decisione App Check resta contaminata e incompleta |
| V3-R009 | HIGH | La task di migrazione deadline continua a prescrivere 60 minuti |
| V3-R010 | HIGH | Il checksum esterno del manifest non verifica il blob Git approvato |
| V3-R011 | HIGH | AI readiness contraddice blocker e simulazioni del catalogo |
| V3-R012 | HIGH | Restano duplicati e task multi-obiettivo fuori dalla soglia lessicale |
| V3-R013 | HIGH | Le dipendenze strutturate del sito non includono input dichiarati |
| V3-R014 | MEDIUM | GOV-013A e GOV-013B conservano un deliverable combinato |
| V3-R015 | MEDIUM | I 116 test verdi non coprono manifest e Issue Forms |
| V3-R016 | MEDIUM | SCO-014 combina prova e correzione condizionale |

Dettaglio strutturato, evidenza, impatto e correzione sono in `catalog_v3_findings.json`.

## 5. Copertura strutturale e semantica

Copertura strutturale: **128/128** roadmap ID, nessun ID rimosso e zero riferimenti residui a `FYP-SCO-015`. Copertura semantica: **non equivalente a 128/128**.

| Roadmap | Esito | Regressione semantica |
| --- | --- | --- |
| P0-PAY-08 | parziale | Auth, profilo e squadra non hanno criteri espliciti; 008H/CAL-008 sono sovrapposte. |
| P1-UX-01 | parziale | persi screenshot, severita' e soluzione per ogni problema. |
| P0-TEST-01 | parziale | task di fix solo gestfyp; fyp ha gap reali. |
| P0-SCO-03/P0-GOV-05 | incoerente | scoring squadra e formula atleta separati nel testo ma non nel grafo. |
| P0-WEB-02 | coperto con overlap | cinque categorie corrette, ma WEB-002C duplica WEB-007 e mancano dipendenze. |
| P0-CORE-01 | coperto | diagnosi e fix distinti, causa non predeterminata. |
| P0-SEC-03 | parziale | rollout distinto; Decisione GOV-015 contaminata. |

## 6. Split v3

| Gruppo | Issue | Classificazione | Issue con problemi |
| --- | --- | --- | --- |
| Mercato | 2 | atomico | 0 |
| Provisioning | 9 | parzialmente atomico | 5 |
| Pannello entitlement | 3 | parzialmente atomico | 1 |
| App Check | 6 | atomico | 1 |
| Sito | 5 | parzialmente atomico | 3 |
| Leghe private | 3 | parzialmente atomico | 1 |
| UX | 6 | atomico ma con perdita di DoD roadmap | 6 |
| CI | 3 | parzialmente atomico | 3 |

La matrice riga-per-riga, inclusi input/output/owner/scope/test/evidenze/rollback/DoD, e' in `catalog_v3_split_review.csv`.

### Provisioning

Tutte le issue PAY-008 negano esplicitamente una singola transazione Auth+Firestore e nessuna promette all-or-none. Orchestrazione, stato, idempotenza, compensazioni, retry, recupero, entitlement e credito sono nominalmente separati. Il risultato resta **parziale**: i passi Auth/profilo/squadra non sono enumerati; 008C promette accesso senza attendere entitlement/enforcement; 008H e CAL-008 si sovrappongono e il grafo omette il loro input diretto.

### Mercato

**PASS.** CORE-B02 riproduce, traccia auth/entitlement/query/mapping/BLoC/rendering, considera Future non completanti, rete, Rules/indici e produce causa dimostrata o ipotesi scartate; non corregge. CORE-B02-FIX dipende dalla diagnosi, implementa solo la causa dimostrata e trasforma il test rosso in verde.

### Sito, UX, leghe private e CI

- Sito: le cinque categorie richieste sono distinte e WEB-002A dichiara correttamente che nessuna pagina di contenuto serve per chiuderla. Restano overlap WEB-002C/WEB-007 e input non tradotti in dipendenze.
- UX: sei problemi e metriche realmente distinti; fallisce pero' il DoD comune della roadmap.
- Leghe private: decisione → specifica → scaffold e' nella direzione corretta; lo scaffold non decide requisiti, ma il requisito 'nessun codice morto' va chiarito rispetto al flag spento.
- CI: baseline, build e secret scanning sono distinti e non duplicano i gate; repository e copertura cross-repo sono errati.

## 7. Similarita' indipendente e duplicati

| Versione | Coppie sibling reali | Confronti campo | >=90% | >=80% | Media | Massima |
| --- | --- | --- | --- | --- | --- | --- |
| v2 | 38 | 190 | 189 | 190 | 99.93% | 100.00% |
| v3 | 78 | 546 | 0 | 0 | 33.86% | 76.00% |

I numeri Claude sono riproducibili solo interpretando 190/546 come **confronti di campo**, non come coppie di task. I campi v2 sono 5; quelli v3 sono 7. Normalizzazione: lowercase, rimozione titoli >8 caratteri, ID FYP/roadmap, punteggiatura e spazi; soglia implementata 80%, mentre il claim utente cita anche 90%.

Prove avversariali: duplicato semantico con sinonimi non rilevato (max 38,78%); esiti opposti con lessico simile segnalati (88,24%). Restano duplicati reali PAY-008G/LEG-005 e WEB-002C/WEB-007, piu' PAY-013C non atomica.

## 8. App Check, formula, 44, deadline e random beta

- **App Check:** rollout monitor-only/backend-admin/client/enforcement/kill switch/device test separato e transitive gate corretto; GOV-015 fallisce per deliverable contaminato e lista di annullamento incompleta.
- **Formula/scoring:** zero SCO-015; VALIDATE-001 e SCO-016 esistono e nessuna formula e' inventata. La direzione del grafo cross-layer resta errata e la ricerca contiene un self-reference.
- **44:** LATE_JOIN_CREDIT deciso, solo generale e zero mini; NO_LINEUP_DEFAULT_SCORE distinto e mini ancora aperte. CAL-008 non e' piu' bloccata da GOV-010. PAY-008H reintroduce pero' overlap e ordine incompleto.
- **Deadline:** GOV-016 registra 15 attuali contro 60 configurabili da roadmap e blocca CAL-004. CAL-004 continua impropriamente a prescrivere 60 in tre sezioni.
- **Random beta:** rimossi conteggi non riproducibili, rischio non qualificato come vulnerabilita', percorsi descritti come apparentemente fail-closed e test integrato production/no-write richiesto. La stessa issue non dovrebbe includere il fix condizionale.

## 9. Grafo

Risultato automatico: cicli=0, dangling=0, blocking non reciproci=0, related_to non simmetrici=0, P0 bloccate da priorita' inferiore=0. Archi blocked_by=151; related_to diretti=4 (due relazioni simmetriche).

La sezione 9 e' identica ai campi strutturati per 235/235. Mutazione in memoria: aggiunta una related_to simmetrica fra GOV-001 e GOV-002 senza rigenerare il testo; il validatore produce esattamente due errori `sezione 9 diverge dal grafo strutturato`. Il controllo funziona, ma non confronta input, criteri e liste di task sbloccate con il grafo.

## 10. Issue Forms

I blob Bug e Decision sono identici nei due repository e lo YAML e' valido.

| Form | Campo | Stato |
| --- | --- | --- |
| Bug | repository primario, componenti, blocked-by, riproduzione, fuori perimetro, regression test, rollback | obbligatori |
| Bug | parent | facoltativo |
| Decision | repository/ambito, blocked-by, alternative, decision maker, data limite, conseguenze, reversibilita', task sbloccate | obbligatori |
| Decision | parent | facoltativo |

Nessun campo richiesto dall'elenco e' assente. La numerazione delle label contiene duplicati (6/9 nel Bug; 6/7 nel Decision), difetto editoriale minore.

## 11. Fixture delle cinque decisioni

La fixture e' una copia byte-equivalente dei body/graph del catalogo per 5/5 e non contiene ID rimossi. Questo non la rende idonea: il generatore considera 'ha_opzioni' vero per la sola presenza della radice `opzion`, non richiede deadline e confronta il grafo solo con la sezione 9. Dettaglio in `catalog_v3_fixture_review.md`.

## 12. AI readiness P0

Catalogo: {'Non pronta': 98, 'Pronta per analisi': 20, 'Solo review': 1}. Revisione indipendente: {'Non pronta': 97, 'Pronta per analisi': 8, 'Non pronta — contraddittoria': 4, 'Solo review, non eseguibile ora': 1, 'Non pronta — incompleta': 1, 'Non pronta — duplicata': 1, 'Non pronta — da dividere': 1, 'Pronta per analisi con correzione': 1, 'Non pronta — repository errato': 2, 'Non pronta — dipendenze mancanti': 1, 'Non pronta — dipendenza mancante': 2}. Zero elementi sono marcati `Pronta per implementazione`. Tutti i 119 work item P0 sono nel CSV, inclusi i `Non pronta` con contraddizioni interne.

Le undici readiness pronte da retrocedere sono PAY-001/002/003/014, CAL-002C/004/008, SCO-014, LEG-006, SEC-007B e LAUNCH-002. LAUNCH-005 resta review-only per natura, ma non e' eseguibile finche' i blocker sono aperti.

## 13. Test eseguiti

Comando richiesto: `python -m unittest discover -s planning/tests` → **116 eseguiti, 0 failure/error, 18 skipped**. Ripartizione: 37 catalogo v3, 31 catalogo v2, 30 importer v2, 18 remoti placeholder skipped. Nel perimetro v3: struttura/coverage 4, ID 3, grafo 7, anti-copy 4, atomicita' 8, decisioni 4, readiness 3, fixture 4. Test manifest=0; Issue Forms=0.

Gli skip remoti non incidono sul verdetto. L'importer non e' stato revisionato, modificato o eseguito contro GitHub.

## 14. Manifest

Path relativi, repository distinti e hash su blob Git: PASS. Entry: 26/26. Commit contenitore gestfyp=7e62030e28e7f33745b4b43368c7915ddf7765be; commit contenuti dichiarato=ba5930ef725ea5d9e623aa6a686d76fdd62f8c94; fyp=7f4aec11ce94592ee78935ebd76a29c3fc51faf3. Il problema autoreferenziale e' descritto, ma l'auto-checksum consegnato non coincide: F5C7EAB3D7957960B1B92C45A1A40A75016FA54D6C39C76A980153401349CBA0 != 530C2F7B82297734DEDDEA6DC9A7C8BDFBA96215D8EC51DAFF75141E24998B81.

I byte degli artefatti restano ricostruibili dai commit e dai blob, quindi il difetto non cancella l'evidenza degli altri 26 file; impedisce pero' di dichiarare verificata la procedura del manifest. Dettaglio in `catalog_v3_manifest_review.md`.

## 15. Correzioni necessarie prima di stabilizzare l'input dell'importer

1. Ripristinare la copertura esplicita Auth/profilo/squadra e chiudere il modello CAL-008/PAY-008H.
2. Separare il grafo formula atleta/scoring squadra e correggere GOV-005/VALIDATE-001.
3. Rendere le task CI cross-repo o per-repository e ripristinare il DoD UX completo.
4. Correggere GOV-015, GOV-013A/B e CAL-004.
5. Eliminare overlap consensi/regolamento e aggiungere le dipendenze del sito.
6. Rigenerare le cinque decisioni con deadline, alternative e task sbloccate da fonte unica; rieseguire l'adversarial test.
7. Correggere il checksum canonico del manifest e aggiungere test manifest/Forms.
8. Ricalcolare AI readiness con uno scope analitico esplicito e senza contraddire lo stato del grafo.

Nessun file Claude, codice applicativo, importer, branch v3 o risorsa remota e' stato modificato.
