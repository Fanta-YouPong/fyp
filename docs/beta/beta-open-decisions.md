# Decisioni aperte e decisioni prese

Aggiornato: 2026-07-20. Riferimento: audit 2026-07-17, §23.

---

## 1. Decisioni prese per QUESTA beta

| ID | Decisione | Scelta | Conseguenza operativa |
|---|---|---|---|
| D-01 | Regolamento | Beta **tecnica**, nessuna conformità dichiarata | Nessuna promessa di correttezza sportiva; `REG-01..04` fuori scope |
| D-02 | Scoring | **Simulato**, dichiarato in app e nella guida tester | Voti pseudocasuali; classifica senza valore |
| D-03 | Privacy formazioni | **Nascoste** prima della deadline | `lineups/current` leggibile solo dal proprietario |
| D-04 | Verifica email | **NON obbligatoria** in questa beta | Reinvio e stato restano visibili; vedi §2 |
| D-05 | Piattaforme | **Android-only** | Build beta su web/iOS fallisce esplicitamente |
| D-06 | Git | Branch remoti + PR, **nessun merge automatico** | Push e PR richiedono conferma esplicita |
| D-07 | Utenti esterni | **Nessuno** | Max 10 persone fidate del team |
| D-08 | Dimensione | ≤10 tester | Performance su scala non misurata né richiesta |

---

## 2. Verifica email — decisione consapevole, da riaprire

**Scelta:** non obbligatoria per questa beta tecnica.

**Perché:** §5.1 del regolamento la richiede, ma il regolamento non è approvato e la beta non dichiara conformità. Introdurre un gate su Auth ora amplierebbe il rischio (recupero account, rate limit, tester bloccati fuori) senza chiudere un rischio reale in un gruppo di 10 persone fidate.

**Stato attuale:** l'app mostra lo stato di verifica e permette il reinvio; nessun gate blocca Mercato o Formazione.

**Da fare prima di una beta con utenti finali:** il gate va applicato **sia** nel router client **sia** nelle Functions (`requireAuth`), con reinvio, refresh del token, rate limit e messaggi comprensibili. Finché non è fatto, il regolamento e la documentazione devono dire esplicitamente che la verifica non è bloccante — non si può lasciare il conflitto implicito.

---

## 3. Decisioni che servono PRIMA di coinvolgere utenti finali

Nessuna di queste è deducibile dal codice: richiede un responsabile umano.

| Tema | Domanda aperta | Chi decide |
|---|---|---|
| Regolamento | Quale versione è approvata e congelata? Il documento **non è presente su questo PC** | Owner di prodotto |
| Scoring reale | Da quale fonte arrivano i risultati veri delle partite? | Owner di prodotto |
| ~~Spareggi §13.2~~ | ✅ **DECISA il 2026-08-17 — vedi §3.1** | Owner di prodotto |
| Privacy | Chi approva informativa, termini, retention e consenso telemetria? | Responsabile legale |
| Supporto | Qual è il contatto di supporto per i tester? | Owner di prodotto |
| Cancellazione | La policy di conservazione degli `auditLogs` dopo la cancellazione account è accettabile? | Responsabile legale |
| Distribuzione | APK diretto, Firebase App Distribution o Play Closed Testing? | Owner di prodotto |

**Non ho inventato nessuna di queste risposte.** Una bozza generata automaticamente di informativa privacy non è una validazione legale e non va presentata come tale.

### 3.1 Spareggi §13.2 — DECISA il 2026-08-17: nessuno spareggio, pari merito

**La regola di spareggio è RITIRATA.** A parità di punti gli utenti restano a **pari merito**,
senza alcun vantaggio per chi ha giocato. Decisione dell'owner di prodotto.

Chiude la domanda aperta di §3 e **risolve BUG-106 come "by design"**, non come difetto: il
comportamento attuale — il rank dipende solo dal punteggio — era già quello corretto.

#### Conseguenza tecnica positiva

**L'ordinamento della classifica resta a chiave singola.** Nessun `orderBy` composto, e
soprattutto **nessun indice Firestore aggiuntivo** da creare e mantenere. Un criterio di
spareggio avrebbe richiesto un secondo campo nell'ordinamento, quindi un indice composto, con
il rischio di `failed-precondition` in produzione se l'indice non fosse stato creato prima del
deploy.

Resta valido quanto già documentato in `docs/AI_CONTEXT.md`: la classifica usa **dense rank**,
due pari merito hanno la *stessa* posizione, e si usa sempre il campo `rank` che arriva dal
server, mai l'indice nella lista.

