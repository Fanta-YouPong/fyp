# Leghe private — le decisioni di prodotto ancora aperte

**Aggiornato:** 2026-08-25 · **Branch:** `auto/fyp-leagues-integration`
**Backend di riferimento:** gestfyp `auto/private-leagues-backend` a `7c763f6`

Con `listLeagueInvites` e `renameLeague` il client copre tutto ciò che il
backend offre. Restano quattro cose che **nessuno dei due repository può
decidere da solo**, perché non sono buchi di implementazione: sono scelte di
prodotto che, una volta prese, si disfano male.

**Questo documento non ne prende nessuna.** Per ognuna registra cosa succede
*oggi* — verificato leggendo il codice, non a memoria — cosa va deciso, e cosa
costerebbe da una parte e dall'altra.

> **Nessun comportamento è stato nascosto per far sembrare il prodotto
> completo.** In particolare gli scontri diretti restano visibili e dicono
> apertamente a che punto sono: non sono stati disattivati né mascherati.

---

## Indice

| # | Decisione | Chi è bloccato oggi |
|---|---|---|
| A | Calendario e accoppiamenti degli scontri diretti | ogni lega creata in modalità H2H |
| B | Sorte della lega quando il fondatore cancella l'account | la lega e tutti i suoi membri |
| C | Trasferimento della proprietà / promozione ad amministratore | il ruolo `admin`, che non esiste in pratica |
| D | Scioglimento volontario della lega | il fondatore, che non ha nessuna uscita |

B, C e D sono **la stessa domanda vista da tre lati**: *chi comanda una lega, e
cosa succede quando non c'è più.* Deciderne una sola lascia le altre due
incoerenti — vedi §E.

---

## A · Calendario e accoppiamenti degli scontri diretti

`H2H_SCHEDULING_DECISION_REQUIRED`

### Cosa succede oggi

Una lega a scontri diretti si può creare, e si riempie normalmente. Poi si
ferma, e **non riparte mai**:

- `LeagueStatus` nasce `forming` e **nessuna operazione la fa transitare**. Non
  esiste callable che scriva `status`, se non la console amministrativa.
- Di conseguenza `headToHeadInFormazione` (`mode == headToHead && status ==
  forming`) **non può diventare falso**. Non è uno stato transitorio: è lo
  stato terminale dell'intera modalità.
- Il client esce subito dal caricamento della classifica quando la modalità è
  `headToHead`, e la sezione «Classifica» non viene disegnata. È **coerente**,
  non un difetto: i risultati non esistono, e una tabella vuota sarebbe una
  bugia più costosa del silenzio.
- `LeagueStanding.matchPoints` e `LeagueStanding.played` sono dichiarati, sono
  nel costruttore e in `props`, e **non sono mai scritti da nessuna parte**, né
  in `lib/` né in `test/`.
- `HeadToHeadPoints` (3/1/0) compare **solo come testo descrittivo** in due
  schermate.

Quello che l'utente legge è il riquadro di formazione: quanti membri mancano,
perché il numero deve essere pari (`LeagueRules.headToHeadAvviabile`: ≥ 4 e
pari), e che il calendario delle sfide arriverà con una versione successiva.

**È tutto ciò che si può onestamente dire, ed è detto.** Una lega H2H con 4, 6
o 50 membri resta lì: nessun errore, nessuna promessa mantenuta.

### Cosa va deciso

Non «come si mostra un calendario», ma **le regole della competizione**:

1. **Quando parte.** Al raggiungimento del numero minimo pari, a una data di
   calendario, o su comando del fondatore? Oggi non esiste nessun innesco.
2. **Chi incontra chi.** Girone all'italiana, andata e ritorno, accoppiamento
   per giornata? Con quale ordine, e ricalcolato o fissato all'avvio?
3. **Cosa succede a chi entra o esce a competizione avviata.** La rimozione dei
   membri è già chiusa dopo l'avvio (`REMOVAL_UNDEFINED_AFTER_START`) proprio
   perché la risposta non c'è.
4. **Numero dispari.** Riposo a turno, blocco, o ingresso obbligatorio di un
   membro in più? Oggi il requisito di parità è un muro senza scappatoia.
5. **Come si mappa il punteggio di giornata sull'esito** di una sfida, dato che
   il punteggio fantasy è uno solo ed è già pubblicato.

### Impatto

**Backend.** È la parte grossa: generazione del calendario, persistenza delle
partite, calcolo dell'esito a ogni pubblicazione di giornata, e una classifica
con vittorie/pareggi/sconfitte che **non è quella che esiste oggi**.

