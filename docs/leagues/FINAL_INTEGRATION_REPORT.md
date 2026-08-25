# Leghe private — integrazione client/backend, rapporto finale

**Data:** 2026-08-25 · **Branch:** `auto/fyp-leagues-integration`
**Base:** `cd8f0e4` · **HEAD:** vedi §12
**Backend:** gestfyp `auto/private-leagues-backend` a `7c763f6`, deployato su
`fanta-youpong-beta` — **non modificato da qui, nessun deploy, produzione mai
toccata.**

---

## 1 · Cosa è stato integrato

Il backend beta ha aggiunto cinque cose. Il client ne consumava zero.

| capacità backend | stato client prima | ora |
|---|---|---|
| `listLeagueInvites({leagueId})` | **nessun aggancio** | integrata |
| `renameLeague({leagueId, name})` | **nessun aggancio** | integrata |
| `onUserProfileLeagueSync` | consumo già corretto, non verificato | **verificato**, nessun aggiramento aggiunto |
| cleanup completo dell'account | nessuna duplicazione | **verificato**, e corretto un difetto di interpretazione |
| rules/indexes deployati | — | nessun blocco lato client (§10) |

### `listLeagueInvites` — gestione reale degli inviti attivi

**Il buco che chiude.** `revokeLeagueInvite` esisteva già ed era completa, ma
poteva revocare soltanto un token che il client aveva ancora **in memoria** —
cioè uno generato in quella sessione, su quel dispositivo. Chiuso il telefono,
un codice condiviso per sbaglio restava valido e **nessuna schermata poteva
nemmeno dire che esistesse.** Non mancava una mutazione: mancava il modo di
NOMINARE ciò che si vuole revocare.

Cosa fa ora l'amministratore di una lega:

- **vede** tutti i codici attivi, compresi quelli creati da un altro
  dispositivo, in una sessione precedente, o da un altro amministratore;
- **li distingue**: data di creazione in prosa (`Creato 5 minuti fa`), numero
  di utilizzi, e l'autore — ma **solo se non è lui**, perché «da Marco» accanto
  al proprio codice sarebbe rumore;
- **copia e condivide** ogni codice (foglio di sistema, nessun SDK di terzi);
- **revoca** un invito qualsiasi, non solo l'ultimo;
- legge **«Sono mostrati i codici più recenti: la lega ne ha altri»** quando il
  server dichiara `troncato`.

Scelte che vanno sapute:

- **Nessuna pastiglia «attivo».** Il server filtra revocati, scaduti ed
  esauriti prima di rispondere: ogni riga che arriva è per costruzione valida e
  revocabile. Un'etichetta uguale su tutte le righe non distinguerebbe niente.
- **`url` e `deepLink` arrivano e restano fuori dal modello.** Il prodotto
  condivide il CODICE, non un indirizzo che trasporti il token. Un test lo
  verifica sul payload reale. **Nessuna URL `fantayoupong.it` compare da
  nessuna parte.**
- **Il comando «Genera» è sempre disponibile**, non solo a elenco vuoto. Prima
  esisteva un invito per volta perché il client ne sapeva tenere uno solo, non
  perché il prodotto lo volesse: un codice per il gruppo e uno per la persona a
  cui lo mandi di persona sono due inviti legittimi, e ora si revocano
  separatamente.
- **L'elenco si chiede una volta sola**, e solo a chi amministra. Il ruolo
  arriva dai membri — cioè dal secondo stream — quindi l'innesco sta in
  `_pubblica()` e non in `avvia()`. A un membro semplice la callable non viene
  nemmeno spesa per farsi dire di no.

### `renameLeague` — rinomina della lega

`League.name` era in sola lettura: l'unico modo di correggere un refuso era
rifare la lega da capo.

- Comando (matita) accanto al nome nel dettaglio, **solo** per owner/admin e
  **solo** se la lega non è archiviata (`puoRinominare`). Non è la difesa: il
  server riverifica il ruolo e rifiuta comunque una lega archiviata.
- Finestra con validazione dal vivo, contatore 3–30, e l'errore **sotto il
  campo da correggere** — non nella SnackBar della pagina sotto.
- Casi gestiti: successo, nome invalido (nessun viaggio di rete), permesso
  negato, lega archiviata, caricamento, **doppio tocco**.
- **Il nome nuovo NON viene scritto nello stato.** Arriva dallo stream della
  lega, come per il logo. Il server riscrive lo specchio
  `users/{uid}/leagues/{leagueId}` di **ogni** membro nella stessa transazione:
  è per questo che «Le mie leghe» non ha bisogno di essere riconciliato dal
  client. Verificato sul dispositivo in tutti e tre i posti in cui il nome è
  denormalizzato (§8).

