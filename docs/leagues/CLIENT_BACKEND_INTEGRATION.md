# Leghe private — cosa deve cambiare nel client, quando il backend crescerà

**Aggiornato:** 2026-08-25 · **Branch:** `auto/fyp-followups`

Questo documento risponde a una domanda sola: **se domani gestfyp introducesse
una di queste cinque capacità, quali file di QUESTA repo andrebbero toccati, e
che cosa il client dà già per scontato al punto da vincolare la forma
dell'API.**

Non è una proposta di API. **Nessun endpoint qui dentro è inventato**: dove il
server non offre nulla, la riga dice «non esiste», non un nome plausibile. I
nomi di callable che compaiono sono solo quelli **già chiamati oggi**.

Ogni riferimento è stato verificato leggendo il file, non a memoria. Le righe
si spostano: i simboli no, e sono quelli a contare.

---

## 0 · Il confine, e com'è fatto oggi

`lib/core/services/leagues_service.dart` è l'**unica** porta verso le leghe.
Ogni mutazione passa dal dispatcher privato `_chiama(nome, payload, {timeout})`,
che fa tre cose e vanno sapute perché ogni capacità nuova le eredita:

1. **Sentinella di sessione** prima di partire (`SessioneSentinella`): se la
   sessione è già nota come scaduta non si chiama nessuno.
2. **Timeout esplicito**: 20 s per tutto (`_callableTimeout`), 60 s solo per il
   caricamento del logo (`_uploadTimeout`), perché lì viaggia un'immagine.
3. **Traduzione dell'errore** in `LeagueException` **preservando il codice**,
   così la UI distingue «sei già dentro» da «non ha funzionato».

Regione: `us-east1` (`lib/core/constants/backend.dart`).

### Inventario completo delle callable esistenti

| metodo Dart | callable | payload inviato | cosa legge il client dalla risposta |
|---|---|---|---|
| `createLeague` | `createLeague` | `name`, `mode`, `clientRequestId`, `logoUrl?` | `leagueId` |
| `createInvite` | `createLeagueInvite` | `leagueId`, `clientRequestId` | `inviteId`, `url` |
| `revokeInvite` | `revokeLeagueInvite` | `leagueId`, `inviteId` | niente |
| `resolveInvite` | `resolveLeagueInvite` | `inviteId` | l'anteprima completa |
| `joinLeague` | `joinLeague` | `inviteId`, `clientRequestId` | `leagueId` |
| `leaveLeague` | `leaveLeague` | `leagueId` | niente |
| `removeMember` | `removeLeagueMember` | `leagueId`, `uid` | niente |
| `setLogo` | `setLeagueLogo` | `leagueId`, `image` (base64), `clientRequestId` | `logoUrl` |
| `removeLogo` | `removeLeagueLogo` | `leagueId` | niente |

Letture dirette da Firestore (nessuna callable): `myLeaguesStream` su
`users/{uid}/leagues`, `leagueStream` su `leagues/{id}`, `membersStream` su
`leagues/{id}/members`, `puntiStream` su `classifiche/generale/entries` a
blocchi di 30.

**Nessuna delle cinque capacità di questo documento esiste, tranne la revoca.**

### Tre vincoli che valgono per tutte e cinque

**V1 — `_chiama` restituisce una `Map`, non una lista.** Una risposta con più
elementi deve arrivare annidata (`{'invites': [...]}`), oppure la capacità va
esposta come lettura Firestore. Non è un dettaglio di gusto: è il tipo di
ritorno del dispatcher.

**V2 — `clientRequestId` solo sulle operazioni che CREANO.** Lo mandano
`createLeague`, `createLeagueInvite`, `joinLeague`, `setLeagueLogo`. Non lo
mandano `revokeLeagueInvite`, `leaveLeague`, `removeLeagueMember`,
`removeLeagueLogo`. È una regola, non un caso: dove non c'è chiave di
idempotenza, **il doppio tocco lo deve fermare il client**. `esci()` lo fa con
`_uscitaInCorso`, e il commento accanto dice esattamente perché.