**Client.** Cinque punti, tutti già mappati in
[CLIENT_BACKEND_INTEGRATION.md §5](CLIENT_BACKEND_INTEGRATION.md):

- una lettura delle partite **e** un fratello di `puntiStream`;
- `classificaDaPunti` accetta `Map<String, double>` con dense ranking e **non
  sa esprimere W/D/L**: non va piegata a farlo;
- `matchPoints`/`played` da popolare, o una riga di classifica dedicata;
- nel cubit, il ramo che oggi esce subito, più la disdetta in `close()`;
- nella pagina, il cancello di modalità e una `RankRow` che oggi riceve **un
  solo punteggio** e non ha colonne per punti-partita e giocate.

⚠️ **`lib/future_features/leagues/` non è un punto di partenza.**
`HeadToHeadMatch` non ha nessuna factory `fromFirestore`/`fromCallable` — così
com'è non può leggere nessun payload — e `league.dart` dichiara una **seconda
classe `League`** incompatibile con quella di `lib/core/models/`. Inoltre
`league_contract.dart` contraddice il codice vivo in due punti (dice
`initialMemberLimit = 20`, il vero è 50; indica la proiezione per utente come
`users/{uid}/leagueMemberships/{leagueId}`, mentre il percorso letto davvero è
`users/{uid}/leagues/{leagueId}`).

---

## B · Sorte della lega quando il fondatore cancella l'account

### Cosa succede oggi

**La pulizia dei dati personali è completa e corretta**, e non è questo il
problema. `cleanupUserData` (trigger `auth.user().onDelete`, con
`failurePolicy: true`) chiama `pulisciLeghe` **prima** di cancellare
`users/{uid}`, perché le leghe si ricavano dagli specchi che vivono in quel
sottoalbero. Per ogni lega:

- cancella `leagues/{leagueId}/members/{uid}` — **anche se è il proprietario**;
- cancella lo specchio `users/{uid}/leagues/{leagueId}`;
- aggiorna `memberCount` e rifà il fan-out su tutti gli specchi rimasti;
- **revoca** (non cancella) gli inviti creati da quell'account, così chi apre il
  link legge `INVITE_REVOKED` e non `INVITE_INVALID`.

La scelta di non passare da `rimuoviMembro` è deliberata e giusta:
`valutaRimozione` vieta di togliere il proprietario, ma qui la scelta non c'è —
l'account è cancellato e i dati personali devono sparire comunque. Il backend
**non decide** cosa ne sia della lega: la segnala come
`integrita.senzaProprietario` nel dettaglio amministrativo e nel log.

### Il risultato: una lega viva, e senza nessuno che la comandi

Verificato sul client. In una lega rimasta senza `owner`:

| cosa | conseguenza |
|---|---|
| `mioRuolo` | `firstWhere(..., orElse: member)` ⇒ **nessuno** è owner o admin |
| `possoAmministrare` | `false` **per tutti** |
| generare o revocare inviti | comando assente per tutti |
| **rinominare** (nuovo) | `puoRinominare` è `false` per tutti |
| stemma della lega | non più modificabile né rimovibile |
| rimuovere membri | comando assente per tutti |
| «Fondata da …» | la riga sparisce (`firstOrNull` sugli owner ⇒ `null`) |
| «Esci dalla lega» | **visibile a tutti**, perché nessuno è più owner |

La lega continua a esistere, la classifica continua ad aggiornarsi, e i membri
possono solo uscire a uno a uno. **Nessuna operazione può più farla tornare
amministrabile**, perché ogni mutazione parte da un utente autenticato con un
ruolo che in quella lega non ha più nessuno.

Non c'è nessun errore visibile: dal telefono, la lega sembra funzionare finché
non si cerca di invitare qualcuno.

### Cosa va deciso

Una fra: **trasferimento automatico** della proprietà (a chi? il membro più
anziano? con quale avviso?), **archiviazione** della lega, **scioglimento**, o
**stato esplicito «senza fondatore»** che il client sappia raccontare.

### Impatto

**Backend.** Il punto in cui intervenire esiste già ed è isolato:
`staccaDaLega` conosce il ruolo di chi esce (`esito.ruolo === "owner"`) e
`staccaDaTutteLeLeghe` raccoglie già l'elenco in `senzaProprietario`. La
mutazione va scritta lì dentro, nella stessa transazione.

**Client.** Dipende dalla scelta, e **due opzioni su quattro costano zero**:

- **archiviazione** (`status → 'archived'`): tutto il lato lettura è **già
  scritto** — pastiglia «Archiviata», testo che sostituisce il comando
  d'invito, `accettaIngressi == false`, `LEAGUE_UNAVAILABLE` lato invito. Zero
  stato nuovo.
