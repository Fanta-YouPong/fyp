# Piano di test remoto sandbox — importer v2

**Stato:** non eseguibile sulla v2 `38af1321612a`. Prima vanno implementati Project v2, relazioni, resume e rollback; questo documento non autorizza operazioni remote.

## Vincoli e prerequisiti

- organization/account e due repository **sandbox sacrificabili**, mai `Giovanni0797/fyp` o `Giovanni0797/gestfyp` reali;
- Project v2 sandbox vuoto e owner esplicito;
- `gh` autenticato con token temporaneo, scope minimi `repo` e `project`, nessun token nei log;
- catalogo fixture di cinque decisioni corrette, hashato e senza riferimenti ai repository reali;
- autorizzazione umana separata per create, rollback e cancellazione delle sole fixture;
- log JSON redatto, run ID e receipt conservati come evidenza.

## Gate 0 — verifica statica, nessuna rete

1. Tutte le mutazioni GraphQL devono avere un call site coperto da test mock.
2. Il fake server deve dimostrare find/create Project, field option, add item, sub-issue, blocking e delete item.
3. `--resume` deve caricare la run, validare catalog hash/mode e saltare operazioni già confermate.
4. `--rollback` deve essere eseguibile e limitato agli ID Project/issue registrati dalla run.

**Pass:** suite locale verde e zero costanti GraphQL orfane. La v2 corrente fallisce questo gate.

## Gate 1 — preflight read-only

Eseguire soltanto comandi di lettura: `gh auth status`, risoluzione owner, repository, Project, label, milestone e field schema. Salvare risposte redatte.

**Pass:** owner/repo/project coincidono con la sandbox; scope presenti; nessuna mutazione registrata nell'audit log.

## Gate 2 — cinque issue

1. Lanciare `--apply-sample` una sola volta.
2. Verificare esattamente cinque issue e zero sesta issue.
3. Verificare marker unico, body preservabile, label/milestone, item Project, valori di ogni campo, parent e dipendenze native.
4. Interrompere il processo dopo la terza issue in una seconda sandbox; usare `--resume` e verificare totale finale cinque, senza duplicati.
5. Compilare receipt solo dopo review umana delle cinque issue.

**Pass:** 5 issue, 5 item, 0 duplicati, relazioni esatte, journal/receipt coerenti con hash e owner.

## Gate 3 — secondo apply

Rieseguire sullo stesso catalogo.

**Pass:** `created=0`, `project_items_added=0`, `relations_added=0`, nessun body manuale perso e nessuna label estranea rimossa.

## Gate 4 — fault injection

- search: timeout, 502, JSON invalido, duplicato ambiguo;
- GraphQL: rate limit, partial errors, field option mancante;
- interruzione dopo issue create, dopo add item, dopo set field e dopo relation.

**Pass:** abort fail-closed; resume riparte dal primo side effect non confermato; nessuna nuova issue dopo search incerta.

## Gate 5 — rollback

Creare nella sandbox una issue preesistente manuale, una creata dalla run e una aggiornata dalla run. Eseguire rollback.

**Pass:** chiusa solo la issue creata; body/title/label dell'aggiornata ripristinati byte-per-byte; preesistente invariata; rimossi solo gli item Project aggiunti dalla run; Project/field/label/milestone non cancellati.

## Gate 6 — decisione full

Il full import può essere valutato solo se tutti i gate precedenti hanno receipt firmata, output allegato e nessuna deviazione. Un fallimento riporta il verdetto a **NO-GO**.

