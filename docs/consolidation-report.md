# Consolidation Report — FASE A (inventario, sola lettura)

**Data:** 2026-08-17
**Radice analizzata:** `C:\Users\gabri\FYP\FYPUSer`
**Backup:** `C:\Users\gabri\FYP\FYPUSer-backup-20260817-0900.zip` (6,84 GB) — presente
**Modifiche applicate durante la Fase A:** nessuna, tranne la creazione di questo file.

---

## 0. Correzione della premessa iniziale

La situazione è **molto meno grave** di come è stata descritta nel brief. Non ci sono
~11 working copy indipendenti da riconciliare: ci sono **2 soli cloni git**, e tutto il
resto sono `git worktree` che **condividono già lo stesso object database e la stessa
storia**.

| | Cloni | Worktree | Totale working copy |
|---|---|---|---|
| Famiglia **trunk** (`fyp-main/fyp-main`) | 1 | 11 | 12 |
| Famiglia **legacy** | 1 | 2 | 3 |
| **Totale** | **2** | **13** | **15** |

Conseguenze pratiche:

1. **La conversione a worktree richiesta per la Fase D è già fatta**, per 13 copie su 15.
2. Non serve nessun `git remote add` incrociato né trasferimento di oggetti fra copie:
   gli 8 branch di feature sono **già tutti visibili dal tronco** e mergiabili subito.
3. Il numero di working copy è più alto di quanto pensassi tu (15, non 11) perché 4
   worktree sono **nascosti** dentro `.claude/worktrees/` e non si vedono con un `ls`.

Una nota importante: `fyp-main` **non è un repository**. È una cartella wrapper vuota che
contiene il vero clone annidato in `fyp-main\fyp-main`. Questo doppio livello è una
sorgente di errori (basta lanciare un comando git un livello troppo in alto) e ne propongo
l'appiattimento in Fase D.

---

## 1. Tabella riassuntiva di tutte le cartelle

Legenda GIT: `clone` = `.git` è una directory · `worktree` = `.git` è un file · `—` = nessun git.