**V3 — `FakeLeaguesService` implementa la classe concreta.** Sta in
`test/leagues/fake_leagues_service.dart` con `implements LeaguesService` e
**senza `noSuchMethod`**: ogni membro pubblico nuovo su `LeaguesService`
**rompe la compilazione dei test** finché non gli si aggiunge l'override. È una
guardia, non un fastidio — nessuna capacità entra senza il suo fake.

### V4 — I `fromWire` non falliscono: ripiegano. È una trappola.

Tutti i parser di enum hanno un ramo di ripiego silenzioso:

| enum | valore sconosciuto diventa |
|---|---|
| `LeagueStatus.fromWire` | `forming` |
| `LeagueMode.fromWire` | `points` |
| `LeagueRole.fromWire` | `member` |
| `InviteViewerState.fromWire` | `joinable` — **il più permissivo** |

Conseguenza concreta: se il server introducesse `status: 'dissolved'`, i client
già installati mostrerebbero la pastiglia **«In formazione»**, in silenzio, su
una lega sciolta. Un valore nuovo su uno di questi campi **non è
retrocompatibile**: o si accompagna a una versione minima del client, o il
valore nuovo va messo in un campo nuovo che i vecchi client ignorano.

---

## 1 · Elenco degli inviti attivi

**Nel client non esiste nessun aggancio.** Non c'è lettura, non c'è modello, e
lo stato ne tiene **uno solo**, in memoria: `LeagueDetailReady.invitoGenerato`,
`LeagueInvite?`, riempito solo da `generaInvito()` e perso alla chiusura della
pagina.

**Cosa manca al modello.** `LeagueInvite` ha **due campi**: `inviteId` e `url`.
Niente stato, niente scadenza, niente autore, niente usi residui. Un elenco
richiede almeno stato e scadenza per essere leggibile.

**Il server manda già più di quel che il client tiene.** Dai payload registrati
in `test/leagues/backend_contract_test.dart`: `resolveLeagueInvite` risponde
con `inviteState: 'active'`, e `createLeagueInvite` con un `deepLink` accanto a
`url`. Entrambi vengono **scartati** dalle factory `fromCallable`. Se un giorno
servisse lo stato di un invito, **il campo esiste già sul filo**.

**`url` è parsato e non viene mostrato da nessuna parte.** La condivisione manda
il **codice** (`inviteId`) più i link agli store, di proposito: nessun indirizzo
che trasporti il token. Un elenco di inviti va quindi costruito su `inviteId`.

**Forma del token, se un elenco lo mostrasse.** L'autorità è
`lib/core/services/invite_link.dart`: 16–64 caratteri `[A-Za-z0-9_-]`, con
`inviteIdBenFormato`, `normalizzaCodiceInvito` e `codiceDaTestoIncollato` già
pronti. Un elenco non deve reimplementare niente di tutto questo.

**File da toccare**

| file | che cosa |
|---|---|
| `lib/core/services/leagues_service.dart` | la lettura nuova — vedi **V1** |
| `lib/core/models/league_invite.dart` | estendere `LeagueInvite` (oggi 2 campi) o affiancargli un modello di riga |
| `lib/features/leagues/bloc/league_detail_cubit.dart` | `invitoGenerato` da singolo a lista: costruttore, `copyWith`, `props`. **`_pubblica()` non va toccato**: aggiorna lo stato precedente invece di ricostruirlo, quindi una lista si conserva da sola |
| `lib/features/leagues/league_detail_page.dart` | `_SezioneInvito` (oggi: o il pulsante «Genera», o `_InvitoGenerato` per uno solo) |
| `test/leagues/fake_leagues_service.dart` | l'override — vedi **V3** |

**Vicolo cieco di oggi:** un amministratore non può vedere né revocare gli
inviti creati da un altro dispositivo o in una sessione precedente. Esistono,
funzionano, e sono invisibili.

---