`validaNomeLega` si è spostata da `create_league_cubit.dart` a
`lib/core/models/league_model.dart`, accanto a `LeagueRules`: da quando anche
la rinomina chiede un nome sono due schermate a usarla, e la seconda avrebbe
dovuto importare il cubit della prima per una funzione pura.

---

## 2 · Concorrenza — il fix esistente è preservato, ed esteso

Nessuna delle due callable nuove porta `clientRequestId`: non creano niente,
quindi il server non ha una chiave da cui riconoscere il duplicato e **il
doppio tocco lo deve fermare il client** (vincolo V2 del contratto).

| operazione | chi ferma il doppio tocco | granularità |
|---|---|---|
| generazione invito | `invitoInCorso` (preesistente) | pagina |
| **revoca** | `revocheInCorso` | **per token** |
| **rinomina** | `rinominaInCorso` | finestra |
| logo | `logoInCorso` (preesistente) | pagina |
| uscita | `_uscitaInCorso` (preesistente) | pagina |

**La revoca è un INSIEME, non una bandiera.** Con più righe una bandiera sola
spegnerebbe i comandi di tutte per la revoca di una, e non saprebbe dire quale
riga sta lavorando. L'insieme si ricalcola sempre dallo stato **corrente**, mai
da quello catturato prima dell'`await`: fra la partenza e la risposta gli
stream si muovono, e riscrivere l'insieme di prima riaprirebbe una revoca
ancora in volo.

**Le quattro operazioni non si azzerano a vicenda.** `_pubblica()` aggiorna lo
stato precedente invece di ricostruirlo, quindi elenco, revoche in volo,
rinomina in volo e logo in caricamento sopravvivono alle emissioni degli
stream. Un test lo prova tenendo logo e revoca in volo **insieme** mentre lo
stream emette, e verificando che la revoca che finisce non spenga il logo — era
l'ultimo posto del cubit che ricostruiva lo stato da zero.

Copertura aggiunta dove mancava davvero; nessun test duplicato di quelli già
verdi.

---

## 3 · Classifica interna

Nessuna modifica necessaria: era già uno stream vivo, ricalcolato a ogni
evento. Verificata sul dispositivo con due membri e dense ranking corretto
(entrambi senza punteggio ⇒ posizioni 1 e 2, valore «—», non «0.0»).

Un test nuovo prova che una **rinomina** non fa riaprire la query dei punteggi:
`_firmaMembri` è fatta di uid, la composizione non cambia, e pagare una
rilettura della classifica generale per un cambio di nome sarebbe un costo per
niente.

---

## 4 · Sincronizzazione del profilo — verificata, nessun aggiramento

`onUserProfileLeagueSync` propaga `username`, `teamName` e `profileImageUrl`
nelle membership. **Il client non ha avuto bisogno di nessuna modifica**, e la
verifica dice perché: legge quei tre campi da `membersStream`, che è uno stream
vivo, e la classifica è una funzione dei membri correnti — non una copia presa
all'apertura della pagina.

Tre test nuovi (`test/leagues/league_profile_sync_test.dart`): i tre campi
aggiornati arrivano senza riaprire la pagina, la classifica li mostra subito, e
un cambio di profilo **non** fa riaprire la query dei punteggi.

---

## 5 · Cancellazione dell'account — contratto verificato, e un difetto corretto

**Il client non duplica la pulizia e non la aspetta**, ed è giusto così:
`cleanupUserData` è un trigger sulla cancellazione dell'utente, gira dopo, lato
server, con `failurePolicy: true`, e ritenta da solo — membership, specchi,
contatori, inviti e idempotenza compresi. Il client ha **una** cosa da
interpretare: se l'account è stato cancellato.

**E la interpretava male.** Il dialogo si chiudeva **prima** di chiamare
`deleteAccount()` — «chiusura preventiva in vista del cambio di root». Se la
cancellazione poi falliva (rete assente, sessione non più recente), il
`setState` del catch cadeva su un dialogo già smontato: **l'errore non lo vedeva
nessuno.** L'utente restava con l'account intatto, senza una riga che glielo
dicesse, convinto di averlo cancellato.

Corretto: si cancella prima e si chiude dopo, il `Navigator` si cattura prima
dell'`await`, e il catch scrive nel dialogo che è ancora aperto.

