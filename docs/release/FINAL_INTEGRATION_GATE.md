# Final Integration Gate — client FantaYouPong

Data di esecuzione: **2026-08-29**.
Branch: **`auto/fyp-final-integration-gate`** — HEAD **`66eefe7c15942cbf158f07841bb765cf622db568`**.

Questo non è un nuovo giro di implementazione. È la verifica che il lavoro già
concluso — redesign, tipografia, colori e componenti, navigazione, moderazione,
prontezza iOS locale, leghe private lato client, integrazione col backend, H2H,
cessione, scioglimento, successione, ciclo di vita degli inviti, classifica dal
vivo, coerenza numerica — **funzioni insieme**, e la produzione dell'artefatto
candidato.

**Nessuna riga di codice dell'applicazione è stata modificata da questo gate.**
Nessun deploy. Il backend di `gestfyp` non è stato toccato.

---

## A. Branch, base, HEAD

| Voce | Valore |
| --- | --- |
| Branch corrente | `auto/fyp-final-integration-gate` |
| HEAD | `66eefe7c15942cbf158f07841bb765cf622db568` |
| Base attesa | `66eefe7` — **coincide** |
| Messaggio di HEAD | `docs(leagues): rapporto finale dell'adozione delle decisioni di prodotto` |
| Upstream ereditato | `origin/auto/fyp-leagues-product-adoption` |
| Albero di lavoro | **pulito** — `git status --porcelain -uall` non stampa nulla, né all'inizio né alla fine |

L'upstream configurato è quello della branch da cui questa discende. Il push di
questo gate va su `auto/fyp-final-integration-gate` e su nient'altro (§Q).

---

## B. Prova di discendenza

Ogni anello della catena client è **antenato** di HEAD. Verificato con
`git merge-base --is-ancestor <ref> HEAD`, sia sui riferimenti locali sia su
quelli remoti (stessi SHA):

| Riferimento | SHA | Esito |
| --- | --- | --- |
| `origin/redesign/autonomous-full-redesign` | `11be44110` | ANTENATO |
| `origin/auto/fyp-followups` | `cd8f0e437` | ANTENATO |
| `origin/auto/fyp-leagues-integration` | `30ae9098a` | ANTENATO |
| `origin/auto/fyp-leagues-product-adoption` | `66eefe7c1` | ANTENATO (**= HEAD**) |
| `origin/redesign/wave1-phase2-3a` | `e336d9d30` | ANTENATO |
| `origin/redesign/wave2-typography` | `a8a35891c` | ANTENATO |
| `origin/redesign/wave3-home` | `17173f222` | ANTENATO |
| `origin/consolidation/design-ready` | `be3e059bc` | ANTENATO |
| `origin/main` | `d32013321` | ANTENATO |

**Nessun merge manuale è stato eseguito**, perché nessuno serviva: la catena era
già lineare e completa. HEAD coincide esattamente con la punta di
`auto/fyp-leagues-product-adoption`; rispetto a `origin/main` la branch è avanti
di **36 commit**, con 181 file modificati (+22 184 / −4 830).

---

## C. Cancelli statici

| Cancello | Comando | Esito |
| --- | --- | --- |
| Formattazione | `dart format --output=none --set-exit-if-changed lib test tool integration_test` | **342 file, 0 cambiati**, uscita 0 |
| Analisi | `flutter analyze` | **`No issues found!`** (105,6 s), uscita 0 |
| Test | `flutter test --exclude-tags golden` | **tutti verdi**, uscita 0 |
| Spazi e marcatori | `git diff --check` e `git diff --check origin/main HEAD` | puliti, uscita 0 |
| Marcatori di conflitto | ricerca di `<<<<<<<` / `>>>>>>>` su `lib test ios android integration_test tool scripts` | nessuna occorrenza |

La formattazione è stata misurata sui **342 file `.dart` tracciati**: i soli
fuori da `lib/`, `test/` e `tool/` sono i due sotto `integration_test/`, ed erano
inclusi. `build/` non è mai stato attraversato — è ignorato da `.gitignore:33`.

Igiene del diff rispetto a `origin/main`: **zero** aggiunte di `print(`,
`skip: true`, `solo: true` in `lib/` e `test/`.

---

## D. Conteggio dei test

