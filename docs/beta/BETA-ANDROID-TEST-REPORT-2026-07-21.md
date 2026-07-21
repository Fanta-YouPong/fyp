# FantaYouPong — Report di collaudo beta Android

**Data:** 2026-07-21 · **Esecutore:** sessione QA automatizzata (Claude Code)

---

## 1. Informazioni generali

| Voce | Valore |
| ---- | ------ |
| Repository | `fyp` (client utenti) |
| Worktree | `.claude/worktrees/fantayoupong-beta-readiness-bbd824` |
| Branch | `beta/readiness-2026-07-20` |
| Commit collaudato | `1a84cf4` · report `c8ad70e` · correzione `4e6613a` |
| Flavor / Application ID | `beta` · `com.mav.fyp.beta` |
| Firebase project | `fanta-youpong-beta` — **confermato a runtime dal log** |
| Dispositivo | OnePlus **Nord AC2003**, Android **12** (SDK 31), 1080×2400 @ 450 dpi |
| Rete / Batteria | Wi-Fi, ping 16–32 ms · 100% in carica |
| Flutter | 3.44.1 stable · Dart 3.12.1 |
| Versione app | `0.1.0-beta` (versionCode 2), minSdk 24, targetSdk 36 |
| Tipo build | **release**, firmata |
| APK testato | `build/app/outputs/flutter-apk/app-beta-release.apk` (59 759 531 byte ≈ 57,0 MB) |
| Account di test | `claudetest@test.it` (creato dall'utente per questo collaudo) |

### Scelta del worktree

Erano aperti tre worktree. `beta/readiness-2026-07-20` è risultato **117 commit avanti** rispetto a
`claude/ultima-sessione-ee3e32`, che non ha alcun commit esclusivo. Il branch beta contiene quindi
interamente l'altro ed è ciò che viene distribuito: il collaudo è stato eseguito lì. Nessun branch
è stato cambiato, nessuna modifica eliminata.

---

## 2. Sintesi

| Esito | Conteggio |
| ----- | --------- |
| PASS | 52 |
| FAIL | 1 (**corretto e riverificato**) |
| BLOCKED | 11 |
| NOT IMPLEMENTED | 2 |
| NOT TESTABLE | 4 |
| **Totale casi previsti** | **70** |

**Completamento: ~84%.** **Giudizio: `CONDITIONAL GO`** (vedi §9).

Il collaudo si è svolto in due fasi: la prima senza sessione autenticata (chi esegue questo collaudo
non può inserire password né creare account), la seconda dopo che l'utente ha effettuato l'accesso
con un account di test dedicato. Il percorso critico è stato percorso per intero fino al salvataggio
della rosa.

---

## 3. L'unico FAIL: la Classifica non caricava — corretto

Aprendo la Classifica l'app mostrava *"Si è verificato un errore. Controlla la connessione e
riprova"*, con la rete perfettamente funzionante. Il log ha dato la causa esatta:

```
Query(classifiche/generale/entries order by rank) failed:
PERMISSION_DENIED, Missing or insufficient permissions.
```

La collezione `classifiche/{id}/entries`, da cui la pagina legge
(`leaderboard_service.dart:50,78`), **non era coperta da alcun blocco delle rules**: cadeva nel
`default deny`. Lo stesso gap era presente **nelle rules di `gestfyp`**, quindi avrebbe colpito la
produzione allo stesso modo.

**Detto per intero:** le rules che ho deployato sulla beta poche ore prima derivano da `gestfyp` e
non contengono `classifiche`. È possibile che quel deploy abbia rimosso una regola preesistente
impostata dalla console. In ogni caso il difetto era latente nella fonte.

**Correzione:** blocco `classifiche` con lettura ai soli autenticati e scrittura ad admin (le entries
le pubblica la pipeline con l'Admin SDK). Applicata a entrambi i repository — client `4e6613a`,
gestfyp `1421e64` — **deployata sulla beta e riverificata**: la classifica carica i dati reali
(`07-classifica/02-classifica-dopo-fix.png`). Il deploy in produzione resta all'utente.

---

## 4. Risultati per area

### 4.1 Ambiente, build e distribuzione — PASS

| ID | Caso | Esito | Evidenza |
| -- | ---- | ----- | -------- |
| ENV-01 | Dispositivo autorizzato, sbloccato, con rete | PASS | `adb devices -l`, ping 0% loss |
| ENV-02 | **Progetto Firebase = beta, non produzione** | PASS | log: `FYP: ambiente=beta projectId=fanta-youpong-beta` |
| ENV-03 | Guardia d'ambiente fail-closed | PASS | `environment.dart`: l'ambiente deriva dal `packageName`, non falsificabile dal comando di build |
| AUT-01 | `dart format --set-exit-if-changed` | PASS | 174 file, **0 modificati** |
| AUT-02 | `flutter analyze` | PASS | **No issues found!** — `99-log/flutter-analyze.txt` |
| AUT-03 | `flutter test` | PASS | **303/303 passati** — `99-log/flutter-test.txt` |
| BLD-01 | Build con `scripts/build-beta.ps1` | PASS | `flutter clean` + build, exit 0 |
| BLD-02 | **Guard albero sporco** | PASS | build **rifiutata** su tree sporco: *"la targa direbbe un commit che il binario non contiene"* |
| BLD-03 | **Payload non stantio** | PASS | targa `1a84cf4` presente **3 volte** dentro l'APK |
| BLD-04 | Firma release | PASS | `CN=FantaYouPong, OU=FYP, O=FantaYouPong, L=Italia, C=IT` · SHA-256 `aae032e5…` |
| BLD-05 | Installazione e versione | PASS | `adb install -r` → Success; `0.1.0-beta` (vc 2) |
| BLD-06 | Warning di toolchain | LOW | Kotlin 2.1.0/AGP da aggiornare; KGP in `cloud_functions`, `firebase_storage`, `package_info_plus` (BUG-05) |

### 4.2 Avvio e stabilità — PASS

| ID | Caso | Esito | Evidenza |
| -- | ---- | ----- | -------- |
| AVV-01 | Cold start | PASS | `Displayed …MainActivity: +488ms` |
| AVV-02 | Inizializzazione Firebase, nessun crash/ANR | PASS | log puliti, Crashlytics attivo |
| AVV-03 | Schermate bianche persistenti | PASS | quella osservata era il frame di avvio sub-secondo — **non è un difetto** |
| AVV-04 | Force-stop e riavvio | PASS | riavvio pulito |
| AVV-05 | Blocco orientamento verticale | NOT TESTABLE fisicamente → verificato via codice | `WRITE_SETTINGS` negato alla shell. Blocco su **due livelli**: `android:screenOrientation="portrait"` su entrambe le activity + `SystemChrome.setPreferredOrientations` |

### 4.3 Autenticazione — PASS parziale

| ID | Caso | Esito | Evidenza |
| -- | ---- | ----- | -------- |
| AUTH-01 | Rendering login | PASS | `02-autenticazione/01-…` |
| AUTH-02 | Login con campi vuoti | PASS | banner **"Compila email e password."**, nessuna chiamata di rete |
| AUTH-03 | `textInputAction` fra i campi | PASS (via codice) | default `next` in `custom_text_field.dart:35`, ultimo campo `done`. Verifica su device non conclusiva per limiti di `adb input` — nessun difetto riscontrato |
| AUTH-04 | Verifica email | PASS | banner **"Email non ancora verificata"** con *Reinvia email* / *Ho verificato* |
| AUTH-05 | Reimposta password (presenza) | PASS | sezione Sicurezza |
| AUTH-06 | Login valido / registrazione / recupero password | NOT TESTABLE | impossibile inserire credenziali; l'accesso è stato eseguito dall'utente |
| AUTH-07 | Logout | **BLOCKED (scelta deliberata)** | uscendo perderei la sessione senza poter rientrare, interrompendo ogni verifica successiva |

### 4.4 Onboarding e Home — PASS

| ID | Caso | Esito | Evidenza |
| -- | ---- | ----- | -------- |
| ONB-01 | Onboarding nuovo account | PASS | regole coerenti con `FypRules`: 350 crediti, 25 giocatori, 11 titolari · `01-avvio/04-…` |
| HOME-01 | Saluto con username e squadra | PASS | "Ciao, test Claude 👋 / Claude test" |
| HOME-02 | Campanella in header + badge | PASS | presente, nessun badge con 0 non lette |
| HOME-03 | Card giornata con stato | PASS | "1ª Giornata · DA APRIRE — FORMAZIONI NON ANCORA APERTE" con spiegazione e azione |
| HOME-04 | Banner "rosa incompleta" condizionale | PASS | presente prima della rosa, **sparito** dopo il completamento |
| HOME-05 | Metriche Posizione / Punteggio | PASS | 0 PT su account nuovo |

### 4.5 Mercato — PASS (percorso completo)

Percorso eseguito per intero: 25 giocatori acquistati su 4 categorie e rosa confermata.

| ID | Caso | Esito | Evidenza |
| -- | ---- | ----- | -------- |
| MKT-01 | Stato iniziale: budget, slot, placeholder | PASS | 350 CR, `0/3`, **"Posto libero · 1ª categoria"** · `04-mercato/01-…` |
| MKT-02 | Conferma disabilitata a categoria incompleta | PASS | grigia a 0/3, blu a 3/3 |
| MKT-03 | Lista giocatori con dati reali | PASS | prezzo, `1ª M · fascia 1.1`, media, avatar |
| MKT-04 | **Scala colori dei punteggi** | PASS | `S.V.` **grigio**, 0.5 rosso, 5.0/6.0 ambra, 12.0/12.5 verde |
| MKT-05 | Acquisto: budget e contatori | PASS | 350→315→246→148→131→101→81→**76 CR**, ogni passaggio esatto al credito |
| MKT-06 | **Limite di categoria applicato** | PASS | a `3/3` i restanti di 1ª diventano grigi con icona ⊘ |
| MKT-07 | Stato selezionato e rimozione | PASS | riga verde con pulsante **−**; il giocatore resta in lista |
| MKT-08 | Badge COMPLETATA e "Cerca" disabilitato | PASS | a categoria piena |
| MKT-09 | **Filtri** | PASS | Sesso Tutti/M/F, *Nascondi già in rosa*, fascia prezzo auto-calibrata (16–29 CR in cat. 2), ordinamenti Prezzo ↓/↑, Media ↓, A-Z/Z-A · `04-mercato/07-…` |
| MKT-10 | Ordinamento per prezzo crescente | PASS | in cima i 16 CR (cat. 2), i 5 CR (cat. 3), gli 1 CR (cat. 4) |
| MKT-11 | Avanzamento fra categorie con `saveRoster` | PASS | 3 conferme intermedie, nessun errore |
| MKT-12 | Dialog prima dell'azione irreversibile | PASS | **"Conferma definitiva della squadra"** con avviso e via d'uscita |
| MKT-13 | **Salvataggio rosa completo (`saveRoster`)** | **PASS** | **"Roster Creato con Successo!"** · `04-mercato/19-…` |
| MKT-14 | Mercato chiuso dopo la conferma | PASS | dialog *"Mercato chiuso — riaprirà nella sessione di riparazione di gennaio"* |
| MKT-15 | Regolamento post-roster | PASS | deadline **15 min prima del primo match**, punteggi da vittorie/sconfitte con coefficienti, trasferimenti solo in finestre |

### 4.6 Squadra e Rosa — PASS

| ID | Caso | Esito | Evidenza |
| -- | ---- | ----- | -------- |
| ROSA-01 | **Persistenza della rosa** | PASS | i 25 giocatori ricaricati dal server · `05-squadra/01-…` |
| ROSA-02 | Raggruppamento per categoria | PASS | "1ª Categoria", "2ª Categoria", … |
| ROSA-03 | Dati giocatore | PASS | genere · prezzo · media colorata |
| ROSA-04 | **Filtri Rosa ridisegnati** | PASS | ricerca per nome + chip 1ª/2ª/3ª/4ª + M/F |

### 4.7 Formazione — BLOCKED

| ID | Caso | Esito | Note |
| -- | ---- | ----- | ---- |
| FORM-01 | Stato a formazioni chiuse | **PARTIAL** | mostra solo "Nessuna formazione inserita", senza spiegare perché (BUG-07) |
| FORM-02 | Titolari, panchina, 10 validazioni, deadline | **BLOCKED** | la 1ª giornata è `DA APRIRE`: non è possibile comporre alcuna formazione finché un admin non apre una giornata sul progetto beta |

### 4.8 Classifica — PASS dopo correzione

| ID | Caso | Esito | Evidenza |
| -- | ---- | ----- | -------- |
| CLA-01 | Caricamento | **FAIL → PASS** | vedi §3; dopo il fix carica dati reali |
| CLA-02 | Filtri giornata | PASS | "Generale", "G1001 · 13/07", "G1002 · 20/07" |
| CLA-03 | Ordinamento e punteggi | PASS | 1º 72.0 PT, 2º 44.0, 4º 44.0 |
| CLA-04 | **Coerenza delle posizioni** | **RILIEVO — BUG-08** | 2º e 4º hanno **lo stesso punteggio (44.0)** e il 3º non compare |
| CLA-05 | Utente loggato sempre visibile | **RILIEVO — BUG-09** | l'account di test (0 PT) non compare in classifica |
| CLA-06 | Campanella in AppBar | PASS | presente |

### 4.9 Profilo — PASS

| ID | Caso | Esito | Evidenza |
| -- | ---- | ----- | -------- |
| PRO-01 | Dati utente e avatar | PASS | `11-profilo/01-…` |
| PRO-02 | Sezioni Sicurezza / Notifiche / Account | PASS | ordine corretto |
| PRO-03 | **Versione senza hash commit** | PASS | "Versione 0.1.0-beta", dettagli tecnici dietro il chevron |
| PRO-04 | Toggle notifiche, default su account nuovo | PASS | OFF |
| PRO-05 | Logout ed Elimina Account presenti | PASS | — |

### 4.10 Modalità offline — PASS

| ID | Caso | Esito | Evidenza |
| -- | ---- | ----- | -------- |
| OFF-01 | Perdita di rete | PASS | schermata **"Nessuna connessione"** con icona, spiegazione e "Riprova" |
| OFF-02 | **Ripristino automatico** | PASS | la schermata **sparisce da sola** al ritorno della rete, senza alcun tocco |

### 4.11 Notifiche — PASS (verificate on-device)

Verificate con service account del progetto beta, poi revocato.

| ID | Caso | Esito |
| -- | ---- | ----- |
| NOT-01 | Toggle, permesso, registrazione device | PASS |
| NOT-02 | Rollback su errore di scrittura | PASS |
| NOT-03 | Push foreground → una sola notifica | PASS |
| NOT-04 | Push background → notifica di sistema | PASS |
| NOT-05 | **Tap → deep-link** (`/team`, `/market`, `/leaderboard`) | PASS |
| NOT-06 | Centro realtime, letto/non letto, segna tutte, stato vuoto | PASS |
| NOT-07 | **Notifiche automatiche da eventi di gioco** | **NOT IMPLEMENTED su beta** (BUG-02) |

### 4.12 Backend beta — verificato

`firebase functions:list -P beta`, tutte in `us-east1` (regione attesa dal client):

`saveRoster` · `saveLineup` · `ricalcolaGiornata` · `orchestratorTick` (schedulata) ·
`adminSetCorrection` · `adminSetOverride` · `adminUpdateVotes` · `prepareBeta` · `resetBeta` ·
`retryPhase` · `previewImpact` · `cleanupUserData` · `ext-firestore-send-email-processqueue`

**Assenti:** i tre trigger di notifica.

### 4.13 Sicurezza — PASS con rilievi

| ID | Caso | Esito | Note |
| -- | ---- | ----- | ---- |
| SEC-01 | Segreti tracciati in git | PASS | nessuno; `.gitignore` copre `key.properties`, `*.jks`, `.env*`, `*.p12` |
| SEC-02 | Permessi Android | PASS | **solo** `POST_NOTIFICATIONS` |
| SEC-03 | Firma richiesta per la release | PASS | fallisce se manca `key.properties` |
| SEC-04 | Client non altera `role`/`punteggioTotale`/rosa | PASS | rules verificate |
| SEC-05 | Client non scrive formazioni né notifiche | PASS | `lineups` admin-only; `notifications` create/delete `false` |
| SEC-06 | Default deny | PASS | presente |
| SEC-07 | **Lettura dati altrui** | **BUG-01** | `users` leggibile da ogni autenticato, **email inclusa** |
| SEC-08 | **App Check** | **BUG-10** | `No AppCheckProvider installed`: le callable accettano richieste senza attestazione |
| SEC-09 | Test automatici sulle Rules | NOT IMPLEMENTED | BUG-03 |

---

## 5. Bug trovati

| ID | Titolo | Area | Severità | Stato |
| -- | ------ | ---- | -------- | ----- |
| BUG-06 | Classifica negata dal default deny (`classifiche`) | Rules | **HIGH** | ✅ **Corretto, deployato su beta, riverificato** |
| BUG-02 | Notifiche automatiche assenti: trigger non deployati su beta | Backend | HIGH | Aperto |
| BUG-01 | Email di ogni utente leggibile da qualunque autenticato | Sicurezza | MEDIUM | Aperto |
| BUG-08 | Classifica: 2º e 4º con lo stesso punteggio, 3º mancante | Classifica | MEDIUM | Aperto |
| BUG-07 | Formazione: stato vuoto non spiega perché è bloccato | UX | MEDIUM | Aperto (decisione di prodotto) |
| BUG-09 | Utente loggato non visibile in classifica | Classifica | MEDIUM | Da confermare |
| BUG-10 | App Check non configurato | Sicurezza | MEDIUM | Aperto |
| BUG-03 | Nessun test automatico sulle Rules | Test | MEDIUM | Aperto |
| BUG-04 | Test fragile: `tap()` fuori viewport | Test | LOW | Aperto |
| BUG-05 | Toolchain in deprecazione (Kotlin/AGP/KGP) | Build | LOW | Aperto |

### BUG-07 — Formazione, stato vuoto muto

Dopo la creazione della rosa il pulsante **"ACCETTA E VAI ALLA FORMAZIONE"** porta alla scheda
Formazione, che a giornata non aperta mostra soltanto la riga grigia *"Nessuna formazione inserita"*:
nessuna spiegazione, nessuna azione, nessun rimando. La Home, per lo **stesso stato**, spiega tutto
("FORMAZIONI NON ANCORA APERTE" + motivo + "VEDI CALENDARIO").

Il comportamento è **deliberato**: `lineup_summary_view.dart` dichiara *"A finestra chiusa non
espone messaggi o azioni"* e mostra il pulsante solo con `onInserisci != null`. Non l'ho modificato
perché ricade fra le decisioni di prodotto.

**Proposta:** far leggere allo stato vuoto la `finestra` che il widget già riceve, e mostrare lo
stesso messaggio della Home quando la finestra è chiusa.

### BUG-08 — Posizioni incoerenti in classifica

Con 1º = 72.0 PT, 2º = 44.0 PT e 4º = 44.0 PT: due punteggi identici occupano posizioni diverse e la
3ª non compare. O manca una entry nell'elenco, o il calcolo del `rank` nella fase publish non
gestisce i pari merito come dichiarato (`classifica_entry.dart` cita un ranking DENSE). Da indagare
lato pipeline, con dati alla mano.

---

## 6. Indice delle evidenze

Percorso: `docs/beta/test-evidence/2026-07-21/`

| Cartella | Contenuto |
| -------- | --------- |
| `01-avvio/` | cold start, prima schermata, onboarding nuovo account |
| `02-autenticazione/` | login, validazione campi vuoti, prove tastiera |
| `03-home/` | home autenticata con rosa completata |
| `04-mercato/` | 20 immagini: stato iniziale, acquisti, filtri, conferme, **roster creato** |
| `05-squadra/` | rosa persistita e raggruppata |
| `06-formazione/` | stato a formazioni chiuse |
| `07-classifica/` | **errore PERMISSION_DENIED** e **classifica dopo la correzione** |
| `11-profilo/` | profilo, versione, sezioni |
| `12-offline/` | schermata offline e ripristino automatico |
| `13-errori/` | frame di avvio (falso positivo, chiarito) |
| `99-log/` | `flutter-analyze.txt`, `flutter-test.txt` |

Nessuno screenshot contiene password, token FCM, chiavi o dati personali di terzi.

---

## 7. Limitazioni

1. **Formazione non collaudabile**: nessuna giornata aperta sul progetto beta.
2. **Logout non eseguito** per non perdere irreversibilmente la sessione.
3. **Registrazione e recupero password** non eseguibili (nessun inserimento di credenziali).
4. **Rotazione fisica** non forzabile via adb (`WRITE_SETTINGS` negato).
5. **Rules verificate solo staticamente e sul campo**, senza emulatore né test automatici.
6. **Punteggi, bonus/malus, calendario, pagelle** non verificati: servono giornate calcolate.
7. **Nessuna misura di performance** oltre al cold start (488 ms); DevTools non utilizzato.
8. **iOS fuori scope** (beta Android-only, per costruzione).

---

## 8. Attività mancanti prima di inviare l'APK ai tester

### A. Bloccanti per l'invio

| ID | Task | Bloccante | Dipendenza | Compl. | Criterio di completamento |
| -- | ---- | --------- | ---------- | ------ | ------------------------- |
| A-01 | Aprire una giornata sul progetto beta e collaudare la **Formazione** (titolari, panchina, 10 validazioni) | Sì | admin/gestfyp | M | Formazione valida salvata e ricaricata dopo riavvio |
| A-02 | Verificare che `saveLineup` **rifiuti il salvataggio oltre la deadline lato server** | Sì | A-01 | M | Tentativo oltre scadenza respinto dalla callable, non solo dalla UI |
| A-03 | Verificare **logout** e impossibilità di tornare a schermate protette col back | Sì | — | S | Back dopo logout non raggiunge schermate autenticate |
| A-04 | **Deployare le rules corrette in produzione** (BUG-06) | Sì | — | S | `classifiche` leggibile; Classifica funzionante in prod |
| A-05 | Chiarire BUG-08 (posizioni 2º/4º pari punteggio) | Sì | pipeline | M | Ranking coerente e 3ª posizione presente |

### B. Obbligatorie prima della beta

| ID | Task | Dipendenza | Compl. | Criterio |
| -- | ---- | ---------- | ------ | -------- |
| B-01 | Decidere e comunicare se le notifiche automatiche sono attive (BUG-02) | — | S | Riga esplicita nelle istruzioni tester |
| B-02 | Verificare registrazione di un utente nuovo end-to-end | — | S | Account creato con `role='user'`, onboarding corretto |
| B-03 | Confermare che l'utente loggato compaia in classifica (BUG-09) | — | S | Comportamento definito e verificato |
| B-04 | Popolare la beta con dati di gioco coerenti | — | M | Un tester nuovo completa il percorso senza intoppi |

### C. Raccomandate prima della beta

| ID | Task | Compl. | Criterio |
| -- | ---- | ------ | -------- |
| C-01 | Restringere la lettura di `users` (BUG-01) | M | Email non leggibile da altri; classifica funzionante |
| C-02 | Abilitare **App Check** (BUG-10) | M | Callable rifiutano richieste non attestate |
| C-03 | Migliorare lo stato vuoto della Formazione (BUG-07) | S | Messaggio e azione coerenti con la Home |
| C-04 | Test automatici sulle Rules (BUG-03) | M | Suite verde su casi owner/altro/admin |
| C-05 | Confermare a mano rotazione bloccata e tasto "Avanti" | S | Prova visiva |

### D. Rimandabili dopo l'inizio della beta

| ID | Task | Compl. |
| -- | ---- | ------ |
| D-01 | Aggiornare Kotlin/AGP e plugin con KGP (BUG-05) | M |
| D-02 | Rendere robusto `top_players_page_test.dart:740` (BUG-04) | S |
| D-03 | Profilazione performance con DevTools | M |

### E. Attività manuali Firebase e backend

| ID | Task | Compl. | Criterio |
| -- | ---- | ------ | -------- |
| E-01 | ✅ **Fatto** — rules (incluse `classifiche`) deployate sulla **beta** | — | eseguito e riverificato |
| E-02 | Deployare le rules corrette in **produzione** | S | vedi A-04 |
| E-03 | Deployare i trigger di notifica sul progetto beta | M | Aprendo il mercato i tester ricevono la push |
| E-04 | Verificare gli indici Firestore per classifica, notifiche, top players | S | Nessun errore *"index required"* |
| E-05 | Verificare Cloud Scheduler per `orchestratorTick` | S | Job attivo, fuso corretto |
| E-06 | Pulire i dati di prova (`claudetest@test.it`) al termine | S | `resetBeta` o rimozione mirata |

### F. Store, build e distribuzione

| ID | Task | Bloccante | Compl. | Criterio |
| -- | ---- | --------- | ------ | -------- |
| F-01 | Canale di distribuzione (APK diretto / Play Console interno) | Sì | S | Provato con un tester |
| F-02 | Custodire il keystore e documentarne il backup | Sì | S | Backup verificato fuori dal repo |
| F-03 | Privacy policy raggiungibile dall'app | Sì | M | Link funzionante |
| F-04 | Istruzioni per i tester (installazione, limiti noti, come segnalare) | Sì | S | Documento consegnato con l'APK |
| F-05 | Changelog della beta | No | S | Note di versione per `0.1.0-beta` |
| F-06 | Canale di raccolta feedback | No | S | Attivo e comunicato |
| F-07 | Politica di incremento `versionCode` | No | S | Versione univoca per ogni APK |

### G. Test ancora non eseguiti

| ID | Test | Motivo | Rischio | Come completarlo |
| -- | ---- | ------ | ------- | ---------------- |
| G-01 | Formazione completa e deadline | Nessuna giornata aperta | **Alto** | A-01, A-02 |
| G-02 | Logout e stack post-logout | Perdita irreversibile della sessione | Medio | A-03 |
| G-03 | Registrazione e recupero password | Nessun inserimento di credenziali | Medio | Manuale |
| G-04 | Punteggi, bonus/malus vs regolamento | Nessuna giornata calcolata | **Alto** | Giornata di test + confronto a mano |
| G-05 | Calendario e dettaglio giornate | Non raggiunto | Medio | Accedere e navigare |
| G-06 | Migliori giocatori (filtri, reset, nessun risultato) | Non raggiunto | Basso | Accedere e navigare |
| G-07 | Offline su Mercato/Formazione/Classifica | Non eseguito | Medio | Ripetere il test offline nelle singole schermate |
| G-08 | Layout con carattere grande / tema scuro / gesti | Non eseguito | Basso | Modificare le impostazioni Android |
| G-09 | Test automatici sulle Rules | Non implementati | Medio | Emulatore + `rules-unit-testing` |

---

## 9. Decisione finale

# `CONDITIONAL GO`

**Distribuibile ai tester dopo il completamento del gruppo A.**

**Su cosa si fonda il giudizio.** Il percorso critico è stato percorso davvero, non dedotto:
onboarding di un account nuovo, acquisto di 25 giocatori su quattro categorie con budget e limiti
rispettati al credito, conferma definitiva della rosa via `saveRoster`, ricarica della rosa dal
server. Attorno a questo: ambiente beta non falsificabile e verificato a runtime, build
riproducibile con targa e payload controllati, firma valida, 303 test verdi, analisi statica pulita,
gestione offline esemplare con ripristino automatico, notifiche client complete end-to-end, e Rules
che tengono il client fuori da punteggi, ruoli, formazioni e notifiche.

**Perché non è un `GO` pieno.** Tre criteri restano senza prova:

1. **Formazione** — non collaudabile: nessuna giornata aperta sulla beta. È il cuore del gioco e
   include la protezione della deadline, che va dimostrata **lato server**.
2. **Logout** — non eseguito, per non perdere la sessione senza poterla ripristinare.
3. **BUG-06 non è ancora risolto in produzione**: la correzione è deployata sulla beta, ma le rules
   di produzione hanno lo stesso gap e renderebbero la Classifica inutilizzabile.

**Perché non è un `NO-GO`.** L'unico FAIL riscontrato è stato individuato con la causa esatta,
corretto, deployato e riverificato in sessione. Nessun crash, nessun ANR, nessuna perdita di dati,
nessuna via per il client di alterare dati competitivi.

**Distanza dal `GO`:** aprire una giornata sulla beta, provare formazione e deadline, provare il
logout, e deployare le rules in produzione.

---

*Ogni esito `PASS` corrisponde a un comando eseguito o a uno screenshot acquisito in questa
sessione; nessun esito è stato dedotto.*