⚠️ **Non è coperto da un test automatico, e va detto.** `AuthService` costruisce
`FirebaseAuth.instance`, `FirebaseFirestore.instance` e
`FirebaseStorage.instance` negli **inizializzatori di campo**: nessuna sua
sottoclasse è istanziabile in un widget test senza Firebase inizializzato, e la
finestra non è raggiungibile. Renderlo iniettabile è un lavoro su un servizio
core usato ovunque — fuori da questa integrazione, e da decidere a parte.

---

## 6 · Fixture beta — prima, durante, dopo

Tooling **beta-only già presente** (`scripts/fixture-beta.js` di gestfyp:
allowlist di un solo progetto, letta dalla chiave di servizio, non da un flag).
Il vecchio restore globale **non è stato usato**.

**Prima** (letto dal remoto):

```
config/season = { "deadlineMinutes": 15 }        ← currentSeasonId ASSENTE
```

**Preflight, PRIMA della fixture** — contro le callable vere:

```
OK   createLeague rifiuta senza config/season.currentSeasonId
     → SEASON_NOT_CONFIGURED
```

**Fixture applicata** — un solo campo, snapshot mirato:

```json
{"path": "config/season", "campi": {"currentSeasonId": "2026-27"}}
```
```
snapshot: currentSeasonId = "__ASSENTE__"   ← per rimuoverlo al ripristino
config/season = { "deadlineMinutes": 15, "currentSeasonId": "2026-27" }
```

`deadlineMinutes` **preservato**, nessun altro campo toccato.

**Account:** solo i sintetici `fyp-e2e-*` creati dal meccanismo già approvato
(`seed()` di gestfyp). `entitlement: {status: "active"}` **solo su quelli**.
Nessun account reale letto, scritto o cancellato.

**Dopo — ripristino e prova dal remoto:**

```
ripristinato: config/season <- currentSeasonId
OK   config/season.currentSeasonId = "__ASSENTE__"

rilettura: config/season = { "deadlineMinutes": 15 }
```

**Dati temporanei rimossi**, con verifica:

```json
{"leghe":1,"inviti":2,"specchi":2,"idem":4,"entries":0,"utenti":3,"authRimossi":4}
{"residuiLeghe":[],"residuiInviti":[],"residuiAuth":[],"pulito":true}
```

---

## 7 · E2E contro le callable REALI di beta

Oltre all'E2E del backend (57/57, di gestfyp), è stata eseguita una cattura
mirata per verificare che i **payload registrati nel contract test del client**
abbiano la forma che il backend deployato manda davvero, invece della forma
dedotta leggendo il sorgente. **33 controlli su 36 verdi**; i tre non verdi
sono due difetti dello script di cattura e **una divergenza vera** (§9).

`listLeagueInvites` — payload reale confermato campo per campo:

```json
{"invites":[{"inviteId":"…","fingerprint":"5558c1f4166f","createdBy":"fyp-e2e-owner",
  "createdAt":1787643095818,"expiresAt":null,"useCount":1,"maxUses":null,
  "url":"https://fanta-youpong-beta.web.app/invito/…","deepLink":"fyp://invite/…"}],
 "troncato":false}
```

- `createdAt` è un **numero** (millisecondi), non un `Timestamp` — il client lo
  legge come data;
- `expiresAt` e `maxUses` **nulli in V1**, letti comunque;
- `troncato` **in italiano**, come lo manda gestfyp;
- `useCount` conta l'ingresso reale;
- `url`/`deepLink` presenti sul filo e **tenuti fuori** dal modello.

`renameLeague` — payload reale: `{"ok":true,"name":"Contratto client rinominata"}`,
con il nome **normalizzato dal server** (spazi collassati e tagliati).

Autorizzazione, owner contro membro, sulle callable vere:

| chiamata | come membro | esito |
|---|---|---|
| `listLeagueInvites` | ✓ | `NOT_AUTHORIZED` / `PERMISSION_DENIED` |
| `renameLeague` | ✓ | `NOT_AUTHORIZED` |
| `removeLeagueMember` | ✓ | `NOT_AUTHORIZED` |
| `leaveLeague` come owner | ✓ | `OWNER_CANNOT_LEAVE` |