| # | Cartella | GIT | Branch | Ultimo commit | Dirty | Non pushati | pubspec / main.dart / test |
|---|---|---|---|---|---|---|---|
| 1 | `fyp-main\` | — | *(wrapper vuoto)* | — | — | — | — / — / — |
| 2 | `fyp-main\fyp-main\` | **clone (TRONCO)** | `main` | `4e046bd` 2026-08-14 · test: add targeted beta account seeding | 0 | **1** | ✅ / ✅ / ✅ |
| 3 | `fyp-core-002-performance-tracing-v1\` | worktree → tronco | `feat/core-002-market-performance-tracing-v1` | `24093c8` 2026-08-15 · test(diagnostics): il tracing non puo' rompere il caricamento | 0 | **1** | ✅ / ✅ / ✅ |
| 4 | `fyp-future-features-foundation\` | worktree → tronco | `codex/future-features-foundation` | `0e182c6` 2026-07-29 · chore(future): normalize foundation documentation | 0 | **4** | ✅ / ✅ / ✅ |
| 5 | `fyp-market-loading-diagnosis\` | worktree → tronco | `fix/market-loading-diagnosis` | `aa4b2b2` 2026-08-15 · fix(mercato): il caricamento termina sempre, con errore recuperabile | 0 | **1** | ✅ / ✅ / ✅ |
| 6 | `fyp-market-p0-integration-v1\` | worktree → tronco | `integration/market-p0-tracing-b02-v1` | `c1dc423` 2026-08-15 · test(mercato): copertura della convivenza #8 + #2 | 0 | 0 | ✅ / ✅ / ✅ |
| 7 | `fyp-market-p0-ios-evidence-v1\` | worktree → tronco | `evidence/market-core-002-ios-v1` | `01e79fd` 2026-08-16 · fix(ios): firma manuale col profilo gia' installato | 0 | 0 | ✅ / ✅ / ✅ |
| 8 | `fyp-private-leagues\` | worktree → tronco | `feature/private-leagues-v1` | `2bdd10f` 2026-08-16 · feat(leghe): stagione non configurata e anteprima senza punteggio finto | 0 | **9** | ✅ / ✅ / ✅ |
| 9 | `fyp-private-leagues-media-links\` | worktree → tronco | `feature/private-leagues-media-links` | `e89d198` 2026-08-16 · docs(leghe): contratto di associazione di dominio per gli inviti | 0 | **11** | ✅ / ✅ / ✅ |
| 10 | `fyp-release-core-market-ci-hygiene-v1\` | worktree → tronco | `fix/release-core-market-ci-hygiene-v1` | `4d6e0b6` 2026-08-11 · docs: align release evidence with verified scope | 0 | 0 | ✅ / ✅ / ✅ |
| 11 | `fyp-main\fyp-main\.claude\worktrees\beta-consolidation\` | worktree → tronco *(nascosto)* | `beta/readiness-2026-07-20` | `fbccad0` 2026-08-03 | 0 | 0 | ✅ / ✅ / ✅ |
| 12 | `fyp-main\fyp-main\.claude\worktrees\core-002-default-registration-prep\` | worktree → tronco *(nascosto)* | `prep/core-002-ios-workflow-registration` | `11e1f9a` 2026-08-13 | 0 | 0 | ✅ / ✅ / ✅ |
| 13 | `fyp-main\fyp-main\.claude\worktrees\task-catalog-independent\` | worktree → tronco *(nascosto)* | `audit/task-catalog-independent` | `fbccad0` 2026-08-03 | **1** ⚠️ | 0 | ✅ / ✅ / ✅ |
| 14 | `fyp-LEGACY-ARCHIVE-DO-NOT-USE-2026-08-11\` | **clone (legacy)** | `chore/task-catalog-v3-2-fixes` | `9d6ba32` 2026-08-05 · chore(github): Issue Forms v3.1 | **1** | **21** ⚠️ | ✅ / ✅ / ✅ |
| 15 | `fyp-claude-ui\` | worktree → legacy | `feature/claude-professional-ui-ux-redesign` | `aa8f4b0` 2026-07-18 · docs(design): audit e specifiche del redesign UI/UX | **1** | *(nei 21)* | ✅ / ✅ / ✅ |
| 16 | `fyp-LEGACY...\.claude\worktrees\formazione-ux\` | worktree → legacy *(nascosto)* | `claude/unifica-finestra-card` | `457ca2c` 2026-07-07 | 0 | *(nei 21)* | ✅ / ✅ / ✅ |
| 17 | `keystore\` | — | — | — | — | — | **NON TOCCARE** |

Remote `origin` per entrambi i cloni: `https://github.com/Fanta-YouPong/fyp.git` (**PRIVATO**).
Il tronco ha anche un remote locale `legacy-archive` che punta alla cartella legacy su disco.

---

## 2. LAVORO A RISCHIO

Buona notizia: **quasi nulla è a rischio per modifiche non committate**. Nessuno stash in
nessuno dei due cloni; solo 3 file non tracciati in totale. Il rischio vero è concentrato
nei **49 commit mai arrivati su GitHub**.

### 2.1 Modifiche non committate (3 file, 2 irrilevanti + 1 reale)

