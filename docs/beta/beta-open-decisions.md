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
| Spareggi §13.2 | Quale criterio a parità di punti? Oggi il rank è deciso **solo** dal punteggio | Owner di prodotto |
| Privacy | Chi approva informativa, termini, retention e consenso telemetria? | Responsabile legale |
| Supporto | Qual è il contatto di supporto per i tester? | Owner di prodotto |
| Cancellazione | La policy di conservazione degli `auditLogs` dopo la cancellazione account è accettabile? | Responsabile legale |
| Distribuzione | APK diretto, Firebase App Distribution o Play Closed Testing? | Owner di prodotto |

**Non ho inventato nessuna di queste risposte.** Una bozza generata automaticamente di informativa privacy non è una validazione legale e non va presentata come tale.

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