| Suite | Test |
| --- | --- |
| `flutter test --exclude-tags golden` | **1063** |
| `flutter test --tags golden` | **7** |
| **Totale** | **1070** |

Riferimento storico: `CLAUDE.md` registrava 810 test al 2026-08-17. La crescita
a 1070 è il lavoro su leghe private, H2H e adozione delle decisioni di prodotto.

---

## E. Golden

`flutter test --tags golden` eseguito **senza `--update-goldens`**: 7 test su 7
verdi.

La prova che conta non è solo l'uscita 0, ma che **l'albero di lavoro sia rimasto
pulito subito dopo**: `git status --porcelain -uall` non stampa nulla, quindi
nessuna immagine di riferimento è stata riscritta durante l'esecuzione.

---

## F. Debito `AppColors`

Misurato col comando di `CLAUDE.md`:

| Ambito | Usi | File |
| --- | --- | --- |
| **Fuori da `lib/core/theme/`** | **589** | 77 |
| Dentro `lib/core/theme/` | 92 | 3 (`app_theme.dart` 85, `score_colors.dart` 6, `app_colors.dart` 1) |
| Totale | 681 | 80 |

**589 è esattamente il baseline corrente. Il debito non è aumentato.**

Andamento lungo la catena, per mostrare che il numero è sceso e non salito:

| Riferimento | Usi fuori dal tema |
| --- | --- |
| `origin/main` | 637 |
| `origin/redesign/autonomous-full-redesign` | 592 |
| `origin/auto/fyp-followups` | 592 |
| `origin/auto/fyp-leagues-integration` | 589 |
| **HEAD** | **589** |

Non è servita nessuna deroga: non è stato aggiunto un solo riferimento.

---

## F-bis. Integrità dell'albero e del design congelato

- **Nessuno sporco tracciato**, niente in staging, nessun file non tracciato
  (`git status --porcelain -uall` vuoto). Questo gate non ha usato lo stash.
- **`design/current` invariato**: 0 file diversi rispetto a
  `origin/redesign/autonomous-full-redesign`, `origin/auto/fyp-followups` e
  `origin/auto/fyp-leagues-integration`.

  La verifica dei digest merita una nota, perché **il primo tentativo mente**:
  `sha256sum -c SOURCE_DIGESTS.sha256` fallisce su tutti e 18 i file. Non è una
  manomissione: `core.autocrlf=true` fa uscire i file dal checkout con CRLF,
  mentre i digest sono calcolati su contenuto LF. Confrontando gli **oggetti
  git** (`git cat-file blob HEAD:design/current/<path>` inviato a `sha256sum`)
  il risultato è **18 su 18 corrispondenti, 0 divergenze**.
- **`lib/core/theme/score_colors.dart` invariato**: diff vuoto contro `main`,
  `origin/main`, `redesign/autonomous-full-redesign` e
  `auto/fyp-leagues-integration`. SHA-256 del file:
  `e18060c2a2a5cb04c47e0e22008029e4665fe773b21fd88c6cad2ada846fe8ae`.
- **Nessun segreto.** Nessun file `.jks`, `.keystore`, `.p12`, `.p8`,
  `.mobileprovision`, `key.properties`, service account o `.env` è tracciato.
  Le uniche chiavi che una ricerca segnala sono le **Web API key Firebase** in
  `lib/firebase_options.dart` e `lib/firebase_options_beta.dart`: sono
  identificatori client pubblici per costruzione, e sono **identiche a `main`**
  (diff vuoto) — non introdotte qui.

---

## G. E2E sulla beta

Eseguito **`scripts/e2e-leghe-client-beta.js`** — l'E2E più completo presente —
contro **`fanta-youpong-beta`** e solo quello.

```
ESITO: 93 ok, 0 ko          (uscita 0)
```

**Nessun deploy. Nessuna modifica al backend.**

Difese verificate prima di scrivere qualunque cosa:

- lo script **rifiuta** qualunque chiave di servizio il cui `project_id` non sia
  `fanta-youpong-beta`;
- guardia H2H: prima di pubblicare una fantagiornata sintetica controlla che
  **nessuna lega vera** sia ammissibile e non avviata — `OK nessuna lega VERA
  verrebbe avviata da questa prova`;