- **scioglimento duro**: `LeagueDetailUnavailable` copre già sia lo stream che
  torna `null` sia quello che va in errore, e la riga sparisce da
  `myLeaguesStream`. Zero stato nuovo.
- **trasferimento**: zero lavoro di lettura — cambia solo il `role` in una
  membership, che il client già osserva in tempo reale.
- **stato nuovo** (`'ownerless'` o simile): ⚠️ **il più caro, e non è ovvio.**
  Vedi il vincolo V4 qui sotto.

> ⚠️ **V4 — i `fromWire` ripiegano, non falliscono.** Un `status` sconosciuto
> diventa `forming`, un `role` sconosciuto diventa `member`. Un valore nuovo su
> uno di questi campi **non è retrocompatibile**: i client già installati
> mostrerebbero «In formazione» su una lega sciolta, **in silenzio**. O si
> accompagna a una versione minima del client, o il valore nuovo va messo in un
> campo nuovo che i vecchi client ignorano. `'archived'` invece lo capiscono
> già tutti.

---

## C · Trasferimento della proprietà e promozione ad amministratore

### Cosa succede oggi

**Il ruolo `admin` è dichiarato ovunque e non è raggiungibile da nessuna
parte.** Verificato su entrambi i repository:

- Il client ha `LeagueRole.admin`, con etichetta «Amministratore», e
  `puoAmministrare` lo tratta come l'owner.
- Il backend lo accetta: `puoAmministrareLega` autorizza `owner` **e** `admin`,
  ed è il controllo usato da `createLeagueInvite`, `revokeLeagueInvite`,
  `listLeagueInvites`, `renameLeague`, `setLeagueLogo`, `removeLeagueMember`.
