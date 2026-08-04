<!-- Compila tutte le sezioni. Una PR senza evidenze non viene revisionata. -->

## Issue collegata

Closes #<!-- numero issue -->

- **ID catalogo FYP**: `FYP-…`
- **Riferimento roadmap**: `P0-…` (§…)
- **Tipo**: Epic / Feature / Task / Bug / Decisione / Ricerca / Documentazione / Test / Operazione

## Cosa cambia e perché

<!-- Sintesi in 3-5 righe. Il "perché" deve corrispondere alla motivazione della issue. -->

## Perimetro

- **Incluso**:
- **Fuori perimetro** (dichiarato nella issue e rispettato):

> Se questa PR fa più di quanto la issue chiedeva, spiega perché qui — oppure
> togli l'extra e aprine una issue separata.

## File modificati e motivazione

| File | Motivazione |
| --- | --- |
|  |  |

## Schema, API o contratti introdotti

<!-- Collection Firestore, enum, callable, endpoint, campi Project. "Nessuno" se non applicabile. -->

## Criteri di accettazione

<!-- Copia i criteri dalla issue e spunta solo quelli dimostrati da un'evidenza. -->

- [ ]
- [ ]

## Test eseguiti — con output

```text
<!-- Incolla l'output reale. "Passano tutti" non è un'evidenza. -->
```

- [ ] `flutter analyze && flutter test`
- [ ] `dart format --output=none --set-exit-if-changed .`
- [ ] `npm --prefix functions test`
- [ ] `npm --prefix functions run test:emulator` (richiede Java 21)
- [ ] Prove su device o emulatore (allegate sotto)
- [ ] Test di regressione che **falliva prima** della correzione (obbligatorio per i Bug)

## Evidenze

<!-- Screenshot, log, registrazioni, timeline di tracing. -->

## Vincoli architetturali rispettati

- [ ] La logica autorevole vive nel **backend**; il client non decide prezzi, entitlement, deadline, punteggi, classifiche o badge.
- [ ] Le operazioni economiche, gli import, le score run e i crediti sono **idempotenti**.
- [ ] Nessuna data, prezzo o policy **hardcoded** nel client.
- [ ] Ogni modifica amministrativa sensibile produce **motivazione e audit**.
- [ ] Nessun segreto nel repository.
- [ ] Nessun `random`/mock può raggiungere la produzione.
- [ ] Le nuove collection hanno **rules esplicite**.

## Rischi residui

## Rollback

<!-- Come si annulla questa modifica. Deve essere concreto: revert, feature flag, procedura. -->

## Divieti — conferma

- [ ] Nessun **deploy** eseguito.
- [ ] Nessun **merge** eseguito.
- [ ] Nessun **push su `main`**.
- [ ] Nessuna **cancellazione** di dati o risorse.
- [ ] Nessuna modifica a **Stripe live** o a **Firebase production**.
- [ ] Nessuna **migrazione dati**.
- [ ] Nessuna issue di terzi chiusa o modificata.
- [ ] Non ho inventato prezzi, formula di scoring, policy legali, date o provider.

## Prossime attività

<!-- Ordinate. Se questa PR sblocca altre issue, elencale con "unblocks #<n>". -->
