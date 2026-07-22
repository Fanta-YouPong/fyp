# Preparazione beta — Analisi e decisioni (Fase 1 + 2)

**Data:** 2026-07-21 · **Stato:** analisi conclusa, **nessuna modifica effettuata**, in attesa di decisioni.

---

## 1. Ambiente identificato

| Voce | Valore | Come l'ho accertato |
| ---- | ------ | ------------------- |
| Progetto beta | **`fanta-youpong-beta`** | Admin SDK: `sa.project_id`; app a runtime: `FYP: ambiente=beta projectId=fanta-youpong-beta` |
| Progetto produzione | `fanta-youpong` | `gestfyp/.firebaserc` → `default` |
| Tipo ambiente in uso | **BETA** (separato da produzione) | Progetti Firebase distinti, non solo flavor |
| Guardia anti-scambio | Attiva e non falsificabile | `environment.dart`: l'ambiente deriva dal `packageName`, non da un define omissibile |
| Guardia lato ops | `config/ops.betaProjectId = "fanta-youpong-beta"` | Le funzioni beta possono confrontarsi con questo valore |

**Conclusione:** l'ambiente è correttamente separato. Le operazioni di pulizia sulla beta **non toccano la produzione**, a condizione di usare sempre `-P` esplicito (vedi Rischio 2).

---

## 2. Tre rischi da conoscere prima di qualunque operazione

### 🔴 RISCHIO 1 — Il backend deployato NON è sul branch corrente di gestfyp

Sulla beta sono deployate **13 funzioni**. Il branch attualmente attivo in `gestfyp`
(`feat/notifiche-backend`) ne contiene **3**.

| Dove | Funzioni | File |
| ---- | -------- | ---- |
| **Deployato su beta** | 13 | — |
| `feat/notifiche-backend` (attivo) | 3 | manca `admin_beta.js`, `orchestrator.js`, `lineup_window.js`, `market.js`, `audit.js`, `phases/` |
| `beta/backend-readiness-2026-07-20` | 12 | **è questo il backend reale** |
| `consolidation/design-ready` | 12 | idem |

**Conseguenza:** un `firebase deploy --only functions` dal branch corrente **cancellerebbe 9 funzioni
deployate** — fra cui `orchestratorTick`, `prepareBeta`, `resetBeta`, `ricalcolaGiornata`. Il backend
beta smetterebbe di funzionare.

Il mio lavoro sulle notifiche (`ae8b69a`) è stato committato su questo branch impoverito: **non va
deployato così com'è**, va prima ribasato sul branch giusto.

### 🔴 RISCHIO 2 — `gestfyp` punta a PRODUZIONE per impostazione predefinita

```json
{ "projects": { "default": "fanta-youpong" } }
```

Non esiste alias `beta`. Ogni `firebase deploy` senza `-P` da `gestfyp` colpisce la **produzione**.
Combinato col Rischio 1, un comando distratto danneggia l'ambiente reale.

**Rimedio proposto:** aggiungere l'alias `beta` a `gestfyp/.firebaserc` (modifica non distruttiva).

### 🟠 RISCHIO 3 — La chiave service account non è stata revocata

```
C:\Users\gabri\.secrets\fanta-youpong-beta-firebase-adminsdk-fbsvc-8fa653b746.json  (21/07)
C:\Users\gabri\.secrets\fyp-beta-sa.json                                            (16/07)
```

Sono **due** credenziali admin complete, attive su disco. Ne ho usata una in sola lettura per questo
inventario. Servirà anche per il reset; **dopo, vanno revocate entrambe**.

---

## 3. Inventario reale del database beta

Rilevato il 2026-07-21 in sola lettura.

### 3.1 Collection radice

| Collection | Doc | Contenuto |
| ---------- | --- | --------- |
| `players` | **1400** | Anagrafica giocatori reali |
| `users` | 14 | Profili |
| `fantagiornate` | 5 | Calendario |
| `config` | 4 | `beta`, `market`, `ops`, `season` |
| `mail` | 6 | Coda estensione email |
| `auditLogs` | 6 | Storia operazioni admin |
| `automation` | 1 | Stato orchestratore |
| `classifiche` | 0 doc padre | Le entries vivono in `classifiche/{id}/entries` |

### 3.2 Utenti (Auth 14 = Firestore 14, allineati)

