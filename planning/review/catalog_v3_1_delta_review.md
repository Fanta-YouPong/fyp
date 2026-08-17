# Delta review indipendente — catalogo FantaYouPong v3.1

## Verdetti obbligatori

- **A. Catalogo v3.1: NO-GO.** I conteggi, UX, deadline e manifest sono corretti; restano un ciclo operativo implicito nel provisioning, fixture incoerenti e ownership duplicate.
- **B. Fixture — idoneità strutturale alla sandbox: NO-GO.** Il problema non è lo stato `istruttoria richiesta`: è la divergenza fra `blocks` e i criteri di tutte e cinque le Decisioni.
- **C. Review aziendale finale:** GOV-001 **istruttoria richiesta**; GOV-002 **incoerente**; GOV-003 **istruttoria richiesta**; GOV-005 **istruttoria richiesta**; GOV-006 **incoerente**.
- **D. Prontezza per iniziare lo sviluppo dell'importer separato: NO-GO.** Il catalogo non è ancora un input semantico stabile. Nessuna operazione remota è autorizzata.

## 1. Snapshot e delta reale

| Repository | Branch | Commit canonico | Parent | Working tree | Upstream |
| --- | --- | --- | --- | --- | --- |
| gestfyp | `chore/task-catalog-v3-1-fixes` | `7fd71d3a86b62226094da01144946f97e100bf27` | `32c6a87d95ef2e2839e2e15af7d3b03775b26463` | pulito | assente |
| fyp | `chore/task-catalog-v3-1-fixes` | `9d6ba32d5c63c9d1d685aaf7f71fb4a7fafaf3fd` | `7f4aec11ce94592ee78935ebd76a29c3fc51faf3` | solo `errori.txt` untracked preesistente | assente |

Il prefisso fyp del brief risolve univocamente al commit a 40 caratteri indicato. Il delta gestfyp modifica esclusivamente `planning/**` e due Issue Forms; il delta fyp modifica esclusivamente i due Issue Forms. **Nessun file applicativo.** Le refs locali non mostrano upstream; non è stata eseguita alcuna verifica remota.

Le sette fonti della review v3 sono state lette integralmente dal worktree di audit e non sono state modificate o copiate nei branch Claude.

## 2. Conteggi riprodotti

- Container: **52** (12 Epic, 40 Feature).
- Work item: **188**; totale **240**.
- P0 work item: **125**; P1=47; P2=16.
- Aggiunte: `FYP-PAY-008I`, `008J`, `008K`, `FYP-PAY-013D`, `FYP-TEST-001B`, `FYP-TEST-008C`.
- Eliminata: `FYP-PAY-008H`.
- Issue core modificate: **106**; confronto completo con campi derivati: **109**.

Il claim «circa 106» è riproducibile escludendo marker/Markdown e i nuovi campi derivati `decision`/`analysis_scope`. Il totale passa 235→240 con +6−1. I P0 passano 119→125: +6 nuove P0, −1 PAY-008H P0, +1 promozione di WEB-102 da P1 a P0.

## 3. Esito delle correzioni v3

| Area/finding v3 | Esito v3.1 |
| --- | --- |
| PAY-08 / credito tardivo | **parziale**: copertura nominale completa, ma ordine claim→Auth→entitlement errato |
| Formula atleta / squadra | **parziale**: direzione principale corretta, relazioni e criteri ancora ambigui |
| CI cross-repo | **recepito con dettaglio minore mancante** |
| UX DoD | **recepito** |
| App Check | **parziale** |
| Deadline 15/60 | **recepito** |
| Duplicati/ownership | **parziale** |
| Fixture Decisioni | **non recepito nel body completo** |
| AI readiness | **quasi recepito**, eccetto LAUNCH-005 |
| Manifest | **recepito** |

## 4. P0-PAY-08

Copertura nominale: Auth=008I; profili privato/pubblico=008J; squadra+membership=008K; entitlement=008G; stato=B2; idempotenza=B1; compensazioni=D; retry=E; recovery=F; claim=C; credito tardivo=CAL-008. Auth e Firestore sono esplicitamente separati, A nega l'atomicità cross-service e nessuna issue promette all-or-none.

PAY-008H è assente e CAL-008 è l'unico owner del credito, attivato dopo entitlement ACTIVE. PAY-008C non promette accesso anticipato, ma è **blocked_by 008G**: i dati che raccoglie sono necessari a 008I e quindi alla catena che porta a 008G. Classificazione del gruppo: **semanticamente incompleto**.

## 5. Formula atleta e scoring squadra

La sequenza concettuale risultati reali→voto atleta→scoring squadra→ledger→classifica è ora descritta. GOV-005 decide il voto atleta; VALIDATE-001 è solo correlata e non la blocca; SCO-016 implementa dopo GOV-005; zero self-reference, formule inventate o ID eliminati.

