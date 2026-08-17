# Handoff — dal consolidamento alla migrazione al design system

**Data:** 2026-08-17
**Tronco:** `C:\Users\gabri\FYP\FYPUSer\fyp-main\fyp-main`
**Stato finale:** tag **`consolidated-2026-08-17`** → `ba65424`; `main` avanza di questo solo
documento

Documento breve. Serve a chi riprende il lavoro per iniziare la migrazione al design system
senza rileggere la sessione di consolidamento.

---

## 1. Stato finale del repository

| Voce | Valore |
|---|---|
| Branch di lavoro | `main`, **sincronizzato con `origin/main`** |
| Punto di ripristino | tag annotato **`consolidated-2026-08-17`** → `ba65424`, su origin |
| Ultimo commit di codice | `ba65424` — il tag lo marca. `main` prosegue solo con questo documento (`e767012`), che è documentazione: il tag resta il riferimento per lo **stato del codice**, e non va spostato |
| Branch locali | 15 |
| Branch su origin | 22 |
| **Commit non pushati** | **0** — l'intero tronco è su GitHub |
| Working tree | pulito |
| File in `lib/` | 207 |
| File in `test/` | 92 |
| Repository | `github.com/Fanta-YouPong/fyp` (**privato**) |

Il tag è il punto a cui tornare: da qui in avanti la migrazione toccherà ogni file di UI.

### Struttura delle cartelle: NON ancora ripulita