| Categoria | Chi | Note |
| --------- | --- | ---- |
| **Admin** | `fantayoupong@gmail.com` | custom claim `{"admin":true}` **e** `role=admin`. Unico admin |
| **Seed di sviluppo** | `test1@test.it` … `test8@test.it` (`beta-test-user-1..8`) | Creati il 18/07. Alcuni con `lineups`, `scores`, punteggi (72, 44) |
| **Persone reali** | `gabrieleantonioricucci@gmail.com` (rosa 25, lineups) · `amelie@gmail.com` (pt 44, rosa 25) | |
| **Prove tecniche** | `g@g.com` (ha `devices` — il device notifiche) · `beta20a@test.it` (rosa 25) · `claudetest@test.it` (rosa 25, budget 76) | Creati durante i collaudi |

### 3.3 Calendario

| ID | Stato | Inizio | Deadline | Sub |
| -- | ----- | ------ | -------- | --- |
| `beta-test-history` | calcolata | 13/07 18:20 | 13/07 17:20 | `results` |
| `beta-test-target` | calcolata | 20/07 20:35 | 20/07 20:20 | `results`, `votes` |
| **`g01`** | **programmata** | **23/07 18:30** | **23/07 18:15** | — |
| `g02` | programmata | 25/07 13:00 | 25/07 12:45 | — |
| `g03` | programmata | 27/07 18:30 | 27/07 18:15 | — |

### 3.4 Configurazione

| Doc | Contenuto rilevante |
| --- | ------------------- |
| `config/market` | `isMercatoAperto: false`, `chiusuraAt` 20/07, `chiusoAt` 20/07 → **mercato CHIUSO** |
| `config/beta` | `calendarTemplate` con le giornate → è la fonte di `prepareBeta` |
| `config/ops` | `enforceDeadline: true`, `svRate: 0.15`, `schedulerIntervalMinutes: 5`, `betaProjectId`, `alertEmails` |
| `config/season` | `deadlineMinutes: 15` |

---

## 4. Tabella delle azioni proposte

| Risorsa | Contenuto attuale | Dipendenze | Azione proposta | Motivo | Rischio | Ripristino | Decisione |
| ------- | ----------------- | ---------- | --------------- | ------ | ------- | ---------- | --------- |
| `players` | 1400 reali | Rose, voti, classifiche, statistiche | **MANTENERE** | Ricrearli è costoso e non serve al test | — | Backup | **D5** |
| `users` seed `beta-test-user-1..8` | 8 finti, con punteggi e formazioni | Classifiche, scores | **ELIMINARE** | Falsano classifica e statistiche | Nessuno: sono finti | Backup | **D3** |
| `users` reali (gabriele, amelie) | rose e punteggi | scores, lineups | **DECISIONE** | Sono persone vere che ripartiranno da zero | Perdono i dati | Backup | **D1** |
| `users` prova (`g@g.com`, `beta20a`, `claudetest`) | rose, devices | devices | **ELIMINARE** | Residui dei collaudi | Nessuno | Backup | **D3** |
| Admin `fantayoupong@gmail.com` | claim admin | Tutte le operazioni admin | **MANTENERE SEMPRE** | Senza, nessuno può amministrare | Blocco totale | — | **D2** |
| Auth (account) | 14 | Documenti users | **DECISIONE** | Dipende se i tester si registrano da soli | — | Non ripristinabile | **D1** |
| Rose (`roster`) | 7 utenti con 25 | saveRoster, classifiche | **AZZERARE** | I tester devono rifarle | — | Backup | incluso in D1 |
| Formazioni (`lineups`) | 5 utenti | snapshot, calcolo | **AZZERARE** | idem | — | Backup | incluso in D1 |
| `scores` | 6 utenti | classifiche | **AZZERARE** | Punteggi di prova | — | Backup | incluso in D1 |
| `classifiche/*/entries` | popolate | publish | **AZZERARE** | Rigenerate dal calcolo | — | Rigenerabile | incluso in D1 |
| `fantagiornate` `beta-test-*` | 2 calcolate | results, votes | **ELIMINARE** | Storia finta che sporca la classifica | — | Backup | **D4** |
| `fantagiornate` `g01..g03` | programmate | Finestra formazione | **RIGENERARE** da template | Date coerenti col test | — | `prepareBeta` | **D4** |
| `config/market` | chiuso | saveRoster | **RIAPRIRE** | I tester devono comprare | — | — | **D6** |
| `config/beta`, `ops`, `season` | validi | Tutto | **MANTENERE** | Configurazione della lega | Alto se persa | Backup | **D5** |
| `auditLogs` | 6 | — | **MANTENERE** | Storia operazioni; `resetBeta` non li tocca mai | — | — | — |
| `mail` | 6 in coda | Estensione email | **SVUOTARE** | Code vecchie di prova | Nessuno | — | consigliato |
| `automation` | stato tick | orchestratorTick | **AZZERARE** | Riparte pulito | — | — | incluso in D1 |
| Token FCM (`users/*/devices`) | 1 (`g@g.com`) | Notifiche | **ELIMINARE** con l'utente | Token orfani inutili | — | Si rigenera | incluso in D1 |