## 2 · Revoca di inviti precedenti

**Questa c'è già, da capo a fondo, e non è codice morto.** La catena è viva:

`revocaInvito(inviteId)` → `LeaguesService.revokeInvite` → callable
`revokeLeagueInvite` con `{leagueId, inviteId}`, un pulsante nel dettaglio lega
con conferma distruttiva, il fake che registra i revocati, e un test che copre
generazione e revoca.

**La firma non va cambiata.** `{leagueId, inviteId}` indirizza già un invito
qualsiasi. **L'unico limite è che oggi l'`inviteId` può arrivare solo da
`state.invitoGenerato`**, cioè da un invito generato in questa sessione, su
questo dispositivo.

> **La capacità 2 è interamente consumatrice della capacità 1.** Non serve
> lavoro di servizio: serve una lista da cui prendere l'identificativo.

**Cosa cambierebbe comunque nel client**

- Serve un **indicatore di attesa per riga**. Oggi `invitoInCorso` copre la
  *generazione*, non la revoca, e con più righe una sola bandiera non basta.
- I codici d'errore ci sono già e sono già tradotti: `INVITE_REVOKED`,
  `NOT_AUTHORIZED`. Il lato di chi riceve l'invito **non va toccato**:
  `InviteConfirmationCubit` classifica già `INVITE_REVOKED` come definitivo, e
  la pagina non offre «Riprova» su un invito revocato.

---

## 3 · Rinominare una lega

**Nessun aggancio: non esiste metodo, né comando nella UI.** `League.name` è in
sola lettura dal client.

**Quello che è già pronto**

- `LeagueErrorCodes.nameInvalid` (`NAME_INVALID`) esiste ed è già tradotto.
  Oggi lo si può incontrare solo creando una lega.
- `validaNomeLega(String)` è **pura** e già scritta — vive però nel file del
  cubit di *creazione*: una finestra di rinomina o importa quel file, o la
  funzione si sposta.
- I limiti sono in `LeagueRules`: 3–30 caratteri.
- Il precedente architetturale è `setLeagueLogo`: stessa frontiera, stesso
  controllo `possoAmministrare`, che nasconde il comando senza autorizzarlo.
- Lo stemma di ripiego con le iniziali deriva dal nome, quindi **segue la
  rinomina gratis**.

### Il vincolo vero: il nome è denormalizzato in tre posti

| dove | chi lo legge |
|---|---|
| `leagues/{id}.name` | `League.name` — il dettaglio |
| `users/{uid}/leagues/{leagueId}.name` | `LeagueMembershipSummary.name` — **l'elenco «Le mie leghe»** |
| anteprima dell'invito | `LeagueInvitePreview.name` |

**Il client non li riconcilia mai, e non ha modo di farlo.** `MyLeaguesPage` non
ha un gesto di aggiornamento: l'unica risottoscrizione è il «Riprova» dello
stato d'errore.

> **Una rinomina deve riscrivere lo specchio di OGNI membro nella stessa
> transazione server.** Altrimenti chi non ha rinominato continua a vedere il
> nome vecchio nell'elenco fino alla prossima scrittura per un altro motivo —
> cioè, in pratica, finché non entra o esce qualcuno.

Il server scrive anche un `nameLower` che il client non legge mai: va mantenuto
lato server.

Per **V2** una rinomina non crea nulla, quindi non porta `clientRequestId`.

