# FantaYouPong — Esecuzione beta readiness

**Data:** 2026-07-19 → 2026-07-20
**Obiettivo:** beta **tecnica interna**, Android-only, max 10 persone fidate, dati sacrificabili, scoring simulato dichiarato.
**Base:** audit del 2026-07-17 (`fantayoupong-beta-readiness-audit-2026-07-17.md`).

---

## 1. Basi Git canoniche — verificate, non assunte

L'audit citava `beta-prep` (`094474e`) e `claude/fantayoupong-audit-e31716` (`271a1be`). Entrambi erano avanzati. La verifica ha trovato una trappola.

| Repo | Base scelta | HEAD di partenza | Perché |
|---|---|---|---|
| fyp | `consolidation/design-ready` | `be3e059` | `beta-prep` è ancestor stretto; il diff aggiunge solo design system, theme, responsive e docs (+2078/−78) e **non cancella nulla** |
| gestfyp | `consolidation/design-ready` | `6c033a0` | contiene sia `main` sia il branch di audit; diff dal branch di audit = 3 file / +12 righe, nulla cancellato |

**Trappola trovata:** `gestfyp/main` (`ee10f50`) è **−9027 righe** rispetto al branch di audit. Non contiene `orchestrator.js`, `scoring.js`, `phases/`, `votes_gen.js` né il pannello admin — `git ls-tree main` non trova nulla della pipeline. Stesso nome di branch del repo client, contenuto completamente diverso. **Un deploy da `main` avrebbe cancellato il backend beta.**

Branch di lavoro creati (nessun rebase, reset o sovrascrittura di worktree esistenti):

- fyp → `claude/beta-readiness-2026-07-20`
- gestfyp → `claude/backend-beta-readiness-2026-07-20` (nuovo worktree dedicato)

Intoccati: `fyp-claude-ui` (redesign UI/UX), `C:\Users\gabri\FYPUSer\fyp`, tutti gli altri worktree gestfyp.

---

## 2. Baseline registrata

| Componente | Comando | Esito iniziale |
|---|---|---|
| Client | `flutter analyze` | 0 issue |
| Client | `flutter test` | 232/232 |
| Client | `flutter build apk --release --flavor beta` | **FAIL** — `Crashlytics Gradle plugin 3 requires Google-Services 4.4.1 and above` |
| Backend | `npm run lint` | **FAIL** — 7378 errori `linebreak-style` |
| Backend | `npm test` | 101/101 |
| Backend | `npm run test:emulator` | 43/43 |

Toolchain: Flutter 3.44.1 / Dart 3.12.1, JDK 21 (Temurin 21.0.11), Node 20.17.0, npm 11.8.0, Firebase CLI 15.19.0, Android SDK build-tools 36.1.0.

Il fallimento lint era **solo su Windows**: `.gitattributes` diceva `* text=auto` e `core.autocrlf=true` materializzava CRLF, mentre `eslint-config-google` impone LF. La CI Linux passava, quindi il difetto era invisibile in pipeline. Risolto con `eol=lf`: i blob erano già LF, quindi **zero diff di contenuto e blame intatto** — non le 7378 righe riscritte che l'audit avvertiva di evitare.

---

## 3. Matrice delle task

| ID | Stato iniziale verificato | Intervento | Test | Esito | Commit |
|---|---|---|---|---|---|
| BLK-01 | Release non costruibile; fallback silenzioso a debug key | google-services 4.4.2; firma fail-closed; GIT_SHA; versionCode 2 | build reale + `apksigner` | **Chiuso** | `4a07376` |
| BLK-02 | Flavor e `FYP_ENV` indipendenti | Guardia su `packageName` reale, pre-`initializeApp` | 11 | **Chiuso** | `3a84e11` |
| BLK-03 | Pannello su produzione; 2 write dirette non protette | Guardia progetto + banner + `.firebaserc` + script fail-closed | 15 | **Chiuso** (vedi §6) | `839ec4e` |
| BLK-04 | Bozza azzerava la rosa; `rosterCompletatoAt` risposto | Bozza separata + transazione + timestamp congelato | 8 | **Chiuso** | `d11531a`, `2151cde` |
| BLK-05 | Denylist di 6 campi; `rosterCompletatoAt` scrivibile | Allowlist + validazione tipi/lunghezze | 10 | **Chiuso** | `ceda474` |
| BLK-05b | `denseRank` esplodeva su record corrotto | Normalizzazione username e punti | 4 | **Chiuso** | `085f7fd` |
| BLK-06 | Server più permissivo del client; deadline spegnibile | Stessa semantica + `config` chiuso + enforcement non opzionale | 13 | **Chiuso** | `ec793b0` |
| BLK-07 | Draft modificabile durante la write; UI mostrava il locale | Congelamento + payload confermato dal server | 4 | **Chiuso** | `25e7cde`, `7d6ba91` |
| BLK-08 | Nessun test su device | — | — | **APERTO** | — |
| FUN-02 | "Salva ed esci" non attendeva l'ack | Attesa esito prima di navigare | 4 | **Chiuso** | `0c09453` |
| DAT-04 | Lease 4min < timeout 5min; nessun CAS | Lease > runtime, rinnovo, CAS su `executionId` | 11 | **Chiuso** | `246f84c` |
| SEC-01 | `lineups/current` altrui leggibile | `current` solo proprietario; snapshot pubblici | 4 | **Chiuso** | `fc5def7` |
| SEC-05 | Entry classifica sopravvivevano alla cancellazione | Rimozione idempotente + log | 5 | **Chiuso** | `20667b8` |
| TST-02 | CI solo su `main`, nessun job di build | Trigger estesi, fixture, build fail-closed | — | **Chiuso** | `53be20a`, `a9b8b39` |
| REL-01 | Nessun pattern credenziali in `.gitignore` | Pattern aggiunti + secret scan | — | **Chiuso** | `53be20a`, `a9b8b39` |
| REG-01..04 | Regolamento non approvato/assente | — | — | **Fuori scope** (§7) | — |
| DAT-01 | Publish non atomica né versionata | — | — | **Fuori scope** (§7) | — |
| SEC-04 | Audit non atomico | Chiusa la parte di bypass write dirette | vedi BLK-05/06 | **Parziale** (§7) | — |