Resta però dual typing: GOV-005 classifica LEG-004/WEB-007 sia `blocks` sia `related_to`; i criteri chiamano bloccate task correlate e omettono SCO-001/SCO-016. SCO-004 conserva insieme versione formula e score run senza livello esplicito.

## 6. CI cross-repository

TEST-001 e 001B separano le baseline; 008A e 008C separano l'implementazione; 008B è l'unico secret scanning comune con perimetro esplicito. Clone canonico, workflow, gap, criterio rosso/verde ed evidenze sono descritti. Mancano i comandi/target di build esatti nelle due task di implementazione.

## 7. UX

**PASS 6/6.** Home, formazione, mercato, classifiche, profilo e accessibilità hanno metrica propria. Tutte richiedono evidenza iniziale, problema, severità, causa UX, soluzione proposta ed evidenza finale quando esiste una correzione; non sono copie dello stesso audit.

## 8. App Check

Telemetria, backend/admin, client, enforcement, kill switch e device test sono task distinte e l'enforcement è transitivamente dietro GOV-015. La decisione non contiene scoring. Non è però completa: usa campi decision generici, non fissa metriche/soglie/compatibilità/kill switch, dual-typa SEC-003 e omette E/F nell'esito negativo.

## 9. Deadline

**PASS.** GOV-016 registra 15 minuti implementati contro target roadmap 60 configurabili e decide valore/migrazione. CAL-004 implementa una fonte unica configurabile, non prescrive 60 nelle sezioni operative, include fallback sicuro e audit degli override.

## 10. Sito e duplicati residui

Le dipendenze WEB-002C→WEB-007/006, WEB-002D→WEB-102 e WEB-002E→LEG-005 sono nel grafo. Provider email e registrar hanno deliverable separati. SCO-014 è solo test production/no-write e apre un Bug separato se rosso.

Restano: contraddizione WEB-007/002C sulla pubblicazione web; ownership condivisa PAY-008G/LEG-005 sul riferimento consenso; PAY-013C conserva test/expected di PAY-013D; le quattro ex-clone hanno scope ancora identico e scorretto. Il validatore non rileva una parafrasi equivalente fuori dal piccolo dizionario di sinonimi.

## 11. Fixture e validator

I campi strutturati sono presenti e le tre istruttorie sono correttamente non pronte. Tuttavia tutte le Decisioni hanno criteri con ID diversi da `blocks`; dettagli nel report fixture. Delle dieci prove avversariali Decisioni, sette vengono respinte e tre passano impropriamente. I quattro casi dichiarati sui duplicati passano; una quinta parafrasi operativa equivalente non viene rilevata.

## 12. AI readiness

Le 17 variazioni sono riproducibili come 11 retrocessioni + 6 nuove P0. Le undici issue richieste sono tutte `Non pronta`; non esistono `Pronta per analisi` con blocker. TEST-001B è correttamente analitica senza blocker. LAUNCH-005 resta impropriamente `Solo review` senza checklist esistente.

## 13. Manifest

**PASS.** Blob `ab72308f1543048678a0038a64ec5c5eb0b31146`; SHA-256 canonico e sidecar `81E69E97…CFFA58C0`; 28/28 entry verificate in entrambi i repository. Builder e test usano `git cat-file`.

## 14. Issue Forms

Bug e Decision YAML sono validi, identici nei due repository, con ID univoci e numerazione non duplicata. Repository/componenti/blocked-by/regression test/rollback e maker/deadline/opzioni/conseguenze/reversibilità/task sbloccate sono obbligatori. `parent` resta facoltativo in entrambi.

## 15. Test

Comando richiesto: **177 eseguiti, 18 skipped, 0 failure, 0 errori**. Ripartizione: catalogo v2=31; v3=37; v3.1=61; importer v2 fuori perimetro=30; remoti placeholder skipped=18; v1=0. Nei 61 v3.1: Decisioni 11, duplicati 6, manifest 4, Forms 5.

La suite verde non supera le prove indipendenti: contiene il test no-op `or True` e non copre tre proprietà obbligatorie del validatore. Gli skip remoti non incidono sul verdetto.

## 16. Correzioni richieste prima di una nuova delta

1. Correggere il flusso PAY-008C→I→J→K→G senza concedere accesso anticipato.
2. Rigenerare criteri e body fixture esclusivamente da `blocks`; rendere disgiunte le relazioni.
3. Rendere rossi i tre test Decisione oggi accettati e rimuovere `or True`.
4. Completare GOV-015 e riallineare tutte e sei le task App Check.
5. Eliminare gli overlap WEB/consensi/PAY-013 e riscrivere lo scope delle quattro ex-clone.
6. Correggere LAUNCH-005 e fissare i comandi CI dopo le gap analysis.

Nessun catalogo/generatore/importer/codice applicativo o branch Claude è stato modificato; nessuna operazione remota è stata eseguita.
