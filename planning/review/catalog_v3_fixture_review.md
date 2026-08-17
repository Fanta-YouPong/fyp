# Revisione indipendente — fixture cinque Decisioni v3

Snapshot: gestfyp `7e62030e28e7f33745b4b43368c7915ddf7765be`; fixture blob `28eaeac2937969577f6790d1d99b2b2cd3f52a7d`.

## Verdetto

**NO-GO.** La fixture e' una copia esatta del catalogo, ma non e' adatta alla futura prova dell'importer finche' il contenuto delle cinque decisioni non e' coerente in tutto il body.

| ID | Parent | Blocked by | Blocks | Opzioni concrete | Data limite | Task sbloccate coerenti | Esito |
| --- | --- | --- | --- | --- | --- | --- | --- |
| FYP-GOV-001 | FYP-FEAT-GOV-01 | — | FYP-LEG-002, FYP-LEG-003, FYP-WEB-001 | no | no | no | NO-GO |
| FYP-GOV-002 | FYP-FEAT-GOV-01 | — | FYP-PAY-005, FYP-PAY-015 | si | no | no | NO-GO |
| FYP-GOV-003 | FYP-FEAT-GOV-01 | — | FYP-PAY-001, FYP-PAY-004 | no | no | no | NO-GO |
| FYP-GOV-005 | FYP-FEAT-GOV-01 | FYP-SCO-VALIDATE-001 | FYP-LEG-004, FYP-SCO-001, FYP-SCO-003, FYP-SCO-004, FYP-SCO-016, FYP-WEB-007 | no | no | no | NO-GO |
| FYP-GOV-006 | FYP-FEAT-GOV-01 | — | FYP-CAL-001, FYP-CAL-002A, FYP-SCO-001, FYP-SCO-002 | si | no | no | NO-GO |

## Problemi comuni

- 5/5: nessuna data limite nel body/fixture, nonostante il Decision Form la renda obbligatoria.
- 5/5: la lista dei criteri di accettazione non coincide con il grafo delle task sbloccate.
- 3/5: GOV-001, GOV-003 e GOV-005 non presentano alternative concrete; il check Claude passa sulla sola radice lessicale `opzion`.
- GOV-005: VALIDATE-001 (scoring squadra) blocca una decisione dichiarata esclusivamente formula atleta; l'AC tratta il blocker come task da sbloccare e cita DOC-002 fuori grafo.

## Divergenze per issue

### FYP-GOV-001

- Extra nei criteri rispetto al grafo: FYP-GOV-002, FYP-GOV-003, FYP-PAY-001.
- Relazioni del grafo assenti dai criteri: nessuna.
- Decision maker: Decisore: YouPong ASD + commercialista/consulente legale. Team di sviluppo come istruttore tecnico.
- Reversibilita': presente; conseguenze: presenti.

### FYP-GOV-002

- Extra nei criteri rispetto al grafo: FYP-LAUNCH-003.
- Relazioni del grafo assenti dai criteri: nessuna.
- Decision maker: Decisore: YouPong ASD + team di sviluppo. Team di sviluppo come istruttore tecnico.
- Reversibilita': presente; conseguenze: presenti.

### FYP-GOV-003

- Extra nei criteri rispetto al grafo: FYP-GOV-004, FYP-LEG-003, FYP-WEB-002A, FYP-WEB-002E.
- Relazioni del grafo assenti dai criteri: FYP-PAY-001.
- Decision maker: Decisore: YouPong ASD (direttivo). Team di sviluppo come istruttore tecnico.
- Reversibilita': presente; conseguenze: presenti.

### FYP-GOV-005

- Extra nei criteri rispetto al grafo: FYP-DOC-002.
- Relazioni del grafo assenti dai criteri: FYP-SCO-001, FYP-SCO-016.
- Decision maker: Decisore: YouPong ASD + referente sportivo. Team di sviluppo come istruttore tecnico.
- Reversibilita': presente; conseguenze: presenti.

### FYP-GOV-006

- Extra nei criteri rispetto al grafo: FYP-OPS-005.
- Relazioni del grafo assenti dai criteri: FYP-SCO-001.
- Decision maker: Decisore: YouPong ASD + team di sviluppo. Team di sviluppo come istruttore tecnico.
- Reversibilita': presente; conseguenze: presenti.

## Condizioni per GO

- Derivare tutte le liste di task sbloccate dal campo strutturato `blocks`, non solo la sezione 9.
- Aggiungere decision maker e data limite come campi fixture espliciti, non solo testo libero.
- Richiedere almeno due esiti realmente distinti oppure dichiarare che l'istruttoria professionale deve produrli prima della review.
- Correggere il livello di GOV-005 e rigenerare fixture/check senza booleani auto-dichiarati.