#### Il punteggio d'ufficio: cosa serve e cosa esiste già

Il voto d'ufficio **44** (formazione non schierata, oppure iscrizione successiva alla deadline
della giornata — regolamento §8.7) è indipendente dalla decisione sugli spareggi, ma va
distinto dal punteggio guadagnato. Serve per tre motivi:

1. mostrare «44 d'ufficio» in UI invece di un punteggio muto;
2. rendere **idempotente** il backfill retroattivo — senza il flag, rilanciare lo script
   sommerebbe di nuovo su dati reali;
3. distinguere un 44 **guadagnato** da un 44 **assegnato**.

⚠️ **Il campo esiste già e non va aggiunto.** È `final bool ufficio` in
[lib/core/models/giornata_score_model.dart](../../lib/core/models/giornata_score_model.dart),
con il docstring che cita §8.7 e nota che in quel caso `dettaglio` è vuoto. Le tre esigenze
sopra sono quindi **già coperte dal modello**: il punto 2 riguarda lo script di backfill, che
deve leggere quel flag, non il modello.

#### Il valore 44 — costante nominata, e una cautela

Il valore va reso una **costante nominata**, marcata **PROVVISORIA**: va calibrata sotto il
**25° percentile dei punteggi reali**, che oggi non esistono perché l'algoritmo di scoring reale
non c'è (vedi `BUG-105`: scoring simulato, beta dichiarata tecnica). **Se 44 fosse superiore
alla media reale, la regola premierebbe chi non gioca** — l'opposto dell'intento.

⚠️ Due cautele prima di metterla in `lib/core/constants/fyp_rules.dart`:

- Oggi il 44 **non è hardcoded** in `lib/`: nel client compare solo in commenti e docstring, più
  `officeScore = 44.0` dentro `lib/future_features/head_to_head/contracts/`, che è codice
  fake-only disattivato. Il valore autoritativo vive nel backend (`scoring.js` in gestfyp).
- `fyp_rules.dart` è documentato in `AI_CONTEXT.md` come **specchio** di `validators.js` di
  gestfyp, con l'avvertenza esplicita: «le due copie possono divergere in silenzio: è una
  lacuna nota, non un invariante garantito». Aggiungere il 44 crea una seconda copia di un
  valore di dominio del backend, quindi un secondo punto di divergenza possibile. Va fatto
  sapendo questo, e la costante va marcata come specchio.

Esiste già una protezione da riusare: `test/last_matchday_ufficio_test.dart` costruisce
deliberatamente uno score d'ufficio con un punteggio **diverso** da 44, perché — come dice il
suo docstring — «finché il valore d'esempio è 44, una schermata che scrive 44 a mano sembra
corretta». È lo stesso errore già pagato una volta e documentato in `AI_CONTEXT.md` §«Il 44 come
stringa».

#### Il backfill retroattivo va tenuto separato da `tool/beta_fixtures/`

Sono due strumenti con rischi diversi e **non vanno mescolati**: `tool/beta_fixtures/` popola
**dati di test**, il backfill modifica **dati reali di utenti veri**. Condividere codice fra i
due significa che un errore nel primo può scrivere sui secondi. Vanno in cartelle distinte, con
il backfill dotato di dry-run e della verifica del flag `ufficio` per l'idempotenza.

---

## 4. Decisione tecnica in sospeso — app web beta per GestFYP

`firebase apps:list --project fanta-youpong-beta` mostra **una sola app registrata: l'Android del client**. Non esiste una web app per il pannello amministrativo.

**Per puntare davvero GestFYP su beta serve:**

```
firebase apps:create WEB "GestFYP Beta" --project fanta-youpong-beta
firebase apps:sdkconfig WEB <appId> --project fanta-youpong-beta
```

È un'operazione **live** sul progetto beta: richiede conferma esplicita, quindi non è stata eseguita.

**Nel frattempo il rischio è chiuso:** le operazioni distruttive sono rifiutate fuori dal progetto beta, il banner segnala l'ambiente in rosso, `.firebaserc` non ha più un alias `default` e lo script di deploy richiede `--project` esplicito.

---

## 5. Cosa NON è stato deciso da me

Per chiarezza, queste sono scelte che ho applicato come **default sicuri** su indicazione esplicita, non decisioni tecniche autonome: livello della beta, Android-only, scoring simulato, formazioni nascoste, nessun utente esterno, nessun deploy senza conferma, produzione mai toccata.

Se una di queste cambia, cambia anche il verdetto.