**File da toccare**: il servizio (metodo nuovo), il cubit (metodo + una coppia
`inCorso`/`errore` dedicata, sul modello di `logoInCorso`/`logoErrore`, che
esiste apposta perché un guasto del logo non cancelli l'errore della pagina),
`_Intestazione` nel dettaglio (oggi il nome è un `Text` senza alcun comando
accanto), `validaNomeLega`, e il fake.

Nota di costo: una rinomina che arriva dallo stream **non** fa ricalcolare la
classifica. `_firmaMembri` esiste apposta — decide quando riaprire la query dei
punteggi, e un cambio di nome non la tocca.

---

## 4 · Sciogliere una lega

**Nessun innesco. Ma il lato LETTURA è già interamente costruito, e oggi è
irraggiungibile.** È la capacità con il rapporto lavoro/resa migliore.

L'unica uscita è `leaveLeague`, esplicitamente vietata al fondatore
(`OWNER_CANNOT_LEAVE`), e il pulsante «Esci» **è nascosto** a chi è owner. In
quel punto della pagina un fondatore oggi non vede niente: **è lo spazio vuoto
che un comando di scioglimento riempirebbe.**

La documentazione di `esci()` dice tuttora, in chiaro, che cosa succeda alla
lega quando se ne va chi l'ha creata è **una decisione di prodotto non ancora
presa**. Questo documento non la prende.

### Già pronto e già scritto, ma irraggiungibile

- `LeagueStatus.archived`, con `accettaIngressi == false`.
- La pastiglia **«Archiviata»** in `LeagueStatusChip`.
- Il testo «Questa lega è archiviata e non accetta nuovi membri» al posto del
  comando d'invito.
- Lo stato `LeagueDetailUnavailable`, che copre **entrambe** le forme:
  cancellazione dura (lo stream restituisce `null`) e revoca dei permessi (lo
  stream va in errore). La schermata «Lega non disponibile» c'è già.
- Lato invito: `InviteViewerState.leagueUnavailable`, il codice
  `LEAGUE_UNAVAILABLE`, la mappatura fra i due e il ramo di UI completo.
- `STATUS_TRANSITION_INVALID`, già tradotto.

**Vicolo cieco:** `LeagueStatus.archived` **non è producibile oggi**. Le leghe
nascono `forming` e nulla le fa transitare. Tutto l'elenco qui sopra è
raggiungibile solo dai test.

### Entrambe le forme plausibili funzionano già in lettura

- **Archiviazione morbida** (`status → 'archived'`): si accende tutto quanto
  sopra, **con zero stato nuovo nel client**.
- **Cancellazione dura o revoca dei permessi**: `LeagueDetailUnavailable`, e la
  riga sparisce da `myLeaguesStream`.

Attenzione a **V4**: `'dissolved'` come valore nuovo diventerebbe «In
formazione» sui client già installati. `'archived'` è già capito da tutti.

### Due vincoli sull'API futura

1. **Nessuna chiave di idempotenza**, per **V2**: uno scioglimento non crea
   nulla. Il doppio tocco va fermato nel client, con lo stesso schema di
   `_uscitaInCorso`, e per la stessa ragione già scritta lì.
2. **Deve stare dentro i 20 secondi.** Sciogliere una lega piena significa
   toccare fino a 50 specchi `users/{uid}/leagues`. Oltre il timeout il client
   dice «Server non raggiungibile» **mentre il server sta ancora lavorando**:
   il messaggio peggiore possibile, perché invita a riprovare un'operazione già
   in corso. Se il ventaglio non ci sta, va spezzato o reso asincrono con uno
   stato osservabile.

---

## 5 · Risultati e calendario degli scontri diretti

**È il buco più grande: nessun metodo, nessun modello che sappia leggere una
risposta, nessun campo popolato, nessun widget.** Tutto ciò che esiste è
dichiarazione o materiale da vetrina.

### Due blocchi in vigore adesso

1. Il caricamento della classifica esce subito se la modalità è `headToHead`.
2. La pagina disegna la sezione «Classifica» **solo** in modalità punti.

**Una lega a scontri diretti oggi non ha nessun percorso di classifica.** Non è
un difetto: è coerente, perché i risultati non esistono. Diventa il primo punto
da riaprire quando esisteranno.

### Dichiarato e mai assegnato

- `LeagueStanding.matchPoints` e `LeagueStanding.played`: dichiarati, nel
  costruttore e in `props`, e **mai scritti da nessuna parte** in `lib/` né in
  `test/`.
- `HeadToHeadPoints` (3 / 1 / 0): usato solo come **testo descrittivo** in due
  schermate.
- `LeagueRules.minMembriHeadToHead = 4` e `headToHeadAvviabile` (pari e ≥ 4),
  con `membriMancantiPerAvvio`.
- Il riquadro di formazione, il cui ramo di successo dice all'utente che «il
  calendario delle sfide arriverà con la prossima versione».

**Vicolo cieco:** `headToHeadInFormazione` non può diventare falso, perché lo
stato non lascia mai `forming`. Quel messaggio **è lo stato terminale
dell'intera modalità**.

### `lib/future_features/` non è un punto di partenza affidabile

Ci sono `HeadToHeadMatch`, `HeadToHeadStanding`, `HeadToHeadMatchStatus` e un
contratto con i punteggi. Prima di riusarli, tre avvertenze verificate:

1. **Non sono raggiungibili dall'app**: l'unico punto d'ingresso è una galleria
   dimostrativa che nessuna rotta monta.
2. **`HeadToHeadMatch` non ha factory `fromFirestore` né `fromCallable`**: così
   com'è **non può leggere nessun payload**.
3. **`lib/future_features/leagues/domain/league.dart` dichiara una SECONDA
   classe `League`**, incompatibile con quella di `lib/core/models/`.
   Importarle insieme collide sul nome.

Nella stessa cartella, `league_contract.dart` **contraddice il codice vivo** in
due punti: dice `initialMemberLimit = 20` (il vero è 50) e indica la proiezione
per utente come `users/{uid}/leagueMemberships/{leagueId}`, mentre il percorso
letto davvero è `users/{uid}/leagues/{leagueId}`. **Non è una fonte di verità.**

### Cosa servirebbe

- Nel servizio: una lettura delle partite **e** un fratello di `puntiStream`
  per la classifica. `classificaDaPunti` accetta una `Map<String, double>` con
  ranking denso: **non sa esprimere vittorie, pareggi e sconfitte**, e non va
  piegata a farlo.
- Nei modelli: dare a `HeadToHeadMatch` le factory che non ha, oppure
  riportarne un equivalente in `lib/core/models/` (attenzione alla collisione
  sul nome `League`); e popolare `matchPoints`/`played`, o introdurre una riga
  di classifica dedicata.
- Nel cubit: campi nuovi e il ramo che oggi esce subito; disdetta in `close()`.
- Nella pagina: il cancello di modalità, il riquadro di formazione che diventa
  un'alternativa al calendario, e la riga di classifica — che oggi passa **un
  solo punteggio** a `RankRow` e non ha colonne per punti-partita e giocate.

---

## 6 · Riepilogo

| # | Capacità | Aggancio nel client | Il lavoro vero |
|---|---|---|---|
| 1 | Elenco inviti attivi | **nessuno** | lettura nuova + `LeagueInvite` da 2 campi a riga completa + lista nello stato |
| 2 | Revoca di inviti precedenti | **completo** (`revokeLeagueInvite`) | **niente lato servizio**: serve solo la 1 |
| 3 | Rinomina | nessuno, ma validazione ed errore già pronti | il nome è in tre posti: va riscritto per ogni membro nella stessa transazione |
| 4 | Scioglimento | tutta la LETTURA già fatta e irraggiungibile | l'innesco, la decisione di prodotto, e il ventaglio su 50 membri dentro 20 s |
| 5 | Scontri diretti | solo dichiarazioni mai assegnate | modelli, letture, classifica W/D/L, calendario: la più grande |

**Ordine consigliato, per lavoro/resa:** 1+2 insieme (la 2 è gratis dopo la 1),
poi la 4 (il lato lettura è già scritto), poi la 3, infine la 5.

**Da rileggere prima di implementare qualsiasi di queste:** **V1** (il
dispatcher torna una `Map`), **V2** (senza chiave di idempotenza il doppio
tocco lo ferma il client), **V3** (il fake rompe la compilazione, di proposito)
e **V4** (i `fromWire` ripiegano invece di fallire).