---

## 5. Lo strumento di reset **esiste già**

Non serve scrivere uno script: `resetBeta` è deployato e implementa tre modalità con conferma
testuale obbligatoria, audit non cancellabile e **admin mai toccati**.

| Modalità | Conferma | Cosa fa |
| -------- | -------- | ------- |
| `resultsOnly` | `RESET-RESULTS` | Conserva account, rose e formazioni. Cancella voti, results, scores, override, classifiche, snapshot, automazione. Azzera `punteggioTotale`. Giornate → `programmata` |
| `scenarioReset` | `RESET-SCENARIO` | Come sopra **+ cancella rose e formazioni**, azzera acquisti, **rigenera il calendario dal template**, riapre il mercato |
| `full` | `RESET-FULL-DELETE-ACCOUNTS` + `iUnderstand:true` | Come sopra **+ elimina gli account beta** (Auth + documenti) |

`prepareBeta` rigenera il calendario da `config/beta.calendarTemplate` e apre il mercato.

**Il pannello UI esiste** (`lib/features/admin/beta_panel_page.dart`): Prepara beta, Reset beta con
le tre modalità, calendario, retry fase, ricalcolo, link a voti e audit.

> **Nota sul `dry-run`:** `resetBeta` **non** ha una modalità di prova. Posso aggiungerla, oppure
> sostituirla con un backup completo pre-reset (che è comunque necessario). Vedi **D8**.

---

## 6. Il problema della finestra formazione (richiesta #2)

### Regola attuale

`functions/lineup_window.js` (server) e `schieramento_window.dart` (client) applicano la stessa regola:

1. target = prima giornata **non `calcolata`** ordinata per `dataInizio`;
2. finestra **APERTA solo se `target.stato === 'aperta'` E `now < deadline`**
   (deadline assente ⇒ `dataInizio − 15 min`);
3. in ogni altro caso CHIUSA.

### Perché oggi è chiusa

Il target è **`g01`, stato `programmata`**, inizio 23/07. Poiché lo stato non è `aperta`, la finestra
è chiusa: è esattamente il "periodo morto" che vuoi eliminare — l'app mostra *"FORMAZIONI NON ANCORA
APERTE"* pur mancando due giorni alla giornata.

### Modello proposto

**La modificabilità della formazione deriva dalla deadline, non dallo stato della giornata.**

```
target = prima giornata non calcolata, ordinata per dataInizio
APERTA  ⇔  esiste target  ∧  now < deadline(target)  ∧  nessun override "chiuso" attivo
```

Con `deadline(target) = deadline ?? dataInizio − deadlineMinutes` (già `config/season.deadlineMinutes = 15`).

Conseguenze:
- una giornata `programmata` lontana **è schierabile** — risolve la richiesta;
- superata la deadline la giornata si blocca e, appena `calcolata` (o comunque non più prima in
  ordine), il target passa alla successiva: **nessun periodo morto**;
- `stato` torna a descrivere il ciclo di vita della giornata (programmata → in corso → chiusa →
  calcolata), non il permesso di scrivere.

### Casi limite e trattamento proposto

| Caso | Trattamento |
| ---- | ----------- |
| Nessuna giornata futura | Stato esplicito *"Nessuna giornata in calendario"* — **non** un errore generico. Server **fail-closed**, client fail-open solo per il messaggio |
| Giornata senza deadline | Fallback `dataInizio − deadlineMinutes` (già presente su entrambi i lati) |
| Due giornate con date sovrapposte | Ordinamento per `dataInizio`, tie-break sull'ID: deterministico |
| Giornata annullata/rinviata | **Manca uno stato dedicato** → vedi **D7** |
| Punteggi non calcolati ma deadline passata | Target resta quella giornata ma è chiusa; la successiva si apre solo quando la prima è `calcolata`. **Alternativa:** passare subito alla successiva. Vedi **D7** |
| Riapertura eccezionale | Override admin esplicito, auditato e con scadenza |
| Deadline modificata dopo salvataggi | Le formazioni salvate restano; lo snapshot congela alla deadline |
| Pagina aperta durante il cambio | Il client mostra lo stato aggiornato **e** il server rifiuta comunque: `enforceDeadline: true` |
| Fuso orario / ora del device | Già corretto: il server usa il proprio orologio, il client non è mai fonte di verità |
| Doppio salvataggio | Esiste `lineup_save_race_test.dart`; da riverificare dopo la modifica |