- soli account **sintetici** col prefisso `fyp-cli-e2e-`, creati e distrutti
  dallo script. Nessun account di tester reale è stato letto, scritto o
  abilitato; l'entitlement `active` è stato dato solo ai sintetici.

Copertura richiesta dal gate, tutta presente e tutta verde:

| Richiesta | Sezione dell'E2E |
| --- | --- |
| lega a punti | §1 creazione |
| lega H2H | §5–6 |
| rinomina | §1 — accetta 40, **rifiuta 41 con `NAME_INVALID`**, normalizza gli spazi |
| inviti | §2 — creazione, ingresso di due membri, elenco degli attivi |
| cessione | §3 — rifiuto ai non proprietari, rifiuto a sé stessi, cessione, campi della risposta, specchi coerenti |
| scioglimento | §4 — owner-only, sparizione da «Le mie leghe» di tutti, inviti revocati, `giaSciolta` |
| liberazione del posto | §4 — `leaguesCount` misurato su un terzo (`p3`), non su chi scioglie |
| risultato e classifica H2H | §6 — vittoria 3, pareggio 1, rank denso, nomi assenti (solo uid) |
| ingresso negato dopo l'avvio | §7 — `JOIN_CLOSED_AFTER_START`, `alreadyMember`, `leagueUnavailable` |
| successione | §10 — erede il più anziano; **senza superstiti la lega si scioglie, non resta orfana** |

Provati oltre alla lista: idempotenza (chiave `uid_clientRequestId`; il riuso
rifiutato **non muove un solo documento**), ripetizione identica del girone al
secondo ciclo, e `proiettaProssimoTurno()` verificata contro il calendario
congelato.

Nessuna regressione di backend trovata: **nessun `BACKEND_REGRESSION_FOUND`**.

---

## H. Prova del ripristino della beta

Il ripristino non è stato preso sulla parola dello script. È stato misurato con
uno **strumento indipendente e in sola lettura**, eseguito **prima** e **dopo**,
che rilegge tutto dal remoto.

Stato prima e stato finale, a confronto campo per campo:

```
IDENTICI: la beta e tornata esattamente allo stato di partenza.
```

| Voce | Prima | Dopo il gate |
| --- | --- | --- |
| `config/season` | `{"deadlineMinutes": 15}` | `{"deadlineMinutes": 15}` |
| `currentSeasonId` | **assente** | **assente** |
| `deadlineMinutes` | 15 | **15, invariato** |
| `leagues` | 0 | 0 |
| `leagueInvites` | 0 | 0 |
| `leagueIdempotency` | 0 | 0 |
| `fantagiornate` | 3 | 3 |
| fantagiornate sintetiche (numero ≥ 9000) | 0 | 0 |
| `classifiche/generale/entries` | 13 reali | 13 reali, **0 sintetiche** |
| documenti `classifiche` sintetici | 0 | 0 |
| account Auth sintetici | 0 | 0 |
| entitlement sintetici | 0 | 0 |
| entitlement attivi su utenti reali | 0 | 0 |
| `users` | 18 | 18 |

Il dettaglio che rende la prova non banale: **`currentSeasonId` non esisteva**
prima del gate. Un ripristino ingenuo l'avrebbe lasciato scritto a `"2026-27"`.
Lo script prende il ramo giusto — `FieldValue.delete()` su quel solo campo — e
`deadlineMinutes` sopravvive perché la scrittura è `{merge: true}`.

**Non è stato usato il vecchio restore globale**
(`gestfyp/scripts/restore-beta.js`), che rimetterebbe il database allo stato di
un file cancellando quel che è successo nel frattempo. Solo snapshot mirato e
smontaggio mirato.

---

## I. Build e impronte per il OnePlus