| Cartella | File | Valutazione |
|---|---|---|
| `fyp-LEGACY-ARCHIVE-...\` | `?? errori.txt` | **Irrilevante.** È perfino già in `.gitignore` sul tronco. Scarto. |
| `fyp-claude-ui\` | `?? .claude/settings.json` | **Irrilevante.** Config locale di Claude, non codice. |
| `...\.claude\worktrees\task-catalog-independent\` | `?? planning/` — **36 file, 808 KB** | ⚠️ **REALE, DA SALVARE.** |

Dettaglio dell'unico contenuto davvero non salvato — `planning/` in `task-catalog-independent`:

- 36 file, 808 KB, tutti datati **2026-08-05**
- contenuto: output di audit del task catalog — `catalog_v3_*`, `catalog_v3_1_*`,
  `catalog_v3_2_*` in forma di `.md`, `.json`, `.csv`
  (delta review, findings, fixture review, manifest review, readiness, similarity, test results)
- **`planning/` non è tracciato su NESSUN branch di NESSUNO dei due cloni** e non ha
  alcuna storia git: verificato con `git ls-files planning` e `git log --all -- planning`,
  entrambi vuoti
- quindi: **esiste solo su questo disco, in un worktree nascosto.** Se quella cartella
  viene cancellata, il lavoro è perso e il backup zip è l'unica copia.

> ⚠️ Segnalo un possibile effetto collaterale, da valutare prima di committarlo: dalla mia
> memoria di sessioni precedenti, in `gestfyp` l'aggiunta di un package di test sotto
> `planning/tests` rompeva per staleness tre report builder attestati. Qui non vedo
> `planning/tests` (solo `planning/review/`), e comunque `gestfyp` è un altro repository —
> ma vale la pena una verifica prima del commit, non un `git add -A` cieco.

### 2.2 Commit locali mai arrivati su `origin` — 49 in totale

**Tronco `fyp-main\fyp-main` — 28 commit unici non su GitHub**

| Branch | Non pushati | Contenuto |
|---|---|---|
| `feature/private-leagues-media-links` | 11 | Leghe private complete + stemma e App Links inviti (include i 9 di `private-leagues-v1`) |
| `feature/private-leagues-v1` | 9 | *(sottoinsieme del precedente)* |
| `backup/pre-rewrite-client-2026-07-19` | 8 | Fix beta: lineup, market "Salva ed esci", roster draft, firma release, env |
| `codex/future-features-foundation` | 4 | Fondazioni fake-only per feature future, disattivate |
| `backup/pre-msgfix-2026-07-19` | 2 | Design system sul dettaglio giornata, letture punteggi |
| `main` | 1 | `4e046bd` test: add targeted beta account seeding |
| `fix/market-loading-diagnosis` | 1 | Fix terminazione caricamento mercato |
| `feat/core-002-market-performance-tracing-v1` | 1 | Test: il tracing non può rompere il caricamento |

**Legacy `fyp-LEGACY-ARCHIVE-...` — 21 commit non su GitHub**

| Branch | Contenuto |
|---|---|
| `feature/claude-professional-ui-ux-redesign` | ⚠️ **17 commit — un intero design system**, 2026-07-18 |
| `chore/task-catalog-v3-2-fixes` / `-v3-1-fixes` / `-v3-semantic` / `github-projects-task-system(-v2)` | 4 commit di GitHub Issue Forms e PR template (catena annidata) |

> ⚠️ **Il ritrovamento più importante di questo inventario.** Il branch
> `feature/claude-professional-ui-ux-redesign` contiene 17 commit del 18 luglio che sono
> **esattamente la migrazione a design system che stai per iniziare**:
> `feat(design-system): token, tema e layout responsive centralizzati`,
> `feat(ui): componenti condivisi per stati, tile e badge`, e poi l'applicazione feature
> per feature — `refactor(market|home|team|leaderboard|profile|auth|navigation)` — più
> `test(ui): copertura widget del design system`.
>
> Vive in una cartella marcata `LEGACY-ARCHIVE-DO-NOT-USE`, non è mai stato pushato, e il
> `main` di quel clone è **168 commit indietro**: quel codice è scritto su una base di
> luglio e non si applica pulito sul `main` di oggi. Non è riusabile come merge, ma è
> materiale di partenza di alto valore per la Fase F. **Va pushato su `origin` prima di
> qualunque discorso di cancellazione della cartella legacy.**

### 2.3 Divergenza di `main` sul tronco

`main` è **ahead 1, behind 2** rispetto a `origin/main`:

- manca in locale: `11e1f9a` ci: register CORE-002 iOS workflow → `a2b8331` Merge PR #1
- manca su origin: `4e046bd` test: add targeted beta account seeding

Non è una divergenza reale di contenuto: `4e046bd` sta sopra una base che origin ha già
superato con la PR #1. Un `git pull --ff-only` **fallirà**. Serve un `git merge origin/main`
(o un pull con merge), che è comunque il primo passo della Fase C.

Verificato dopo il fetch con `merge-tree` (dry-run, nulla scritto): **il merge di
allineamento `origin/main` → `main` è pulito, zero conflitti.**

> **✅ RISOLTO — `git fetch --all --prune` eseguito su entrambi i cloni il 2026-08-17.**
> Il caveat sui dati stale della prima stesura è chiuso. Esito:
>
> - **Tronco: `origin` non ha restituito nulla di nuovo.** Tutti i numeri ahead/behind e
>   "non pushati" del tronco sono **confermati identici** a prima del fetch, tip per tip.
> - **Il push GitHub del 16/08 18:51 UTC è spiegato:** era
>   `evidence/market-core-002-ios-v1` (`01e79fd`), commit alle 20:51:55 +0200 e push alle
>   20:51:58 +0200, **3 secondi dopo**. Un push aggiorna il ref remote-tracking senza
>   toccare `FETCH_HEAD`: da qui l'apparente staleness. Quel commit era **già** nei miei
>   conti. Nessun lavoro sconosciuto.
> - **Legacy: era davvero stale** (11/08). Il fetch ha portato `origin/main`
>   `fbccad0..a2b8331` e 3 nuovi branch remoti. Il totale dei commit non pushati resta
>   **21**, ma la ripartizione interna era sbagliata nella prima stesura:
>   **17 di design system + 4 della catena `chore` annidata** (non 16 + 5).
> - `legacy main` è ora **168 commit indietro** (era 166 prima del fetch).
> - Il tronco ha acquisito i ref remote-tracking `legacy-archive/*` (5 branch).
> - `--prune` non ha rimosso nulla. `HEAD` e working tree invariati in entrambi i cloni.
>
> **Il quadro complessivo non cambia: l'ordine di merge della sezione 5.4 resta valido**,
> e i 4 tip usati nella simulazione sono invariati (`0e182c6`, `01e79fd`, `e89d198`,
> `24093c8`).

---

## 3. SEGRETI ESPOSTI

**Valutazione complessiva: nessuna emergenza.** Il `.gitignore` del tronco è scritto bene —
copre `key.properties`, `*.jks`, `*.keystore`, `.env`, `.env.*`, `*.pem`, `*.p12`,
`*service-account*.json`, `*serviceAccount*.json`, `*adminsdk*.json`, `fyp-backups/`,
`backup-beta-*.json`, con commenti che spiegano il perché di ciascuna riga.

### 3.1 Nessun segreto forte trovato

Ricerca su tutto l'albero (esclusi `build/`, `.git/`, `.dart_tool/`) di:
`GoogleService-Info.plist`, `*.p12`, `*.mobileprovision`, `*serviceAccount*.json`, `.env*`
→ **zero risultati**. Nessuna chiave Admin SDK, nessun service account, nessun `.env`.

### 3.2 File tracciati che sono config Firebase client

| File | Stato git | Presente in |
|---|---|---|
| `android/app/google-services.json` | **tracciato, non ignorato** | entrambi i cloni |
| `android/app/src/beta/google-services.json` | **tracciato, non ignorato** | solo tronco |
| `lib/firebase_options.dart` | **tracciato, non ignorato** | entrambi i cloni |

Valutazione: **rischio basso, e probabilmente è una scelta voluta.** Sono identificativi
client Firebase, non credenziali: sono per costruzione distribuiti dentro l'APK, e la
protezione reale sono le security rules di Firestore più App Check. Il repository è
**PRIVATO**, e questi file servono alle build CI. **Non propongo di rimuoverli** — sarebbe
un `filter-branch` (vietato dalle regole) per un guadagno di sicurezza nullo.

Va però detto chiaramente: se il repository dovesse diventare **pubblico**, questi tre file
finirebbero in chiaro, e con essi i project id e le API key client. Va deciso allora, non ora.

### 3.3 `keystore\fyp-release.jks` — al sicuro, non toccato

- Si trova in `C:\Users\gabri\FYP\FYPUSer\keystore\`, cioè **fuori da entrambi i repository**:
  nessun git lo vede, quindi non può essere committato per errore.
- In più, `*.jks` è già in `.gitignore`. Doppia protezione.
- Non ho letto, aperto, copiato né spostato nulla in quella cartella, come da regola 8.

### 3.4 Fragilità reale trovata (non un segreto, ma va segnalata)

`.claude/worktrees/` è escluso tramite **`.git/info/exclude`**, non tramite `.gitignore`.
`info/exclude` è **locale alla macchina e non viene versionato**: su un clone fresco quella
regola non esiste. Oggi non fa danni perché quei worktree esistono solo qui, ma se in futuro
qualcuno ricrea worktree annidati in un altro clone, `git status` li vedrà come untracked e
un `git add -A` li inghiottirebbe. Proposta per la Fase D: spostare la riga in `.gitignore`.

---

## 4. Proposta motivata del tronco

### Il tronco è `C:\Users\gabri\FYP\FYPUSer\fyp-main\fyp-main`

*(cioè il clone annidato, non la cartella `fyp-main\` che lo contiene)*

Coincide con il candidato che avevi indicato. Motivazioni, in ordine di peso:

1. **È già il centro di gravità del lavoro.** Possiede 11 dei 13 worktree e 14 dei 25 branch
   locali, e tutti gli 8 branch di feature ancora da integrare sono suoi. Sceglierlo rende
   la Fase C un'operazione interna a un solo repository: nessun trasferimento di oggetti.
2. **È l'unico allineato con GitHub.** `main` è a ±2 commit da `origin/main`. Il `main` del
   legacy è **168 commit indietro**: non è un candidato.
3. **Contiene il lavoro più recente** (16 agosto: leghe private, evidence iOS) mentre il
   legacy si ferma al 5 agosto.
4. **Ha il `.gitignore` maturo** descritto nella sezione 3, che il legacy non ha.
5. **Il legacy si autodichiara archivio** nel nome della cartella, ed è coerente con lo stato
   che ho misurato.

**Riserva da sciogliere prima di dichiarare chiuso il consolidamento:** il legacy non è
"vuoto". Contiene 21 commit unici, fra cui i 16 del design system. Il tronco è il tronco,
ma **la cartella legacy non è cancellabile** finché quei commit non sono su `origin`.

### Appiattimento proposto (Fase D, non ora)

Il doppio livello `fyp-main\fyp-main\` va appiattito a `C:\Users\gabri\FYP\fyp\`. Non è
urgente ma è la causa più probabile di un errore di comando futuro. Da fare **dopo** i merge,
perché muovere un clone invalida i path assoluti registrati nei 11 file `.git` dei worktree.

---

## 5. Proposta di ordine di merge, dal meno al più rischioso

### 5.1 Cosa ho verificato, e come

Non ho ipotizzato: ho **simulato la sequenza completa** in un clone usa-e-getta
(`--shared`, in scratchpad, mai a contatto col repo reale), con i **tip locali veri** dei
branch verificati hash per hash. Nessun merge è stato eseguito sul repository reale.

### 5.2 Tre branch sono già contenuti in altri: da non mergiare

| Branch | È contenuto in | Verifica |
|---|---|---|
| `feature/private-leagues-v1` | `feature/private-leagues-media-links` | `merge-base --is-ancestor` ✅ |
| `fix/release-core-market-ci-hygiene-v1` | `feat/core-002-market-performance-tracing-v1` | `merge-base --is-ancestor` ✅ |
| `integration/market-p0-tracing-b02-v1` | `evidence/market-core-002-ios-v1` | `merge-base --is-ancestor` ✅ |

Inoltre **`fix/market-loading-diagnosis` è già contenuto per contenuto** in
`evidence/market-core-002-ios-v1` e in `integration/...`: `git cherry` marca `aa4b2b2` come
`-` (equivalente già presente, come `1adcbac`). Mergiarlo a parte creerebbe conflitti inutili
su `market_bloc.dart` e `market_page.dart` per aggiungere zero contenuto.

**Da 8 branch si scende a 4 merge reali.**

### 5.3 Il problema vero: due implementazioni rivali dello stesso tracing

`feat/core-002-market-performance-tracing-v1` (55 commit avanti, 47 file, +10.155) e
`evidence/market-core-002-ios-v1` (15 avanti, 41 file, +11.239) **non hanno parentela git**
ma creano gli stessi file. Da qui i conflitti `add/add` su
`lib/core/diagnostics/market_load_trace.dart`, `market_trace_aggregation.dart` e su 3 file
di test: due sessioni parallele hanno scritto la stessa feature due volte.

Ho confrontato i due contenuti: sono **quasi identici, ed `evidence` è un superset stretto** —
`market_load_trace.dart` 409 righe contro 398 (**+11 righe, 0 rimozioni**),
`market_trace_aggregation.dart` 626 contro 624. La risoluzione dei conflitti non è quindi una
scelta di merito: **si tiene la versione di `evidence`**.

Ciò che `feat/core-002` porta di **unico** e che va invece conservato:

- `.github/workflows/ci.yml`
- `.gitignore` (ulteriore irrobustimento)
- `.gitleaks.toml` — **configurazione di secret scanning**, da tenere assolutamente
- `docs/release-core-mechanical-batch-v1-evidence.md`
- 6 file `docs/superpowers/` di plan e spec

### 5.4 Ordine proposto

| # | Branch | Rischio | Esito simulato | Note |
|---|---|---|---|---|
| **0** | `git fetch --all --prune` + allineare `main` a `origin/main` | — | — | Obbligatorio: dati stale + `pull --ff-only` fallirebbe |
| **1** | `codex/future-features-foundation` | 🟢 **minimo** | ✅ **clean** | 45 file di **sole aggiunte** (+1.436, 0 rimozioni), feature disattivate. Pulito anche a coppie contro tutti gli altri 4 branch. |
| **2** | `evidence/market-core-002-ios-v1` | 🟢 **basso** | ✅ **clean** | Assorbe `integration/...` e `fix/market-loading-diagnosis`. Porta **il fix del mercato** + tracing + evidence iOS. Tip già su `origin`. |
| **3** | `feature/private-leagues-media-links` | 🟡 **medio** | ⚠️ **2 conflitti** | Assorbe `private-leagues-v1`. 11 commit non pushati: **da mettere in sicurezza in Fase B prima**. |
| **4** | `feat/core-002-market-performance-tracing-v1` | 🔴 **alto** | ⚠️ **8 conflitti** | Implementazione rivale. Ultimo di proposito: quando arriva, tutto il resto è già integrato e verificato. |

Perché `private-leagues` **prima** di `feat/core-002` pur avendo conflitti: i suoi 2 conflitti
sono meccanici e circoscritti, mentre gli 8 di `feat/core-002` richiedono una decisione di
merito. Si lascia per ultimo il merge che può richiedere di fermarsi.

### 5.5 Risoluzioni che proporrò ai gate della Fase C

Le ho già ispezionate. Non le applico ora — ogni merge avrà il suo gate.

**Merge 3 — `feature/private-leagues-media-links` (2 conflitti):**

- `lib/core/router/app_router.dart` → **unione, non scelta.** I due lati aggiungono parametri
  denominati diversi alla stessa firma: `HEAD` aggiunge `marketRouteTestDependencies` (+ il
  blocco `createRouterForTest` del tracing), il branch aggiunge `PendingInviteCoordinator? inviti`.
  Vanno tenuti **entrambi**. Scegliere un lato romperebbe silenziosamente gli inviti o il tracing.
- `pubspec.lock` → **non si risolve a mano.** Conflitto di inserimento alfabetico
  (`integration_test` contro `jni`/`jni_flutter`/`jni_util`). Si prende un lato qualsiasi e si
  **rigenera con `flutter pub get`**, poi si committa il lockfile rigenerato.

**Merge 4 — `feat/core-002-market-performance-tracing-v1` (8 conflitti):**

- `lib/core/diagnostics/market_load_trace.dart`, `market_trace_aggregation.dart` →
  **tenere `HEAD` (= `evidence`)**, superset dimostrato.
- `lib/features/market/bloc/market_bloc.dart`, `market_page.dart` → **tenere `HEAD`**: contiene
  già il fix di terminazione più il tracing nella variante di `evidence`. **Da rileggere a mano
  al gate**, perché è il file del bug del mercato e non voglio deciderlo a scatola chiusa.
- `test/market_bloc_load_test.dart`, `test/market_page_trace_test.dart`,
  `test/core_002_ios_pre_macos_gate_test.dart` → `add/add`: **tenere `HEAD`**, poi verificare che
  `flutter test` sia verde. Se `feat/core-002` copre casi in più, si aggiungono come test nuovi
  invece di sovrascrivere.
- `.github/workflows/core-002-ios-physical.yml` → `add/add`. **Da confrontare riga per riga al
  gate**: è il workflow iOS e `evidence` contiene 10 commit di fix di firma successivi, quindi
  probabilmente `HEAD` è più avanti — ma va guardato.
- Da conservare esplicitamente dopo il merge: `.gitleaks.toml`, `ci.yml`, `.gitignore`, i 7 file
  di docs.

**Alternativa per il merge 4, se al gate lo preferisci:** invece di mergiare 10.155 righe in gran
parte duplicate, si mergia comunque `--no-ff` (la storia resta, come da regola 3) ma si risolve
in modo aggressivo verso `HEAD`, tenendo dal branch solo i file unici. È quello che propongo
sopra. Non propongo `--squash` né cherry-pick selettivo al posto del merge, perché perderebbe
la storia.

---

## 6. Stato di salute Flutter

| Voce | Esito |
|---|---|
| Flutter | 3.44.1 stable · Dart 3.12.1 · engine 2026-05-27 |
| `pubspec.yaml` / `lib/main.dart` / `test/` | presenti in **tutte** le 15 working copy |
| `adb` | ⚠️ **non nel PATH** — da risolvere in Fase E prima del pairing wireless |
| `flutter analyze` / `flutter test` | **non eseguiti**: la Fase A è sola lettura e `pub get` scrive |

---

## 7. Il bug del MERCATO — cosa dice già la storia

Rilevante per la Fase E, perché **una diagnosi esiste già** ed è nel commit `1adcbac`
(su `evidence/market-core-002-ios-v1`, in arrivo col merge 2).

Causa individuata (FYP-CORE-B02): `_onLoadMarketDraft` attendeva tre letture Firestore —
`getUserRoster`, `getAllActivePlayers`, `isRosterCompleted` — **senza alcun timeout**. Se una
delle tre non completa mai, il mercato resta in `loading` per sempre. Il `try/catch` non
aiutava: intercetta le eccezioni, non i blocchi. Effetto collaterale documentato: `Bloc.close()`
attende gli handler in volo, quindi il bloc sopravviveva all'uscita da `/market`.

Correzione applicata (FYP-CORE-B02-FIX): tetto unico `kLoadTimeout` = 15s sull'**intera**
sequenza, con errore recuperabile mostrato all'utente. Più 830 righe di test di regressione.

**Il limite, dichiarato dall'autore del commit stesso e da riportare in Fase E:** il sintomo
**non è stato riprodotto sul percorso reale Firebase/device** — mancavano un device Android
avviato, gli emulatori Firebase (che vivono in `gestfyp`) e un account di test con rosa già
creata. Sono state escluse per misura permission-denied, failed-precondition da indice mancante,
errori di mapping, utente non autenticato e catalogo da 1400 giocatori: **terminano tutte da
sole in pochi ms**.

Quindi l'aspettativa realistica per la Fase E: dopo il consolidamento il mercato **non dovrebbe
più restare appeso in eterno** — al massimo mostrerà un errore recuperabile dopo 15s. Se
succede questo, il fix funziona ma **la causa a monte è ancora da trovare**, e il messaggio di
errore ci dirà quale delle tre letture si blocca. Se invece resta appeso per sempre,
l'innesco è a monte del bloc e la diagnosi va rifatta.

---

## 8. Cosa serve da te al GATE A

1. **Conferma del tronco** `fyp-main\fyp-main`.
2. **Conferma dell'ordine di merge** della sezione 5.4 (4 merge, non 8).
3. **Decisione su `planning/`** (36 file, 808 KB, sezione 2.2): committarlo su
   `audit/task-catalog-independent`, o lasciarlo non tracciato? È l'unico contenuto che
   esiste solo su questo disco.
4. **Decisione sul design system nel legacy** (16 commit, sezione 2.2): li pushiamo su
   `origin` in Fase B come materiale per la migrazione che stai per iniziare? Lo consiglio:
   costa un push e mette al sicuro il lavoro più affine a quello che farai dopo.
5. **Autorizzazione ai due branch `backup/*`** (10 commit non pushati): li pushiamo per
   sicurezza o li consideri superati?

Da parte mia, in Fase B, proporrei di mettere in sicurezza **in quest'ordine**: prima un
`git fetch --all --prune` per rifare i conti su dati freschi, poi il push dei branch del
tronco che entrano nei merge (`feature/private-leagues-media-links`,
`codex/future-features-foundation`, `feat/core-002-...`), poi i 21 commit del legacy, e solo
alla fine i `backup/*` se li vuoi.

**Nessuna cancellazione è stata proposta in questa fase, ed è presto per proporne**: la
cartella legacy non è candidabile alla rimozione finché i suoi 21 commit non sono su `origin`.
La Fase D arriverà dopo i merge.
