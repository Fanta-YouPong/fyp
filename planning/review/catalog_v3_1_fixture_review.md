# Delta review indipendente — fixture Decisioni v3.1

## Verdetti

- **Idoneità strutturale alla sandbox: NO-GO.** Lo stato `istruttoria richiesta` è rappresentabile e non è il motivo del NO-GO; il blocco è la divergenza fra `blocks` e le liste presenti nei criteri di tutte e cinque le issue.
- **Review aziendale finale:** GOV-001/GOV-003/GOV-005 richiedono istruttoria; GOV-002/GOV-006 hanno alternative reali ma restano incoerenti finché il body non viene rigenerato.

La fixture incorpora `descrizione_markdown`; quindi la coerenza non può essere valutata soltanto sui campi strutturati. La sezione 5 generata è corretta, ma altre sezioni continuano a chiamare «task bloccate» insiemi differenti.

## Controllo per Decisione

| ID | Stato opzioni | Deadline | Extra nei criteri | Mancanti nei criteri | Review finale |
| --- | --- | --- | --- | --- | --- |
| `FYP-GOV-001` | istruttoria richiesta | presente | `FYP-GOV-002`, `FYP-GOV-003`, `FYP-PAY-001` | — | **istruttoria richiesta** |
| `FYP-GOV-002` | alternative concrete | presente | `FYP-LAUNCH-003` | — | **incoerente** |
| `FYP-GOV-003` | istruttoria richiesta | presente | `FYP-GOV-004`, `FYP-LEG-003`, `FYP-WEB-002A`, `FYP-WEB-002E` | `FYP-PAY-001` | **istruttoria richiesta** |
| `FYP-GOV-005` | istruttoria richiesta | presente | `FYP-DOC-002`, `FYP-SCO-003`, `FYP-SCO-004`, `FYP-SCO-VALIDATE-001` | `FYP-SCO-001`, `FYP-SCO-016` | **istruttoria richiesta** |
| `FYP-GOV-006` | alternative concrete | presente | `FYP-OPS-005` | `FYP-SCO-001` | **incoerente** |

## Campi strutturati

Per 5/5 sono presenti e non vuoti `decision_maker`, `decision_deadline`, `options`, `blocks`, `reversibility`, `consequences` e `required_evidence`. I campi `blocks` della fixture coincidono con quelli del catalogo. Le deadline sono regole relative verificabili, non date inventate.

Le alternative di GOV-002 e GOV-006 sono realmente distinte. GOV-001, GOV-003 e GOV-005 dichiarano correttamente `istruttoria richiesta` e specificano il deliverable necessario; non vanno presentate come pronte alla review finale.

## Perché l'auto-verifica è un falso positivo

`build_reports_v3_1.py` confronta `blocks` solo con `5_perimetro_incluso`; `nessun_id_extra_nel_body` considera inoltre leciti gli ID `related_to`. Non esamina criteri, deliverable o conseguenze, pur scrivendo nella fixture che `blocks` è fonte unica «in tutto il body».

Il test `test_unblocks_mismatch_rejected` termina con `or True`: passa anche se il validatore non segnala nulla.

## Condizioni per il GO sandbox

1. Generare dai campi strutturati ogni lista di task sbloccate presente nel body.
2. Impedire intersezioni tra `blocks`, `blocked_by` e `related_to` per la stessa coppia.
3. Far fallire il validatore sui tre casi oggi accettati: blocker=sbloccata, deliverable implementativo, pseudo-opzioni.
4. Rigenerare la fixture e rieseguire la review senza cambiare lo stato business delle tre istruttorie.