Dispositivo: **OnePlus Nord AC2003, Android 12 (API 31)**, via **ADB wireless**
(`192.168.0.125:43497`; l'USB `014c10de` era presente ma non è stato usato).

Prima della build usata come evidenza è stato eseguito **`flutter clean`**, come
prescritto: è la misura che esiste per il difetto del 20/07/2026, quando Gradle
riusava un `libapp.so` stantio e l'APK usciva nuovo con dentro codice vecchio.

```
flutter clean
flutter build apk --profile --flavor beta \
  --dart-define=FYP_ENV=beta --dart-define=GIT_SHA=66eefe7
√ Built build\app\outputs\flutter-apk\app-beta-profile.apk (85.8MB)
```

| Voce | Valore |
| --- | --- |
| HEAD al momento della build | `66eefe7c15942cbf158f07841bb765cf622db568` |
| Albero al momento della build | **pulito** (targa non `-dirty`) |
| Artefatto | `build/app/outputs/flutter-apk/app-beta-profile.apk` |
| Data e ora | **2026-08-29 17:57:45 +0200** |
| Dimensione | 90 014 300 byte |
| **MD5** | **`6625c7e1e4a821dccd2979ed51321f4f`** |
| SHA-256 | `2ce41ded2baaf6def05786785a628af2c02c9f856741b1852a0be2a8a85e7c41` |
| SHA-1 (quella scritta da Flutter) | `b0fe0dbd9490344053bd255f1bbc73b51187cde1` |
| Pacchetto installato | `com.mav.fyp.beta`, `versionName=1.0.0-beta`, `versionCode=3` |
| Installazione sul dispositivo | 2026-08-29 17:58:16 |

**Verifica del bootstrap**, letta da `logcat` dopo un `force-stop` e un
`logcat -c`:

```
08-29 17:58:30.447 I/flutter: [bootstrap] ambiente=beta projectId=fanta-youpong-beta
```

Entrambi i valori attesi. Vale la pena dire perché il **profile** è il modo
giusto di raccogliere questa prova e non un ripiego: `logBootstrap()`
(`lib/features/bootstrap/startup.dart:148`) esce subito se `kReleaseMode`, quindi
in una build release quella riga **non esisterebbe**. In più è preceduta da un
controllo fail-closed: se `Firebase.app().options.projectId` non fosse quello
ammesso dall'ambiente, l'avvio lancerebbe `EnvironmentMismatchError` invece di
parlare in silenzio col progetto sbagliato.

---

## J. Smoke delle cinque schede

Percorse fisicamente sul dispositivo, dopo accesso con l'account sintetico
`fyp-cli-e2e-h1@fyp-e2e.invalid`.

| # | Scheda | Rotta | Esito |
| --- | --- | --- | --- |
| 1 | Oggi | `/home` | resa corretta: testata con avatar e campanello, avviso notifiche, avviso mercato, calendario, posizione e totale, migliori giocatori |
| 2 | Squadra | `/team` | resa corretta: sotto-schede Formazione/Rosa, ricerca, filtri di categoria, stato vuoto dal componente condiviso |
| 3 | Mercato | `/market` | resa corretta: **budget 350**, **0 di 25**, quote **0/3 · 0/7 · 0/10 · 0/5** — coincidono con `FypRules` |
| 4 | Classifica | `/leaderboard` | resa corretta: filtri generale e giornata, righe con rank, riga propria fissata in basso |
| 5 | Leghe | `/leghe` | resa corretta: due leghe, «2 di 5 leghe usate», ingresso con codice, FAB «Crea lega» |
| — | Profilo | `/profile` dall'avatar | **aperto con `push`: freccia indietro e barra inferiore assente** — è fuori dalla shell, come da contratto |

Nel corso di tutta la camminata, con `logcat` azzerato prima e riletto dopo:
**zero `E/flutter`, zero `RenderFlex … overflowed`, zero eccezioni, zero crash.**

La barra mostra le cinque destinazioni nell'ordine atteso — Oggi, Squadra,
Mercato, Classifica, Leghe — e ogni tocco cambia ramo mantenendo lo stack.

---

## K. Smoke fisico delle leghe private

Eseguito sulla fixture di revisione (`FYP_E2E_FASE=fixture`, 9 ok / 0 ko), che
lascia in piedi **gli stessi dati che l'E2E ha verificato**: una lega a punti con
tre membri e due inviti attivi, e una H2H avviata con quattro giornate giocate.

| Richiesta | Esito osservato |
| --- | --- |
| lista leghe | due schede con modalità, numero membri, stato «In formazione», ruolo FONDATORE; «2 di 5 leghe usate» |
| create | pagina «Crea una lega»: nome con contatore **0/40**, scelta Punti / Scontri diretti con le regole spiegate, e il testo che dichiara **«5 leghe al massimo… 50 membri»**; «Crea lega» disabilitato finché il nome è vuoto |
| points detail | intestazione, «Fondata da», chip di modalità, 3 membri, «Sei 1°» |
| rename | dialogo «Rinomina la lega» col contatore **19/40** — il limite adottato a 40 è vivo sul dispositivo |
| active invites | **due codici attivi**, con «Creato N minuti fa» e **«usato 2 volte»** |
| revoke | conferma «Revocare l'invito?» con la conseguenza esatta: «Il codice smetterà di funzionare per tutti. Chi è già entrato resta in lega.» |
| transfer ownership | dialogo coi **soli altri membri** (il proprietario non è in elenco: niente cessione a sé stessi), «Continua» disabilitato finché non si sceglie |
| dissolve confirmation | dialogo che elenca tutte e cinque le conseguenze del contratto — sparizione per tutti, inviti revocati, nessun ingresso, **posto liberato**, storico conservato — più l'avviso «Non si torna indietro» |
| classifica interna | rank **denso** verificato a occhio: `h2` e `h3` a pari punti (280) condividono il **rank 2** |
| membri | «Membri **3/50**», fondatore col distintivo, pulsanti di espulsione sugli altri |
| H2H detail | **blocco d'ingresso** dichiarato per esteso: «La competizione di questa lega è già iniziata: il calendario è congelato… Un codice generato adesso non farebbe entrare nessuno» |
| H2H scontro corrente | Giornata 9104, «Turno 1 di 3 · ciclo 2», «Tu 81,5 vs fyp-cli-e2e-h4 TT 77», esito «**Vittoria · +3**»; e il **prossimo scontro** proiettato: «Turno 2 di 3 · ciclo 2 — Contro fyp-cli-e2e-h3 TT» |
| H2H standings | rank 1 `h1` **12 PT** (4 giocate · 4V 0N 0P), rank 2 `h4` **6 PT** (2V 0N 2P) — 3 punti a vittoria, aritmetica coerente |
| H2H calendar | tutte e quattro le giornate (9101–9104) con turno e ciclo, entrambi gli incontri per turno, il proprio evidenziato con «(tu)» |

Il calendario dà anche la **prova visiva della ripetizione del girone**: la
giornata 9101 è «Turno 1 di 3» con `h1`–`h4` e `h2`–`h3`, e la 9104 è «Turno 1
di 3 · **ciclo 2**» con gli stessi accoppiamenti e gli stessi lati. È
esattamente ciò che l'E2E asserisce, visto sullo schermo.

Formattazione numerica coerente ovunque, con la virgola decimale italiana:
`81,5` · `82,5` · `83,5` · `84,5` · `312,5` · `301,5`.

Anche qui: **nessuna eccezione, nessun overflow** in `logcat` durante l'intera
sessione.

### Un effetto collaterale prezioso di questo smoke

Il campo **`joinedAt`** è la chiave di `orderBy` di due stream:
`myLeaguesStream` (`lib/core/services/leagues_service.dart:82`, decrescente) e
`membersStream` (`:104`, crescente). È il caso peggiore della classe di difetti
che questo gate esiste per intercettare: se il backend smettesse di scriverlo,
«Le mie leghe» e l'elenco membri non mostrerebbero zeri credibili —
**resterebbero vuoti**. Nessun test Dart lo prova
(`backend_contract_test.dart` scrive `joinedAt` nella propria fixture e poi lo
rilegge, cioè asserisce sé stesso), e le letture dell'E2E usano `.get()` senza
`orderBy`.

Sul dispositivo, oggi, contro la beta reale: «Le mie leghe» ha elencato
**entrambe** le leghe, e la lista membri **tutti e tre** i membri col fondatore
per primo. Le due query ordinate hanno restituito righe, quindi **il backend
deployato scrive `joinedAt`** su entrambe le collezioni. Il rischio resta
sguarnito per il futuro, ma non è aperto oggi.

---

## L. Prontezza iOS verificabile localmente

Verificato da Windows, **senza** toccare Apple Developer Portal, App Store
Connect, APNs, firma remota o prima build iOS.

| Voce | Stato | Evidenza |
| --- | --- | --- |
| `Info.plist` | **corretto** | `CFBundleDisplayName=FantaYouPong`; `CFBundleIdentifier=$(PRODUCT_BUNDLE_IDENTIFIER)`; `NSCameraUsageDescription` e `NSPhotoLibraryUsageDescription` presenti e in italiano; schema `fyp://invite/<token>` documentato |
| `Runner.entitlements` | **corretto e coerente** | `aps-environment = $(FYP_APS_ENVIRONMENT)` (development in Debug, production in Release: la firma è manuale, Xcode non lo riscrive in archive) e `com.apple.developer.associated-domains = applinks:$(FYP_APPLINK_HOST)`, col default su un dominio **riservato `.invalid`** che non può esistere — non si rivendica un host che non si controlla |
| Inizializzazione Darwin delle notifiche | **presente** | `DarwinInitializationSettings` coi permessi non richiesti all'avvio; `PushTokenIndisponibile` distingue «APNs non ha ancora consegnato» da un guasto |
| Manifesto della privacy | **presente e registrato nel target** | `ios/Runner/PrivacyInfo.xcprivacy` referenziato in **tutti e quattro** i punti di `project.pbxproj` (righe 17, 59, 118 e **222, la fase Resources**). È l'unica voce iOS **protetta da test**: `test/core_002_ios_pre_macos_gate_test.dart:59` e `:101` |
| Icone senza canale alfa | **corrette** | letti i byte dell'IHDR: tutti e **21** i PNG di `AppIcon.appiconset` hanno **colour type 2** (RGB), nessun canale alfa e nessun chunk `tRNS`. ITMS-90717 non scatta |
| Solo iPhone | **confermato** | `TARGETED_DEVICE_FAMILY = 1` in tutte e tre le configurazioni (`project.pbxproj`, righe 357, 484, 537) |
| Documenti Apple | **coerenti** | `docs/release/APPLE_READINESS.md` riletto contro il codice: le affermazioni verificabili corrispondono (device family, versione `1.0.0+3`, quattro registrazioni del manifesto, zero alfa su 21 icone, target di deployment 15.0) |

### Cosa resta necessariamente dipendente da Mac o da Apple

Non tentato, e non tentabile da qui:

1. **Capability sull'App ID `TH3W7L75QT.com.fantayoupong.ios` (**non** `com.mav.fyp`, che e' l'applicationId Android: su iOS il bundle e' quello della scheda App Store esistente)** — Push Notifications **e**
   Associated Domains, con rigenerazione dei provisioning profile. Sono **due**,
   non una: senza la seconda `codesign` fallisce allo stesso modo.