Più: `joinLeague` ripetuta ⇒ `alreadyMember`; revoca di un invito **precedente**
(non l'ultimo) ⇒ sparisce dall'elenco e resta esattamente l'altro; revocare due
volte non è un errore; nome corto ⇒ `NAME_INVALID`; **fan-out del nome negli
specchi di ogni membro** nella stessa transazione.

---

## 8 · Dispositivo fisico

**OnePlus Nord AC2003, Android 12, ADB su Wi-Fi** (`192.168.0.17:37833`).

Build usata come evidenza — **`flutter clean` prima del build**, come richiesto:

```
flutter clean && flutter pub get
flutter build apk --profile --flavor beta \
  --dart-define=FYP_ENV=beta --dart-define=GIT_SHA=46ef32e
```

| | |
|---|---|
| HEAD della build | `46ef32e2518750ae81ddf72ed9604d8dadc05bea` |
| APK | `build/app/outputs/flutter-apk/app-beta-profile.apk` |
| dimensione | 89 506 216 byte |
| **SHA-256** | `0d51bb60312eb4898d9f6251f90d808f49d96ab712504b43107f29c836088d5e` |

**Bootstrap verificato sul dispositivo** (schermata Dettagli tecnici, che legge
il `projectId` REALE da `Firebase.app().options`, non l'ambiente dichiarato):

```
Versione 1.0.0-beta (build 3)
Ambiente: beta
Progetto: fanta-youpong-beta
Commit: 46ef32e
```

Flussi verificati, tutti contro le callable beta reali:

| # | flusso | esito |
|---|---|---|
| 1 | Leghe vuote | ✓ «Nessuna lega privata», entrambe le vie d'ingresso |
| 2 | Crea lega | ✓ `createLeague` con la fixture attiva |
| 3 | Dettaglio | ✓ nome, fondatore, pastiglie, membri 1/50 |
| 4 | **Inviti attivi** | ✓ elenco vuoto → 1 → **2 codici**, ciascuno con i suoi comandi |
| 5 | **Revoca** | ✓ revocato il **precedente**, l'altro resta |
| 6 | **Rename** | ✓ nel dettaglio **e** nell'elenco «Le mie leghe» **e** nell'anteprima dell'invito |
| 7 | Join by code | ✓ anteprima → ingresso, membri 2/50 |
| 8 | Già membro | ✓ «Sei già in questa lega» + «Apri lega», nessun ingresso |
| 9 | Classifica interna | ✓ due righe, dense ranking, «—» per chi non ha punteggio |
| 10 | Autorizzazione | ✓ da membro: **niente sezione Invita, niente matita di rinomina** |

Il punto 6 è la prova che il nome è stato riscritto in **tutti e tre** i posti
in cui è denormalizzato, nella stessa transazione del server.

Il sottotitolo dell'invito è passato da «Creato adesso» a «Creato 1 minuto fa»
fra due schermate: la data viene dal server, non dal client.

> **Nota per chi usa il dispositivo.** Il test richiedeva account sintetici, e
> quindi l'account che era autenticato **nella build beta** è stato
> disconnesso. Va rifatto l'accesso in `com.mav.fyp.beta`. **L'app di
> produzione (`com.mav.fyp`) non è stata toccata.** Al termine il dispositivo è
> stato lasciato sulla schermata di accesso, e gli account sintetici sono stati
> cancellati.

---

## 9 · Divergenza trovata, non inventata: la lunghezza del nome

Misurato contro la beta: **`renameLeague` accetta e salva un nome di 31
caratteri.** Il server usa `NOME_MAX = 40`; il client `nomeMaxCaratteri = 30`.

**Non è un difetto di sicurezza**: la direzione è quella innocua — il client
rifiuta prima di chiamare, quindi non manda mai un nome che il server
scarterebbe. Ma il contract test **affermava che i due limiti coincidessero**, e
non era vero: ora registra i due numeri separatamente e verifica l'invariante
che conta (il client non deve MAI essere più permissivo del server).

Due conseguenze reali:

1. un nome fra 31 e 40 caratteri è legittimo per il backend e l'utente non può
   darlo;
2. una lega rinominata dalla console gestfyp può avere un nome che la finestra
   di rinomina del client non riesce a rimandare indietro senza accorciarlo.

**Allineare i due numeri è una decisione di prodotto** — il testo mostrato dice
«da 3 a 30 caratteri», ed è copy approvato — e non è stata presa qui.

---

## 10 · Storage rules drift — NON è un blocco del client

Il rapporto del backend segnala che le storage rules di beta non sono ancora
riallineate al blocco `league_logos`. **Verificato: non blocca il client**, e
non serve nessun deploy da qui.

- **In scrittura** il client non tocca mai Storage: `setLeagueLogo` riceve i
  byte in base64 e scrive con l'Admin SDK, che le rules non le valuta affatto.
- **In lettura** il logo viaggia su una URL con token
  (`…?alt=media&token=…`), che è **autorizzata dal token e non dalle rules** —
  come `getDownloadURL()` per gli avatar. Lo dice il backend stesso:
  *«Il token è una capability: chi ha l'URL vede l'immagine.»*

Il blocco `league_logos` concede `read: if request.auth != null` e nega
`write, delete` — cioè descrive ciò che il client già non fa e già non serve.

**Esito: `deferred backend maintenance`.** Nessun
`BACKEND_STORAGE_RULES_DEPLOY_REQUIRED` da registrare: non c'è evidenza
concreta di un blocco, e inventarne una sarebbe peggio che non segnalare
niente. Il flusso del logo resta comunque **non verificato sul dispositivo** in
questo ciclo (nessuna immagine caricata): se dovesse emergere un problema, è lì
che va guardato per primo.

---

## 11 · Decisioni di prodotto — nessuna presa

Restano aperte, e sono registrate in
[FINAL_PRODUCT_DECISIONS.md](FINAL_PRODUCT_DECISIONS.md) con comportamento
attuale, decisione necessaria e impatto sui due lati:

| # | decisione | nota |
|---|---|---|
| A | calendario e accoppiamenti H2H | `H2H_SCHEDULING_DECISION_REQUIRED` |
| B | sorte della lega quando il fondatore cancella l'account | lascia una lega viva che **nessuno** può amministrare |
| C | trasferimento proprietà / promozione ad admin | `LeagueRole.admin` è dichiarato e **irraggiungibile** |
| D | scioglimento volontario | il lato lettura è già scritto e raggiungibile solo dai test |

**Gli scontri diretti non sono stati nascosti.** Restano selezionabili alla
creazione e la loro schermata dice a che punto sono. Disattivarli sarebbe stato
prendere la decisione A al contrario, e in silenzio.

---

## 12 · Test, commit, prova remota

**Gate finali** (dopo il ripristino della fixture):

```
dart format --output=none --set-exit-if-changed lib test   → 329 file, 0 cambiati
flutter analyze                                            → No issues found!
flutter test --exclude-tags golden                         → 966 passed
flutter test --tags golden                                 → 7 passed, NESSUN update
git diff --check                                           → pulito
```

> `dart format .` sulla radice fallisce leggendo `build/`, cartella generata
> dalla build dell'APK e ignorata da git: è un errore di attraversamento, non
> di formattazione. Il gate gira su `lib test`, che è ciò che il repo versiona.

**Test aggiunti: 49.**

| file | n. | copre |
|---|---|---|
| `test/leagues/leagues_invites_admin_test.dart` | 24 | elenco, revoca di inviti precedenti, rinomina, concorrenza |
| `test/leagues/backend_contract_test.dart` | +10 | payload registrati e confermati contro beta |
| `test/leagues/leagues_pages_widget_test.dart` | +12 | UI elenco inviti e finestra di rinomina |
| `test/leagues/league_profile_sync_test.dart` | 3 | i tre campi propagati arrivano alla UI |

**Debito `AppColors` fuori dal tema: 592 → 589.** Nessun riferimento nuovo; le
tre righe in meno sono la sezione invito migrata a `Theme.of(context)`.

**Commit** (Conventional Commits, uno per blocco logico):

| sha | oggetto |
|---|---|
| `472c2d1` | `feat(leagues): gestire gli inviti attivi e rinominare la lega` |
| `6bf4888` | `fix(account): mostrare il fallimento della cancellazione, invece di nasconderlo` |
| `46ef32e` | `docs(leagues): registrare le quattro decisioni di prodotto ancora aperte` |
| `6b156e5` | `test(leagues): registrare che il client è più stretto del server sul nome` |

Branch `auto/fyp-leagues-integration`, spinto su `origin` senza force.

**Produzione mai toccata.** Nessun deploy. gestfyp non modificata: letta in
sola lettura al worktree `gestfyp-private-leagues-media-links` (`7c763f6`) per
verificare il contratto, e i suoi script beta-only sono stati **eseguiti**, non
cambiati.

---

## 13 · Cosa resta aperto

| | |
|---|---|
| A, B, C, D | decisioni di prodotto — [FINAL_PRODUCT_DECISIONS.md](FINAL_PRODUCT_DECISIONS.md) |
| lunghezza del nome lega (30 vs 40) | decisione di prodotto, §9 |
| test sulla finestra «Elimina account» | serve rendere `AuthService` iniettabile, §5 |
| flusso del logo sul dispositivo | non verificato in questo ciclo, §10 |
| storage rules beta | manutenzione backend differita, nessun blocco client, §10 |