---

## 4. Test automatici — eseguiti, non dedotti

| Suite | Comando | Prima | Dopo |
|---|---|---|---|
| Client unit/widget | `flutter test` | 232 | **251** |
| Client analyze | `flutter analyze` | 0 issue | **0 issue** |
| Backend puro | `npm test` | 101 | **147** |
| Backend emulatore | `npm run test:emulator` | 43 | **62** |
| Backend lint | `npm run lint` | 7378 errori | **0** |
| Fixture beta | `node --test tool/beta_fixtures/` | mai eseguiti in CI | **70** |

**Totale: 530 test automatici, 0 fallimenti, 0 flaky.**

Nessun test è stato indebolito per ottenere il verde. Due test di `lineup_window` che asserivano il fail-open sono stati resi **più restrittivi**, non rimossi: il cambio di decisione è visibile nel diff.

### Prova che i test catturano davvero i difetti

Per FUN-02 ho ripristinato temporaneamente il vecchio `fire-and-forget` e rieseguito: il test è fallito alla riga dell'asserzione (`expect(harness.uscito, isFalse)`). Il difetto è quindi catturato, non aggirato per costruzione. Per gli altri blocker il rosso iniziale è documentato dal conteggio: BLK-05 10/10 rossi, BLK-06 5 su 9, BLK-07 2 su 4, DAT-04 8 su 11.

---

## 5. Build

| Voce | Valore |
|---|---|
| APK | `build/app/outputs/flutter-apk/app-beta-release.apk` |
| AAB | `build/app/outputs/bundle/betaRelease/app-beta-release.aab` |
| Package | `com.mav.fyp.beta` |
| Version name | `0.1.0-beta` |
| Version code | `2` |
| Label | `FYP Beta` |
| Firma | `CN=FantaYouPong, OU=FYP, O=FantaYouPong, L=Italia, C=IT` |
| Verifica firma | `apksigner verify --print-certs` — **non** il certificato debug (`CN=Android Debug`) |

Il fail-closed è verificato in positivo: senza `key.properties` la build release si interrompe con messaggio esplicito invece di firmare in debug. È anche un job di CI.

---

## 6. Decisione aperta — GestFYP e il progetto beta

`firebase apps:list --project fanta-youpong-beta` restituisce **una sola app: l'Android del client**. Non esiste una web app registrata per il pannello GestFYP.

Puntare davvero il pannello su beta richiede `firebase apps:create WEB --project fanta-youpong-beta`: è un'operazione **live**, quindi non eseguita.

Stato attuale, sufficiente per la beta interna:

- le due write dirette distruttive (`generateDummyUsers`, `generateDummyRostersAndLineups`) sono **rifiutate** da `assertDestructiveOpAllowed` fuori dal progetto beta;
- banner permanente rosso su ogni rotta admin quando il progetto non è sacrificabile;
- `.firebaserc` non ha più `default`, quindi un `firebase deploy` senza `--project` fallisce;
- `npm run deploy` sostituito da `deploy:beta` con `--project` esplicito.

---

## 7. Residui consapevoli

| ID | Residuo | Perché resta | Rischio nella beta interna |
|---|---|---|---|
| BLK-08 | Nessun collaudo su device reale | Richiede il telefono dell'utente | **Bloccante per la distribuzione** |
| REG-01..04 | Scoring §10, spareggi §13.2, regolamento congelato | Il regolamento non è approvato e **non è presente sul PC** | Nullo: scoring dichiarato simulato |
| DAT-01 | Publish non atomica né versionata | Scope ampio; N+1 ridotto solo dove banale | Basso con ≤10 tester |
| SEC-04 | Audit non atomico con la mutazione | Chiusa la parte di bypass; l'atomicità richiede outbox | Basso con un solo admin |
| DAT-04b | Callable admin eseguono le fasi senza lease | Fuori dal percorso dello scheduler | Basso con un solo admin |
| SEC-05b | `resetBeta full` orfana gli avatar in Storage | Riguarda il reset ambiente, non la cancellazione utente | Nullo con dati fittizi |
| — | Verifica email non obbligatoria | Decisione esplicita per questa beta | Accettato, da riaprire per utenti finali |

---

## 8. Verdetto

Vedi `beta-open-decisions.md` per le decisioni e `beta-test-run-2026-07-20.md` per l'esito del gate device.

**Allo stato attuale: `NO-GO` per la distribuzione**, con un unico blocker residuo — `BLK-08`, il collaudo su Android reale, che non è surrogabile per analisi statica né per emulatore. Tutti gli altri gate della beta tecnica interna sono chiusi e dimostrati.