2. **Chiave APNs `.p8`** caricata nella Firebase Console.
3. **Prima build firmata e installabile** (`flutter build ipa`): mai eseguita.
   Esiste evidenza di `xcodebuild build-for-testing` su runner macOS, non di un
   archive firmato.
4. **`ios/Podfile.lock` è vecchio**: il primo `pod install` su un Mac lo
   riscriverà. Da qui si può solo saperlo.
5. **Account demo per il revisore**, URL pubblico della privacy policy,
   nutrition labels, classificazione per età, screenshot e descrizione su App
   Store Connect.

---

## M. Regressioni trovate e corrette

**Nessuna.** Nessun bug funzionale, di dati o di layout è emerso in nessuno dei
cancelli: statici, E2E, smoke a cinque schede, smoke delle leghe.

Di conseguenza, come previsto dalla politica del gate, **il codice non è stato
modificato**.

Due cose meritano comunque di essere scritte, perché sono state guardate da
vicino e nessuna delle due è un difetto.

### M.1 — Il «312,5» in classifica contro lo «0 PT» in Oggi e Profilo (AMBIENTE DI PROVA)

Sul dispositivo, con la fixture montata, la Classifica generale e la classifica
interna della lega mostravano **312,5** per l'account sintetico, mentre Oggi e
Profilo mostravano **«TOTALE 0 PT — da inizio stagione»**. Sembrava
un'incoerenza numerica, cioè esattamente una delle cose che questo gate deve
sorvegliare.