- **Ma `role` viene scritto in due soli punti**, e non lo scrive mai:
  `costruisciMembership` con `"owner"` alla creazione della lega, e con
  `"member"` a ogni ingresso. Nessuna callable lo modifica. (`setRole` in
  `index.js` è il ruolo **di sistema** degli operatori della console gestfyp:
  un'altra cosa.)

Quindi: ogni lega ha **esattamente un** amministratore, il fondatore, per tutta
la sua vita. Se quel fondatore smette di giocare, la lega non ha più nessuno
che possa invitare — e §B è il caso estremo dello stesso problema.

L'etichetta «Amministratore» esiste nel client e nessun utente può vederla.

### Cosa va deciso

1. **Serve la promozione ad admin?** Se sì: chi promuove, quanti admin al
   massimo, e un admin può promuovere altri admin o rimuovere il fondatore?
2. **Serve il trasferimento della proprietà?** È la risposta più diretta a §B,
   ma va deciso se è un gesto volontario del fondatore, un automatismo, o
   entrambi.
3. **Un admin può rinominare la lega e cambiarne lo stemma?** Oggi il backend
   **direbbe di sì** — `puoAmministrareLega` non distingue — e nessuno se n'è
   accorto perché il caso non si può produrre.

### Impatto

**Backend.** Una callable nuova che scriva `members/{uid}.role` in
transazione, con `fanoutSpecchi` (il ruolo è denormalizzato anche negli
specchi). Le autorizzazioni ci sono già: `puoAmministrareLega` non va toccata.

**Client.** Sorprendentemente poco: `LeagueRole.admin`, `puoAmministrare`,
l'etichetta e tutti i comandi condizionati **esistono già e funzionano**.
Servono il comando nel `_MenuMembro` e il metodo nel servizio/cubit. È la
capacità con il rapporto lavoro/resa migliore delle quattro — ma **è anche
quella che non si può decidere in isolamento** (§E).

---

## D · Scioglimento volontario della lega

### Cosa succede oggi

**Non esiste nessun innesco, e il fondatore non ha nessuna uscita.**

- `leaveLeague` rifiuta l'owner con `OWNER_CANNOT_LEAVE`, e il client **nasconde
  il pulsante «Esci»** a chi è owner.
- In quel punto della pagina un fondatore **oggi non vede niente**: è lo spazio
  vuoto che un comando di scioglimento riempirebbe.
- `LeagueStatus.archived` **non è producibile** da nessuna callable utente.
- Quindi tutto il lato lettura dello scioglimento — pastiglia «Archiviata», il
  testo che sostituisce il comando d'invito, `LeagueDetailUnavailable`,
  `InviteViewerState.leagueUnavailable`, il codice `LEAGUE_UNAVAILABLE`, la
  schermata «Lega non disponibile», `STATUS_TRANSITION_INVALID` — **è già
  scritto, già tradotto, e raggiungibile solo dai test.**

Un fondatore che vuole liberarsi di una lega ha una sola strada: cancellare il
proprio account. Cioè §B.

### Cosa va deciso

Se lo scioglimento esiste; se è **archiviazione morbida** (la lega resta
leggibile, non accetta più ingressi, la classifica resta consultabile) o
**cancellazione dura**; se serve conferma dei membri; e se una lega a
competizione avviata si possa sciogliere.

### Impatto

**Client: quasi nullo in lettura.** Entrambe le forme funzionano già:

| forma | cosa si accende | stato nuovo nel client |
|---|---|---|
| `status → 'archived'` | pastiglia, testo, `accettaIngressi == false`, lato invito | **nessuno** |
| cancellazione dura / revoca permessi | `LeagueDetailUnavailable`, riga via da `myLeaguesStream` | **nessuno** |

Serve solo l'innesco: un comando nel dettaglio, con conferma distruttiva.

**Backend, due vincoli concreti:**

1. **Nessuna chiave di idempotenza** (V2): uno scioglimento non crea niente,
   quindi non porta `clientRequestId` e **il doppio tocco lo deve fermare il
   client**, con lo stesso schema di `_uscitaInCorso`.
2. ⏱️ **Deve stare dentro i 20 secondi.** Sciogliere una lega piena significa
   toccare fino a **50 specchi** `users/{uid}/leagues`. Oltre il timeout il
   client dice «Server non raggiungibile» **mentre il server sta ancora
   lavorando** — il messaggio peggiore possibile, perché invita a riprovare
   un'operazione in corso. Se il ventaglio non ci sta, va spezzato o reso
   asincrono con uno stato osservabile.

---

## E · Perché B, C e D vanno decise INSIEME

Sono tre facce di una domanda sola: **chi comanda una lega, e cosa succede
quando non c'è più.** Prenderne una senza le altre lascia buchi visibili:

- **Solo C (trasferimento/promozione)** — risolve §B *se* qualcuno pensa a
  promuovere qualcun altro **prima** di sparire. Nessuno lo farà: chi cancella
  l'account non passa dal dettaglio della lega. Serve comunque un automatismo.
- **Solo D (scioglimento)** — dà un'uscita al fondatore presente, ma non dice
  niente su quello già sparito. Le leghe orfane restano orfane.
- **Solo B (automatismo alla cancellazione)** — chiude il caso peggiore, ma
  lascia un fondatore vivo senza nessun modo di chiudere una lega morta, e il
  ruolo `admin` continua a esistere senza poter esistere.

**La combinazione minima coerente** — e resta una constatazione, non una
proposta approvata — è: *un modo di avere più di un amministratore* (C) **+**
*una regola per la lega rimasta senza* (B). D diventa allora facoltativa,
perché una lega con un amministratore vivo ha già chi la può gestire.

---

## F · Cosa è stato fatto e cosa no, in questa integrazione

**Fatto** — perché il backend l'ha reso possibile:

- elenco degli inviti attivi (`listLeagueInvites`) e revoca di inviti
  precedenti, anche creati da un altro dispositivo o da un altro
  amministratore;
- rinomina della lega (`renameLeague`);
- verifica che il profilo propagato da `onUserProfileLeagueSync` arrivi alla UI
  senza nessun aggiramento client;
- verifica che il client non duplichi la pulizia dell'account.

**Non fatto, di proposito:** A, B, C, D. Nessuna delle quattro è stata
implementata «provvisoriamente», e **nessuna è stata nascosta**. In
particolare:

- gli scontri diretti **restano selezionabili** alla creazione della lega e la
  loro schermata dice a che punto sono. Disattivarli sarebbe stato prendere la
  decisione A al contrario, e in silenzio;
- il comando di rinomina **non compare** su una lega senza fondatore, ma è la
  conseguenza di una regola già esistente (`possoAmministrare`), non una scelta
  nuova presa qui.

---

## Riferimenti

- [CLIENT_BACKEND_INTEGRATION.md](CLIENT_BACKEND_INTEGRATION.md) — mappa
  file-per-file del client per le capacità mancanti, e i vincoli V1–V4.
- [FINAL_INTEGRATION_REPORT.md](FINAL_INTEGRATION_REPORT.md) — cosa è stato
  integrato e provato in questo ciclo.
- gestfyp `functions/league_account_cleanup.js` — §B, con il commento che
  spiega perché la decisione è stata lasciata aperta.
- gestfyp `functions/leagues.js` — `puoAmministrareLega`,
  `costruisciMembership`, `fanoutSpecchi`.