La Fase D (pulizia) **non è stata eseguita** in questa sessione, per scelta. Sotto
`C:\Users\gabri\FYP\FYPUSer\` restano **2 cloni git e 13 worktree**, per un totale di 15 working
copy, più `keystore/` (mai toccato). Nessuna cartella, nessun file e nessun branch è stato
cancellato.

Due cose da sapere prima di intervenire su quelle cartelle:

1. **`fyp-main\` è un wrapper vuoto** attorno al vero clone annidato in `fyp-main\fyp-main`. Il
   doppio livello è una sorgente di errori: basta lanciare un comando git un livello troppo in
   alto e si opera fuori dal repository.
2. **Il clone non si può spostare, rinominare o appiattire finché esistono i worktree
   collegati**: i loro file `.git` contengono percorsi **assoluti** e si romperebbero.
   L'appiattimento è un task di fine pulizia, dopo la rimozione dei worktree.

**Tutto il contenuto è su origin**, quindi la pulizia è a rischio basso quando verrà fatta:
nessuna cartella contiene lavoro che esista solo su disco.

---

## 2. Prova che i 3 merge sono puliti

Il consolidamento ha integrato tre branch in `main`, in ordine di rischio crescente:

| # | Merge | Branch | Esito |
|---|---|---|---|
| 1 | `877fd33` | `codex/future-features-foundation` | 45 file, +1.436, **zero conflitti** |
| 2 | `42ba25f` | `evidence/market-core-002-ios-v1` | 41 file, +11.208/−78, **zero conflitti** |
| 3 | `69c2b1b` | `feature/private-leagues-media-links` | 38 file, +7.509/−17, **2 conflitti risolti** |

Ogni merge è stato preceduto da un dry-run `git merge-tree --write-tree` e seguito da
`flutter pub get` + `flutter analyze`. Tutti `--no-ff`: la storia dei branch è conservata,
nessuno squash.

### Verifiche finali

| Verifica | Esito |
|---|---|
| `flutter analyze` | ✅ **`No issues found!`** |
| `flutter test` | ✅ **810/810 verdi — `All tests passed!`** |
| `flutter build apk --profile` | ✅ **4 APK prodotti** (~88 MB), vedi §5 per l'avvertenza |

### I 2 fallimenti che si vedevano prima erano estranei al repository

Una prima esecuzione della suite dava `816 +2 -2`. I due rossi erano entrambi in
`test/widgets/player_tile_test.dart`, e **non appartenevano al repository**:

- `git status` lo mostrava come `??` — **untracked**
- `git ls-files --error-unmatch` confermava: non tracciato, in nessun commit
- presente nei 3 merge commit: **0 volte in tutti e tre**

Quindi non erano una regressione dei merge, e nessuna bisezione è stata necessaria. Il file è
stato cancellato (§3) e la suite è passata a 810/810.

Sul conteggio: 810 e non 816 perché il file conteneva 8 test, di cui 6 passavano ed erano
inclusi nei 816. `816 − 6 = 810`.

### Le 2 risoluzioni di conflitto del merge #3

- **`lib/core/router/app_router.dart`** — **unione, non scelta.** `main` aveva spezzato
  `createRouter` in tre funzioni per iniettare le dipendenze del tracing nei test; il branch
  aveva aggiunto `PendingInviteCoordinator? inviti`. Il corpo mergiato **usa entrambi**
  (`marketRouteTestDependencies` a riga 323, `invitiPendenti` a 164/183/197/205/290): tenere un
  solo lato non avrebbe compilato. Risolto conservando la struttura a tre e aggiungendo `inviti`
  a tutte e tre le firme, incluso `createRouterForTest` — un entry point di test che non può
  assumere la forma della produzione non testa la produzione.
- **`pubspec.lock`** — **rigenerato, non risolto a mano.** Conflitto di inserimento alfabetico
  fra `integration_test` (dal merge #2) e `jni`/`jni_flutter`/`jni_util` (dal branch). Preso un
  lato e rigenerato con `flutter pub get`: il risultato (1225 righe) differisce da **entrambe** le
  versioni in conflitto (1057 e 1186), contiene tutto, e **non perde nessun pacchetto**.

---

## 3. `player_tile_test.dart` cancellato: NON è copertura persa

Il file è stato **cancellato deliberatamente**. Non è una perdita di copertura, ed è importante
capire perché prima di pensare a ripristinarlo.

**`PlayerTile` ha 0 call-site** in `lib/features` e verrà eliminato. È codice morto: i suoi unici
riferimenti nel tronco sono la propria dichiarazione e un *commento* in `skeletons.dart`. Le
schermate usano `PlayerRow` (171 righe, **14 call-site in 6 file**), perché la sostituzione fatta
sul branch legacy non è mai arrivata su questa linea.

Un test su un widget che nessun utente raggiunge non protegge nulla. La decisione — `PlayerRow`
sopravvive, `PlayerTile` si elimina — è motivata in
[theming-decision.md](theming-decision.md) §3.

Il file resta comunque recuperabile da `origin/archive/design-system-2026-07-18`
(tag `legacy-design-system-v1`), se un giorno servisse.

### Le derive che quel test aveva rilevato — salvate, non perse

I suoi 2 fallimenti erano informazione utile: due cambi di comportamento avvenuti dopo il
2026-07-18, in entrambi i casi con **il codice di produzione corretto e il test vecchio**. Sono
documentati in [golden-test-plan.md](golden-test-plan.md) §4:

1. **`vote_badge.dart`** — la label per valore nullo è passata da `'SV'` a **`'S.V.'`**, che è ora
   la convenzione ufficiale del progetto con 10 occorrenze in `player_model.dart`,
   `scores_repository.dart`, `player_detail_sheet.dart`, `market_players_page.dart`,
   `team_summary_page.dart`, `user_giornata_repository.dart`, `pagelle_logic.dart`.
2. **`player_tile.dart`** — la media si legge da **`player.media`** (media viva scritta dalla
   publish) e non più da `punteggioMedio` (media di import, che resta ferma al valore iniziale e
   mostrerebbe un dato falso). `null` significa «mai sceso in campo a voto» ⇒ `S.V.`

⚠️ **Trappola derivata, da tenere presente subito:** `testPlayer()` in
`test/widgets/test_helpers.dart` **non imposta `media`**. Qualunque test futuro su un componente
che mostra la media otterrà `S.V.` senza motivo apparente, e chi lo scrive cercherà l'errore nel
widget. La proposta di aggiungere il parametro `media` all'helper è in
[golden-test-plan.md](golden-test-plan.md) §4.3 — **non ancora applicata**.

---

## 4. I tre documenti di decisione — punti di ingresso

Prodotti in questa sessione. Sono il punto di partenza per chi riprende: leggere questi tre
evita di ri-derivare conclusioni già raggiunte, e soprattutto di ripetere errori già corretti.

### [consolidation-report.md](consolidation-report.md) — com'è fatto il terreno

Inventario della situazione di partenza. Utile per capire perché il repository è così com'è.
Contiene in §7 la **diagnosi esistente del caricamento infinito del mercato**, con il limite
dichiarato dal suo autore: il sintomo non è mai stato riprodotto su device reale.

### [theming-decision.md](theming-decision.md) — cosa fare e in che ordine

Il più operativo dei tre. Decisioni prese:

- **Il codemod dei 673 usi di `AppColors` è RIMANDATO, non annullato.** Il design non ha variante
  dark, quindi si resta su `static const` e **non** si introduce `ThemeExtension`. §1 elenca le
  condizioni che riaprono la decisione — fra cui i **colori per lega**, che è la più probabile
  dato che le leghe private sono appena entrate in `main`.
- **`PlayerRow` sopravvive, `PlayerTile` si elimina.** §4.1 è una **sequenza vincolante**: l'unico
  bloccante assoluto è portare `disabledReason` in `PlayerRow`, che è **una decisione di prodotto**
  — è il meccanismo del "tap disabilitato con motivo leggibile", una delle opzioni ancora aperte
  per gli utenti senza formazione in classifica. Se si perde col file, si riscrive da zero fra due
  settimane senza sapere che esisteva.
- **La tokenizzazione va fatta DURANTE il redesign, non prima**, e non blocca la cancellazione di
  `PlayerTile`. §4.2 spiega perché anticiparla sarebbe un danno: canonizzerebbe i numeri magici
  attuali invece di eliminarli.
- **§7.1 divide l'estrazione token in 5a e 5b.** La scala dimensionale (icone, avatar, indici,
  skeleton) oggi non esiste e **non si progetta: si estrae** dall'export, un widget per volta.

Contiene anche il **testo corretto proposto per il docstring di `app_theme.dart`**, che oggi
promette una dark mode non ottenibile. **Non applicato**: da committare a parte con
`docs(theme): correct dark mode claim in app_theme`.

### [golden-test-plan.md](golden-test-plan.md) — la rete di protezione minima

Tre widget, uno stato ciascuno: `VoteBadge`, `StatusBanner`, `SkeletonPlayerTile`. Due decisioni
chiuse, entrambe con il loro **limite accettato dichiarato**:

- **Nessun font**: si usa il default dei test. `test/flutter_test_config.dart` **non si tocca** —
  esiste già e rende fatale il warning di hit-test, comportamento da conservare. Limite: una
  regressione puramente tipografica non verrà intercettata.
- **I golden NON girano in CI**: `@Tags(['golden'])` + `flutter test --exclude-tags golden`.
  Golden generati su Windows falliscono su `ubuntu-latest` per antialiasing. Limite: una
  regressione visiva può arrivare su `main` senza che la CI la veda.

Un quarto documento utile è l'inventario architetturale:
[legacy-design-system-inventory.md](legacy-design-system-inventory.md) — struttura del design
system esistente, i pattern usati (zero `ThemeExtension`, classi statiche, extension su
`BuildContext` solo per il responsive), e in §9 il meccanismo con cui il design system è arrivato
in `main`: **ri-applicato, non mergiato**, tramite `consolidation/design-ready`.

---

## 5. Problemi noti aperti

### 5.1 ⚠️ La verifica di avvio sul telefono NON è stata eseguita

Il device Android si è **disconnesso** durante la sessione. Al momento della verifica finale,
`adb devices` era vuoto e la discovery mDNS di Flutter trovava solo Windows, Chrome ed Edge. La
riconnessione richiede IP e porta letti dal telefono, e l'indirizzo precedente
(`172.20.10.5:39549`) era di hotspot, quindi non più valido.

**Quindi: che i 3 merge non abbiano rotto l'avvio dell'app su device reale non è verificato.**
Quello che è verificato è che compilano, si analizzano e si impacchettano.

### 5.2 ⚠️ `flutter run` e `flutter build apk` richiedono `--flavor`

Trovato durante la verifica, e vale per chiunque costruisca da qui in avanti.

`flutter build apk --profile` **sembra fallire** con:

```
Gradle build failed to produce an .apk file. It's likely that this file was
generated under ...\build, but the tool couldn't find it.
```

**Non è un errore di build.** Il progetto dichiara due flavor sulla dimensione `env` — `prod` e
`beta` — e senza `--flavor` il tool non sa quale APK riportare. Gli APK vengono prodotti
regolarmente: verificato, 4 file da ~88 MB in `build/app/outputs/`.

Il comando corretto, come documentato nel commento in `android/app/build.gradle.kts`:

```bash
flutter build apk --profile --flavor prod --dart-define=FYP_ENV=prod
```

E per il run sul device:

```bash
flutter run --profile --flavor prod --dart-define=FYP_ENV=prod -d <device-id>
```

Conseguenza per la §5.1: il comando di verifica previsto **sarebbe fallito anche col telefono
connesso**, per il flavor mancante.

### 5.3 Il bug del caricamento infinito del mercato: fix presente, causa non confermata

Il merge #2 ha portato il fix `FYP-CORE-B02-FIX`: tetto unico di 15s sull'intera sequenza delle
tre letture Firestore (`getUserRoster`, `getAllActivePlayers`, `isRosterCompleted`), che prima non
aveva **alcuna** garanzia di terminazione.

**Il limite è dichiarato dall'autore del fix stesso** e resta aperto: il sintomo **non è mai stato
riprodotto sul percorso reale Firebase/device**, perché mancavano un device avviato, gli emulatori
Firebase (che vivono in `gestfyp`) e un account di test con rosa già creata. Sono state escluse per
misura le altre ipotesi — permission-denied, failed-precondition da indice mancante, errori di
mapping, utente non autenticato, catalogo da 1400 giocatori: **terminano tutte da sole in pochi
ms**.

Aspettativa realistica alla prossima verifica: il mercato **non dovrebbe più restare appeso in
eterno**, al massimo mostrerà un errore recuperabile dopo 15s. Se succede questo, il fix funziona
ma **la causa a monte è ancora da trovare**, e il messaggio dirà quale delle tre letture si blocca.
Se resta appeso per sempre, l'innesco è a monte del bloc e la diagnosi va rifatta.

⚠️ Se il test viene fatto su rete cellulare via hotspot, **falsa la diagnosi**: serve Wi-Fi
stabile per quel test specifico.

### 5.4 Il secret scanning non è mai stato eseguito

Il merge C4 ha introdotto `.gitleaks.toml` e il job `secret-scan` in `ci.yml`, con l'allowlist per
la configurazione client di Firebase. **`gitleaks` non è installato in locale, quindi il gate non
è stato eseguito nemmeno una volta.**

Il TOML è sintatticamente valido (verificato) e l'allowlist copre i 4 soli file tracciati che
contengono chiavi `AIza`, verificato su **tutti i ref** — il job gira con `--log-opts="--all"`,
quindi scandisce anche i branch di archivio. Ma il ruleset di default di gitleaks copre molti
pattern oltre alle chiavi Google: **la prova definitiva arriva al primo giro in CI.** Se va rosso,
la correzione è aggiungere un'allowlist motivata, non disattivare il job.

### 5.5 Copertura widget del design system dimezzata

Dei 7 file di test del design system prodotti sul branch legacy, `main` ne ha 2. In questa sessione
ne sono stati recuperati altri 2 (`test_helpers.dart` e `state_widgets_test.dart`, 4 test verdi).
Restano fuori: `vote_badge_test`, `lineup_summary_view_test`, `deadline_banner_test` (il widget non
esiste nel tronco), `friendly_error_test`.

**`PlayerRow`, il componente più usato dell'app con 14 call-site, non ha alcun test.**

### 5.6 Debito noto, già documentato

- 5 duplicazioni concettuali in [theming-decision.md](theming-decision.md) §6, fra cui i 3 banner
  specifici contro `StatusBanner` e `_MediaChip` che reimplementa `VoteBadge`.
- `SkeletonPlayerTile` imita la struttura di `PlayerTile`, ma le liste renderizzano `PlayerRow`:
  durante i caricamenti il placeholder mostra un layout diverso dal contenuto. Visibile
  soprattutto nel Mercato. **Difetto distinto dal bug di §5.3**, senza relazione causale.
- 46 pacchetti hanno versioni più recenti incompatibili con i vincoli attuali (`flutter pub
  outdated`).
- `adb` non è nel PATH della shell. Non blocca nulla: Flutter usa il proprio. Serve il percorso
  esplicito solo per `adb logcat`, altrimenti `flutter logs -d <id>`.

---

## 6. Da dove ripartire

1. Leggere [theming-decision.md](theming-decision.md) §4.2 e §8: c'è già una sequenza pronta,
   divisa in **blocco A** (indipendente dal redesign, si può fare subito) e **blocco B** (dipende
   dall'export di Claude Design).
2. Il primo passo del blocco A costa poco e chiude un rischio: applicare la correzione del
   docstring di `app_theme.dart` (§2), che oggi documenta un'architettura che il codice non ha.
3. Prima di toccare le schermate, **decidere sui 673 `AppColors`** (§1). La decisione presa è
   "si rimanda", ma va riconfermata alla luce delle leghe private appena integrate: colori
   personalizzati per lega sono la condizione più probabile che la riapre.
4. Rifare la verifica di avvio sul telefono con `--flavor prod` (§5.2), che in questa sessione non
   è stato possibile.

Il tag `consolidated-2026-08-17` è il punto di ripristino se qualcosa va storto.