Non lo è. La fixture **scrive quel numero apposta**
(`scripts/e2e-leghe-client-beta.js:1079`, `generale[UID.h1] = 312.5`) in
`classifiche/generale/entries`, «o la lega a punti mostrerebbe tre `—` e la
schermata non direbbe niente». Il totale «da inizio stagione» è un'altra
grandezza, che la fixture non semina e che per un account senza rosa (0 su 25)
vale correttamente 0. Due quantità diverse, entrambe rese correttamente dalla
propria fonte. Dopo lo smontaggio non resta nulla di tutto ciò (§H).

### M.2 — Il rank «0» nella riga fissata (AMBIENTE DI PROVA)

Sempre con la fixture, la riga propria in Classifica generale portava il rank
`0`, mentre le righe reali sopra mostravano ranghi corretti (1, 2, 3, 4…).

Causa: i documenti reali di `classifiche/generale/entries` contengono un campo
**`rank`** scritto dal server (verificato leggendo la beta: `{"rank":1,…}`,
`{"rank":3,…}`, `{"rank":8,…}`). La fixture scrive solo
`uid, username, teamName, punti` — **senza `rank`** — e il client mostra
correttamente il valore di default. È una **lacuna della fixture rispetto alla
forma del documento reale**, non un difetto del client, e per disciplina non è
stata «aggiustata» opportunisticamente qui.