**Punti di modifica:** `functions/lineup_window.js`, `lib/.../schieramento_window.dart`, più i test
gemelli (`schieramento_window_test.dart`, test server).

---

## 7. Pannello beta (richiesta #3) — cosa manca davvero

| Funzione richiesta | Stato |
| ------------------ | ----- |
| Aprire/chiudere il **mercato** | ❌ **da creare** (oggi lo fa solo `prepareBeta`/automazione) |
| Aprire/chiudere la **formazione** | ❌ **da creare** |
| Selezionare la giornata | ⚠️ parziale (il calendario c'è) |
| **Punteggi casuali** | ❌ **da creare** — ma `config/ops.svRate = 0.15` suggerisce che una generazione esista già nella pipeline: da riusare, non duplicare |
| Avviare il calcolo | ✅ `ricalcolaGiornata`, `retryPhase` |
| Stato corrente di mercato/formazione/giornata | ⚠️ parziale |
| Ultima modifica + quale admin | ✅ `auditLogs` + `audit_log_page.dart` |
| Ripristinare l'automatico | ❌ **da creare** (dipende dal modello override) |
| Errori delle operazioni backend | ✅ audit + `alertEmails` |
| Sicurezza admin | ✅ `requireAdmin` nelle callable + claim + `role=admin` |

**Modello override proposto:** un documento `config/betaOverride` con
`{risorsa, stato, giornataId, adminUid, timestamp (server), motivo, scadenza, statoPrecedente}`.
Le funzioni pure (`mercatoAperto`, `finestraSchieramento`) consultano l'override **prima** della
regola automatica; "ripristina automazione" cancella il documento. Nessuna sovrascrittura reciproca:
l'override, finché esiste, vince sempre.

> **Superato (22/07/2026).** Questa proposta è stata implementata in forma
> diversa: il documento autorevole è `adminConfig/betaOverride` (chiuso a
> *tutti* i client, admin compresi, perché contiene uid ed email
> dell'amministratore), affiancato dalla proiezione pubblica
> `config/statoBeta` senza dati personali. `config/betaOverride` non è mai
> esistito. Riferimento: `gestfyp/docs/controlli-beta.md`.

---

## 8. Decisioni richieste

| # | Decisione | Opzioni | Consiglio |
| - | --------- | ------- | --------- |
| **D1** | Livello di reset | `resultsOnly` · `scenarioReset` · `full` | **`full`** — hai chiesto che i tester partano *realmente* da zero, e ci sono account di prova da eliminare |
| **D2** | Admin da preservare | solo `fantayoupong@gmail.com` · anche il tuo | `resetBeta` preserva già gli admin. **Consiglio: dare il claim admin anche a `gabrieleantonioricucci@gmail.com`** prima del reset, altrimenti quell'account viene eliminato |
| **D3** | Account di prova e seed | eliminare tutti · tenerne alcuni | **Eliminare tutti**: falsano classifica e statistiche |
| **D4** | Giornate `beta-test-*` | eliminare · conservare | **Eliminare**: sono storia finta già calcolata |
| **D5** | `players` (1400) e `config` | mantenere · rigenerare | **Mantenere** entrambi |
| **D6** | Mercato dopo il reset | aperto · chiuso | **Aperto** (`scenarioReset`/`full` lo riaprono da soli) |
| **D7** | Giornata con deadline passata ma non calcolata | resta target (bloccata) · si passa subito alla successiva | **Passare alla successiva**: è la lettura letterale della tua richiesta ("non deve esistere un periodo in cui l'utente non possa inserire una formazione") |
| **D8** | `dry-run` sul reset | aggiungerlo · backup completo | **Backup completo**: più utile di una simulazione, e comunque necessario |
| **D9** | Registrazione tester | autonoma · account predisposti | **Autonoma**: mette alla prova anche la registrazione, mai collaudata |
| **D10** | Calendario per il test di domani | template attuale (23/07) · giornata dedicata con deadline vicina | **Giornata dedicata**: con date reali non potresti provare il blocco post-deadline |
| **D11** | Branch backend | ribasare su `beta/backend-readiness` · altro | **Ribasare**: obbligatorio, altrimenti il deploy distrugge il backend |
| **D12** | Chiavi service account | revocare dopo · tenere | **Revocare entrambe** a fine lavori |

---

## 9. Cosa NON ho fatto

Nessuna scrittura, nessuna cancellazione, nessun deploy, nessun cambio di branch. L'unica operazione
eseguita è stata la lettura dell'inventario qui sopra.
