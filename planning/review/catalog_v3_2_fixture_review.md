# Fixture Decisioni v3.2 — review indipendente

## Verdetto strutturale

**GO.** Lo stato business aperto di GOV-003 e GOV-005 è rappresentato correttamente e non impedisce l'uso della fixture come input strutturale. Questo GO non autorizza importazioni o test remoti.

Fixture analizzata: `planning/fixtures/sample_decisions_v3_2.json`, ricostruita dal commit canonico v3.2.

## Controlli comuni

- ID fixture: esattamente `FYP-GOV-001`, `002`, `003`, `005`, `006`; nessun extra e nessun mancante.
- Per ogni voce: record `decision`, `blocks`, `blocked_by`, `related_to`, marker e `descrizione_markdown` coincidono con il catalogo.
- Il body completo contiene regioni generate coerenti per opzioni, meta, task sbloccate, outcome, scope e conseguenze.
- `blocks ∩ blocked_by`, `blocks ∩ related_to` e `blocked_by ∩ related_to` sono vuoti.
- Tutti gli ID citati esistono; nessun ID rimosso è presente.
- Nessuna Decisione della fixture produce codice, configurazione o deploy come deliverable.

## Esito per Decisione

| ID | Stato rappresentato | Alternative/scelta | Valori inventati | Coerenza grafo/body | Verdetto |
| --- | --- | --- | --- | --- | --- |
| FYP-GOV-001 | approvata come decisione interna | 3 alternative concrete; donazione selezionata | nessun parere professionale dichiarato | coerente | GO strutturale |
| FYP-GOV-002 | approvata | 3 alternative concrete; pagamento esterno senza rimandi selezionato | nessuna approvazione store promessa | coerente | GO strutturale |
| FYP-GOV-003 | da chiarire | nessuna scelta; istruttoria prezzi esplicita | solo placeholder simbolici, nessun importo | coerente | GO strutturale |
| FYP-GOV-005 | istruttoria richiesta | nessuna scelta; fonte/formula ancora da istruire | nessuna formula o coefficiente | coerente | GO strutturale |
| FYP-GOV-006 | approvata | alternative concrete; parser FITeT selezionato | nessun collaboratore/URL inventato | coerente | GO strutturale |

## Review business delle sei Decisioni autorizzate

La fixture tecnica contiene cinque elementi; GOV-015 è verificata nel catalogo ma non aggiunta alla fixture campione.

| ID | Classificazione verificata | Motivo |
| --- | --- | --- |
| FYP-GOV-001 | approvata come decisione organizzativa interna | record datato e attribuito; esplicita assenza di certificazione/parere esterno |
| FYP-GOV-002 | approvata | scelta selezionata e fallback non inventato |
| FYP-GOV-003 | Da chiarire | prezzi e data restano placeholder; nessuna scelta |
| FYP-GOV-005 | Istruttoria richiesta | nessuna formula inventata; fonte e validazione ancora richieste |
| FYP-GOV-006 | approvata | scelta di fonte dati selezionata con alternative conservate |
| FYP-GOV-015 | approvata | contratto App Check selezionato e completo; le contraddizioni sono nelle task figlie, non nello stato della Decisione |

La review non esprime giudizi fiscali, legali o sportivi sulle scelte.

## Limite dei validatori

La fixture corrente è coerente, ma il validatore non garantisce due proprietà generali:

1. una falsa riga «task sbloccata» dopo il marker passa se cita una issue soltanto `related_to`;
2. opzioni operativamente equivalenti passano se l'autore assegna `outcome_key` differenti.

Questi gap bloccano il catalogo/importer come sistema, ma non smentiscono la coerenza statica dei cinque record congelati.