---

## N. Regressioni di backend

**Nessuna.** Nessun `BACKEND_REGRESSION_FOUND`.

Le 93 asserzioni dell'E2E contro le callable deployate sulla beta sono passate
tutte, compresi i casi negativi (`NAME_INVALID`, `JOIN_CLOSED_AFTER_START`,
`TRANSFER_TO_SELF`, `LEAGUE_DISSOLVED`, `NOT_MEMBER`, `REQUEST_ID_INVALID`,
entitlement mancante), l'idempotenza e la successione. Nulla è stato aggirato
lato client.

---

## O. Blocchi reali irrisolti

**Nessuno.** Tutto ciò che è sotto il controllo di questa repository è verde.

Restano però **lacune di copertura** che il gate ha chiesto di individuare e che
è giusto dichiarare, invece di lasciar credere che quei contratti siano provati.
In ognuno di questi casi **il comportamento del prodotto è corretto e
verificato**; ciò che manca è l'assertion che lo difenda da una regressione
futura. Nessuna di esse blocca il candidato.

| Contratto | Stato reale | Copertura |
| --- | --- | --- |
| Navigation shell a 5 rami | corretto — **verificato fisicamente** (§J) | `navigation_shell_contract_test.dart` legge `app_router.dart` come **testo** e conta `StatefulShellBranch(` con una regex: allinea barra e rami, ma non monta mai il router |
| Profilo fuori dalla shell | corretto — **verificato fisicamente**: si apre con `push`, barra assente (§J) | il `push` non è fissato da nessun test: nessun test cita `ProfileAvatarButton` né `context.push('/profile')` |
| Instradamento delle notifiche | mappatura tipo → rotta **completamente fissata** (`notification_route_test.dart`) | la metà «tocco → navigazione» (`NotificationNavigationService`, scelta fra `go` e `push`, coda con TTL) non ha test |
| Tema della schermata d'errore d'avvio | **coperto bene** — font, colori, assenza del testo di ripiego giallo | — |
| **Feedback di cancellazione dell'account** | implementato (`lib/features/profile/profile_page.dart:343-357`) | **nessun test**: la correzione che tiene aperto il dialogo attraverso l'`await`, per poter mostrare `friendlyError()`, non è protetta |
| **VoteBadge, etichetta a 4 caratteri** | **corretto, misurato in questo gate** (sotto) | il test esistente è una tautologia: asserisce `width >= 46`, che è la `minWidth` stessa |
| Colori e S.V. di VoteBadge | **coperti bene** (loop su 3/5/7/9/11 contro `scoreColor()`) | — |
| Payload di richiesta delle callable | corretti — provati dall'E2E JS su 9 callable | nessun test Dart osserva la mappa che `LeaguesService` mette sul filo: il fake fissa i **nomi dei parametri Dart**, non le chiavi stringa |
| `joinedAt` | **scritto dal backend, verificato oggi** (§K) | nessuna assertion lo prova |
| iOS: `Info.plist`, entitlements, init Darwin, icone, iPhone-only, coerenza dei documenti | **tutti corretti** (§L) | **non protetti**: dei sei, nessuno ha un test. L'unico difeso è il manifesto della privacy |

Sul VoteBadge a 4 caratteri — la voce che `CLAUDE.md` segnala come regressione
già pagata — non mi sono fermato al giudizio «non coperto». Ho **misurato** le
larghezze reali con una prova diagnostica temporanea (poi rimossa; l'albero è
tornato pulito), su tutte e quattro le varianti e per le etichette `7,0`,
`10,0`, `44,0` e `-2,0`:

| Variante | `7,0` | `10,0` / `44,0` / `-2,0` | Troncato |
| --- | --- | --- | --- |
| pagella | 53,8 px | **71,0 px** | no |
| riga | 50,8 px | **67,0 px** | no |
| verdetto | 59,8 px | **79,0 px** | no |
| dettaglio | 68,8 px | **91,0 px** | no |

Larghezza intrinseca del testo uguale alla larghezza disegnata in tutti e
sedici i casi, nessuna eccezione: **la pastiglia si allarga e non taglia**. Il
contratto regge nel prodotto; è solo il test che non lo difenderebbe.

---

## P. Commit

Non è servito **nessun commit di codice**: nessuna correzione era necessaria, e
la politica del gate vieta la pulizia opportunistica.

L'unico commit è **questo rapporto**, `docs/release/FINAL_INTEGRATION_GATE.md`.

---

## Q. Prova del remoto

Push **non forzato**, esclusivamente su `auto/fyp-final-integration-gate`.
Mai su `main`.

```
git push origin auto/fyp-final-integration-gate:auto/fyp-final-integration-gate
 * [new branch]      auto/fyp-final-integration-gate -> auto/fyp-final-integration-gate
```

| Riferimento | SHA |
| --- | --- |
| HEAD locale | `1fbee0cde14bf19b471efaf55336f37143366726` |
| `origin/auto/fyp-final-integration-gate` | `1fbee0cde14bf19b471efaf55336f37143366726` |

`git ls-remote origin auto/fyp-final-integration-gate` conferma lo stesso SHA:
locale e remoto coincidono.

Riferimenti remoti **non toccati**, riletti dopo il push:

| Riferimento | SHA | Nota |
| --- | --- | --- |
| `refs/heads/main` | `d320133211a96214c8f00ffdfedb6b01325ef7c5` | **invariato** rispetto alla lettura di inizio gate |
| `refs/heads/auto/fyp-leagues-product-adoption` | `66eefe7c1…` | invariato |
| `refs/heads/auto/fyp-leagues-integration` | `30ae9098a…` | invariato |

Il commit successivo a questa tabella è l'unico altro di questo gate: aggiunge
qui il proprio predecessore, perché un rapporto che dichiara il push non può
contenere lo SHA di sé stesso.

---

## R. Produzione intatta

- L'unico progetto Firebase contattato è **`fanta-youpong-beta`**, e lo script
  rifiuta per costruzione qualunque altra chiave.
- Il progetto di produzione **`fanta-youpong` non è mai stato contattato**:
  nessuna lettura, nessuna scrittura, nessun deploy.
- L'APK costruito è **flavor `beta`** → `com.mav.fyp.beta`, con `FYP_ENV=beta`,
  e il bootstrap sul dispositivo lo conferma
  (`projectId=fanta-youpong-beta`). Il pacchetto di produzione `com.mav.fyp`,
  pure presente sul telefono, non è stato toccato.
- **Nessun deploy di Cloud Functions**, **nessuna modifica al repository
  `gestfyp`**.
- Nessun `main` è stato mergiato.

---

## Esito

Tutti i cancelli sotto il controllo di questa repository sono verdi: catena di
discendenza dimostrata, albero e design congelato integri, analisi pulita, 1070
test verdi, golden verdi senza rigenerazione, debito `AppColors` fermo a 589,
E2E sulla beta 93 su 93 con ripristino provato campo per campo, artefatto
costruito da albero pulito dopo `flutter clean` e verificato sul dispositivo
fisico, cinque schede e leghe private percorse senza una sola eccezione,
prontezza iOS locale corretta in ogni voce verificabile da Windows.

Le lacune elencate in §O sono **di copertura, non di comportamento**, e sono
scritte perché la prossima persona sappia dove il codice è giusto ma non difeso.

```
FINAL INTEGRATION GATE PASSED — READY FOR CONTROLLED MERGE
```
