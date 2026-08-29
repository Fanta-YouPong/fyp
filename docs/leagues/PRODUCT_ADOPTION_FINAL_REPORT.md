# Leghe private — adozione delle decisioni di prodotto nel client

Rapporto finale del branch `auto/fyp-leagues-product-adoption`, basato su
`origin/auto/fyp-leagues-integration`.

Il backend di `gestfyp` ha **chiuso le quattro decisioni di prodotto** che
erano rinviate, le ha implementate, testate e deployate su
`fanta-youpong-beta` (branch `auto/private-leagues-product-decisions`, HEAD
`2f7e8b1`). Questo lavoro le adotta nel client Flutter. **Il backend non è
stato modificato e non è stato fatto nessun deploy.**

---

## A. Contratto adottato

Fonte di verità: `gestfyp/docs/leghe-private-contratto-client.md` (letto per
intero) e `gestfyp/docs/leghe-private-decisioni-aperte.md`, che ora riporta le
quattro voci come **CHIUSE**. Nessun payload è stato dedotto dai rapporti
sintetici: dove il contratto dà il dettaglio, vale il dettaglio.

### Callable nuove

| Callable | Richiesta | Risposta | Owner-only |
| --- | --- | --- | --- |
| `transferLeagueOwnership` | `{leagueId, uid, clientRequestId}` | `{ok, leagueId, precedenteProprietario, nuovoProprietario, idempotente}` | sì |
| `dissolveLeague` | `{leagueId}` | `{ok, leagueId, status, memberCount, postiLiberati, giaSciolta, invitiRevocati}` | sì |

Regione `us-east1`, come tutte le altre
(`lib/core/constants/backend.dart`).

### Callable modificate

- **`joinLeague`** — aggiunge `JOIN_CLOSED_AFTER_START`.
- **`resolveLeagueInvite`** — su una lega avviata `viewerState` vale
  `leagueUnavailable`; il vocabolario resta chiuso.
- **`leaveLeague` / `removeLeagueMember`** — aggiungono `LEAGUE_DISSOLVED`.

### Codici d'errore nuovi

`JOIN_CLOSED_AFTER_START`, `TRANSFER_TO_SELF`, `LEAGUE_DISSOLVED` — tutti e
tre tradotti in `lib/core/models/league_errors.dart`, tutti e tre in
`kLeagueErrorCodesNoti`, nessuno lasciato cadere sul messaggio generico.

### Modello persistito

`League` guadagna `competitionStartedAt`, `dissolvedAt`, `dissolvedBy`
(`lib/core/models/league_model.dart`), con i derivati `competizioneAvviata`,
`sciolta`, `archiviataDallaConsole`, `accettaIngressi`.

### Modello head-to-head — `lib/core/models/league_h2h.dart` (nuovo)

| Documento | Classe |
| --- | --- |
| `leagues/{id}/h2h/calendario` | `H2HCalendario` (+ `H2HTurno`, `H2HIncontro`) |
| `leagues/{id}/h2hGiornate/{gid}` | `H2HGiornata` (+ `H2HRisultato`, `H2HEsito`) |
| `leagues/{id}/h2h/classifica` | `H2HClassifica` (+ `H2HVoceClassifica`) |

Più `proiettaProssimoTurno()`, che è **l'unica aritmetica del client** e
prende gli incontri dal calendario congelato invece di riprodurli.

### `NOME_MAX`

`LeagueRules.nomeMaxCaratteri = 40`, dichiarato specchio di `NOME_MAX`.

### Nomi esatti, nessun adapter

I campi sono letti con le chiavi del server, in italiano dove il server le
scrive in italiano (`membri`, `turni`, `incontri`, `casa`, `trasferta`,
`risultati`, `esito`, `puntiH2HCasa`, `giornateCalcolate`, `voci`,
`precedenteProprietario`, `postiLiberati`, `giaSciolta`, `invitiRevocati`).
Nessuna rinomina, nessuna traduzione, nessun livello di adattamento.

---

## B. Lunghezza del nome: 30 → 40

`FINAL_INTEGRATION_REPORT.md` registrava la divergenza, misurata contro la
beta: il server accettava 40, il client si fermava a 30. **Non era un difetto
di sicurezza** — la direzione era quella innocua — ma erano due regolamenti, e
le conseguenze erano reali: un nome fra 31 e 40 caratteri era legittimo per il
backend e l'utente non poteva darlo; una lega rinominata dalla console poteva
avere un nome che la finestra di rinomina non riusciva a rimandare indietro
senza accorciarlo.

Allineati **tutti** i punti, verificati con ricerca mirata
(`grep -rn "nomeMaxCaratteri\|maxLength\|a 30"`):

| Dove | Prima | Ora |
| --- | --- | --- |
| `LeagueRules.nomeMaxCaratteri` | 30 | **40** |
| `validaNomeLega()` | misurava a 30 | misura a 40, **sul nome normalizzato** |
| Contatore di `create_league_page.dart` | `0/30` | `0/40` |
| Contatore della finestra di rinomina | `n/30` | `n/40` |
| Messaggio di `NAME_INVALID` | «da 3 a 30 caratteri» **scritto a mano** | interpola `LeagueRules` |
| `backend_contract_test.dart` | affermava la divergenza | afferma la coincidenza |
| `league_rules_test.dart` | 30 / 31 | 40 / 41, più la normalizzazione |
| `leagues_invites_admin_test.dart` | «trenta passano, trentuno no» | «quaranta passano, quarantuno no» |

**Non è rimasto nessun secondo limite 30.** L'unico `30` sopravvissuto in
`lib/` riguarda il tetto di Firestore su `whereIn`, che non c'entra.

**La validazione ora normalizza prima di misurare**, come il server: spazi ai
bordi tolti, spazi interni collassati (`normalizzaNomeLega`). Misurare il
grezzo avrebbe rifiutato un nome che il server accetta, per due spazi che il
server toglie da sé.

**Scostamento residuo, minimo e dichiarato:** `maxLength: 40` sul `TextField`
conta i caratteri GREZZI. Un nome di 41 caratteri grezzi che ne varrebbe 40
dopo il collasso degli spazi (`"a"*20 + "  " + "b"*19`) viene fermato dal
contatore. È il prezzo di avere un contatore vivo mentre si digita; la
direzione resta quella innocua e il caso richiede uno spazio doppio esattamente
al confine.

**Provato sul dispositivo**: contatore `40/40` sulla finestra di rinomina con
un nome di 40 caratteri, salvato e accettato dalla beta; `0/40` sulla pagina di
creazione.

---

## C. Trasferimento della proprietà

UI owner-only in fondo al dettaglio, nella sezione **«Gestione della lega»**.

- **Selezione del membro**: elenco a scelta singola dei membri diversi dal
  proprietario e da chi guarda — cedere a se stessi è `TRANSFER_TO_SELF`, e
  offrirlo vorrebbe dire proporre un gesto che può solo fallire.
- **Conferma forte che NOMINA la persona**: «Passare la lega a X?», con le
  conseguenze per entrambi. «Trasferisci» da solo non dice a chi.
- **Caricamento e doppio tocco**: `trasferimentoInCorso` spegne il comando; il
  secondo tocco non parte. Due dialoghi che partissero insieme manderebbero due
  DESTINATARI diversi, e l'idempotenza del server non li distingue — sono due
  operazioni, non due tentativi della stessa.
- **`clientRequestId`**: si RIUSA sui guasti di rete (così un «Riprova» ritrova
  il trasferimento già avvenuto con `idempotente: true` invece di prendere
  `NOT_AUTHORIZED` da un server che non ci riconosce più come proprietari) e si
  RIGENERA dopo un rifiuto di merito, che è un'altra operazione e con la
  stessa chiave varrebbe `REQUEST_ID_INVALID`.
- **Errori mappati**: l'errore vive nel dialogo, accanto all'elenco fra cui
  scegliere, non nella SnackBar della pagina sotto.
- **Successo guidato dallo stream**: dopo la conferma **non si scrive nessun
  ruolo nello stato**. Il ruolo nuovo — mio e suo — arriva dallo stream dei
  membri, che è la sola fonte da cui questa pagina lo ha mai preso.
- **Non si naviga via**: chi cede la lega resta dentro come `member`, e la
  pagina che sta guardando è ancora sua da guardare.

**Nessun ruolo admin introdotto.** `admin` resta nel vocabolario e assegnato da
nessuno; il trasferimento è un'operazione a sé, non una promozione seguita da
una retrocessione. C'è un test che prova che un `admin` di lega NON vede questi
due comandi, anche se `possoAmministrare` è vero per lui.

**Provato sul dispositivo, end-to-end**: h1 cede a h2 e la pagina si aggiorna
**senza restart** — «Fondata da FYP-CLI-E2E-H2», la medaglia del fondatore si
sposta nell'elenco membri, la sezione «Invita» sparisce, «Gestione della lega»
sparisce, e compare **«Esci dalla lega»**.

---

## D. Scioglimento

UI owner-only, accanto al trasferimento, nei token semantici distruttivi del
tema (`colorScheme.error`).

**La conferma elenca CINQUE conseguenze**, e non è un `showConfirmDialog` con
una frase più lunga: solo «la lega sparisce» è intuibile, mentre gli inviti
revocati, il posto che torna libero, lo storico che resta e l'irreversibilità
sono quattro fatti che nessuno indovina e che si scoprirebbero dopo.

Copy verificato sul dispositivo:

> **Sciogliere la lega?**
> Stai per chiudere «Amici del ping pong» per tutti i suoi 3 membri.
> • La lega sparisce da «Le mie leghe» di tutti i membri.
> • Tutti i codici d'invito attivi vengono revocati.
> • Nessuno può più entrare, e chi c'è dentro non la ritrova.
> • Il posto torna libero: potrai crearne un'altra al suo posto.
> • Lo storico resta conservato, ma non è più consultabile dall'app.
> ⚠ **Non si torna indietro: una lega sciolta non si ripristina.**

Dopo il successo:

- si esce dal dettaglio e si va a `/leghe`, con la stessa destinazione e lo
  stesso verbo dell'uscita riuscita;
- **tutti gli stream si chiudono** (`_chiudiStream()`), perché lo specchio
  viene cancellato nella stessa transazione e una schermata lasciata in ascolto
  racconterebbe come guasto un'operazione perfettamente riuscita: **nessun
  rumore da permessi negati**;
- la lega **non compare più** fra le attive e **lo slot è liberato subito**.

**Idempotenza dal contratto**: `giaSciolta: true` con `postiLiberati: 0` non è
un errore — per chi ha premuto significa la stessa cosa, la lega è chiusa — e
si va via lo stesso. **Nessun hard delete lato client**, in nessun punto.

**Non su una lega archiviata dalla console**: quella è una sospensione
dichiarata reversibile, e scioglierla renderebbe definitivo ciò che un
moderatore aveva scelto di poter disfare (`LEAGUE_UNAVAILABLE`). Il comando non
compare.

**Provato sul dispositivo**: sciolta la lega head-to-head avviata, il client è
tornato all'elenco, la lega è sparita e il contatore è passato da **«2 di 5
leghe usate»** a **«1 di 5 leghe usate»**.

---

## E. Successione alla cancellazione dell'account

**Il client NON duplica la regola.** L'erede lo sceglie il backend nella stessa
transazione che rimuove il vecchio proprietario (`joinedAt` crescente, a parità
uid crescente; nessun superstite ⇒ scioglimento). Il client la subisce.

Verificato:

- `mioRuolo`, `possoAmministrare`, `sonoProprietario`, `puoTrasferire` e
  `puoSciogliere` sono **getter derivati dai membri correnti**: non esiste
  nessun flag che li congeli all'apertura della pagina;
- **nessun caching locale del vecchio proprietario**: c'è un test che retrocede
  e ripromuove lo stesso uid via stream e verifica che il ruolo segua in
  entrambe le direzioni;
- chi eredita riceve anche l'elenco degli inviti senza riaprire la pagina: il
  gate `_invitiRichiesti` si arma solo quando la richiesta parte davvero,
  quindi chi diventa amministratore DOPO l'apertura li ottiene comunque (test
  dedicato);
- E2E sulla beta: `o1` cancella l'account con `o2` in lega ⇒ `o2` diventa
  `owner` nella membership **e nello specchio** `users/{uid}/leagues/{id}`, che
  è la sorgente di «Le mie leghe»; `s1` cancella l'account da solo ⇒ la sua
  lega risulta **sciolta**, non orfana.

---

## F. Calendario head-to-head

`lib/features/leagues/widgets/h2h_board.dart` (nuovo). **Nessuno di questi
widget calcola un accoppiamento, un esito o un punto.**

### Scontro corrente / prossimo — `H2HScontroCard`

Fantagiornata, avversario, i due punteggi, l'esito (V/N/P con la parola e non
solo il colore) e i punti H2H guadagnati come li ha assegnati il server
(«Vittoria · +3»). Il prossimo scontro nomina l'avversario e **non nomina la
giornata**: quale sarà la prossima fantagiornata lo decide la pipeline, non il
calendario della lega, e una data annunciata e poi disattesa è peggio di
nessuna data.

`casaSenzaPunteggio` / `trasfertaSenzaPunteggio` sono riportati a parole:
«zero punti» e «nessun punteggio» sono cose diverse, ed è l'unica informazione
con cui si risponde a chi contesta una sconfitta senza aver visto una partita.

### Calendario — `H2HCalendarioLista`

Turno proiettato in cima, dichiarato «Da giocare» e senza punteggi; poi le
giornate dalla più recente, ciascuna con «Giornata N · Turno t di R», il ciclo
solo dal secondo in poi, le coppie e i punteggi. Il vincitore in grassetto, le
proprie righe evidenziate.

### Proiezione — e questo è il punto

`proiettaProssimoTurno()` applica **l'aritmetica scritta nel contratto**:

```
indice = giornateCalcolate + 1
turno  = ((indice - 1) mod turniPerCiclo) + 1
ciclo  = ((indice - 1) div turniPerCiclo) + 1
```

e poi **prende gli incontri dal calendario congelato**. Nessun accoppiamento
nasce nel client. Provato contro i dati veri della beta: con quattro giornate
calcolate la proiezione dà turno 2 del ciclo 2, e gli incontri sono
esattamente `calendario.turni[turno == 2].incontri`.

**Il secondo ciclo rigioca gli stessi accoppiamenti con gli stessi LATI** — non
è un girone di ritorno, perché casa e trasferta non significano niente. Provato
sulla beta e sul dispositivo: giornata 9104 = turno 1 del ciclo 2, con le
stesse coppie della giornata 9101.

---

## G. Classifica head-to-head

`H2HClassificaTabella`, sul componente condiviso `RankRow`.

Campi mostrati, **solo quelli che il contratto manda**: `rank`, nome (risolto
dalla membership), `punti` H2H, `giocate`, `vittorie`, `pareggi`, `sconfitte`.
Nessuna statistica inventata; `fantasyFatti` e `fantasySubiti` sono nel modello
e non ordinano.

**Il rank è quello del server, ed è DENSE.** Due voci con lo stesso numero sono
pari merito, e la riga lo dice a parole — due «2°» di fila si leggono come un
refuso. In fondo alla sezione: «A pari punti si condivide la posizione: non c'è
un criterio di spareggio.»

**Il client NON riordina.** L'ordine di stampa è quello del server (`uid`
crescente) ed è una chiave tecnica stabile, non una graduatoria. C'è un test
che lo prova con un payload in cui riordinare per punti fantasy fatti darebbe
un ordine diverso — ed è la cosa più ovvia da fare, e sarebbe un tie-break
sportivo inventato.

**Nessun nome nei documenti della competizione.** I nomi si risolvono da
`leagues/{id}/members` via `nomePerUid()`; un uid senza membership **resta un
uid**, che dopo una cancellazione dell'account è esattamente ciò che deve
comparire — e non «Utente eliminato», che sarebbe un'affermazione che il client
non può fare.

---

## H. Blocco dell'ingresso dopo l'avvio

Due metà, diverse, entrambe presenti:

1. **Prevenzione**, quando lo stato lo rende già noto: `League.accettaIngressi`
   comprende ora `competitionStartedAt`, quindi il comando «invita» sparisce
   dal dettaglio e il pulsante «Entra nella lega» non si accende sull'anteprima
   (il server risponde `viewerState: leagueUnavailable`).
2. **Il rifiuto del server resta l'autorità**: fra l'anteprima e il tocco
   possono passare minuti, ed è esattamente l'intervallo in cui una lega si
   avvia da sola alla pubblicazione di una fantagiornata.
   `JOIN_CLOSED_AFTER_START` è tradotto e la pagina d'invito mostra **il motivo
   del server** al posto della frase generica.

Copy nel dettaglio, al posto della sezione «Invita»:

> La competizione di questa lega è già iniziata: il calendario è congelato sui
> membri di quel momento e non si entra più. Un codice generato adesso non
> farebbe entrare nessuno.

**Prima erano due motivi, non tre**: «piena» e «archiviata». Una lega avviata
cadeva sulla seconda, e leggeva «archiviata» una lega perfettamente viva che
sta giocando.

**Le leghe `points` non sono toccate.** Il controllo del server è su
`competitionStartedAt`, che quelle non valorizzano mai. C'è un test che lo
afferma su entrambi i lati (`puoInvitare` resta vero, `accettaIngressi` resta
vero, `puoRimuovereMembri` resta vero) e l'E2E lo conferma sulla beta.

---

## I. Stato archiviato / sciolto

Adottato il modello reale: **un solo `status: archived`, due origini distinte
da `dissolvedAt`.**

| | Archiviazione console | Scioglimento |
| --- | --- | --- |
| `League.sciolta` | `false` | `true` |
| `League.archiviataDallaConsole` | `true` | `false` |
| In «Le mie leghe» | **compare**, con la pastiglia «Archiviata» | **non compare** (lo specchio non esiste) |
| Rinomina / cessione / scioglimento | negati | negati |
| Ingressi | negati | negati |

**Il client non filtra niente, e non deve**: lo scioglimento cancella lo
specchio nella stessa transazione, ed è ciò che libera il posto nel limite di
cinque. Filtrare lato client avrebbe voluto dire tenere il posto occupato e
nasconderlo.

**Nessuna sezione «Archivio» inventata.** Il contratto conserva lo storico ma
non offre nessuna superficie per leggerlo, e il design non ne prevede una: il
modello è supportato correttamente e non è stata aggiunta architettura
dell'informazione che nessuno ha chiesto. Il dialogo di scioglimento lo dice
esplicitamente — «Lo storico resta conservato, ma non è più consultabile
dall'app» — invece di lasciar credere che la lega si possa ritrovare.

---

## J. Inviti

Preservati per intero: generazione, elenco degli attivi con token, revoca,
copia e condivisione del **codice** (nessun link che trasporti il token).

- **Dopo lo scioglimento**: il server revoca tutti gli inviti attivi
  (`invitiRevocati: 2` nell'E2E, verificato anche leggendo `leagueInvites`), e
  chi apre il link riceve `INVITE_REVOKED` — che è la verità, mentre
  `INVITE_INVALID` somiglierebbe a un link scritto male.
- **Dopo il trasferimento**: solo il nuovo proprietario ha le azioni
  owner-only. Verificato sulla beta (`createLeagueInvite` del vecchio
  proprietario ⇒ `NOT_AUTHORIZED`; del nuovo ⇒ riuscita) e sul dispositivo (la
  sezione «Invita» sparisce dalla schermata di chi ha ceduto).

---

## K. UI / design

Il redesign adottato è stato mantenuto: `design/current` più i componenti
condivisi già implementati.

- **Nessuna isola visuale legacy.** I due file nuovi
  (`league_h2h.dart`, `h2h_board.dart`) hanno **zero** riferimenti
  `AppColors.`: i colori vengono da `Theme.of(context).colorScheme`, il testo
  da `textTheme`, i numeri primari da `AppNumeric` (Archivo, cifre tabulari) e
  le etichette tecniche da `AppTypography.technical`.
- **Token semantici per le azioni distruttive**: `colorScheme.error` /
  `onError` / `errorContainer`. Vittoria e sconfitta usano i ruoli che lo
  schema ha già — terziario ed errore — con i fondi tenui derivati per opacità,
  invece di introdurre tre tinte nuove.
- **48dp**: i due comandi di gestione hanno `minimumSize: Size.fromHeight(
  AppLayout.minTouchTarget)`, con un test che misura l'altezza renderizzata.
- **Manrope** per il testo, **Archivo** per i numeri primari.
- **Formato numerico italiano** ovunque, via `formattaPunti`: sul dispositivo
  si legge `81,5` e `312,5`, mai `81.5`.
- Spaziature da `AppSpacing`, raggi da `AppRadius`, stati vuoto/errore/
  caricamento dai componenti condivisi, errori all'utente sempre via
  `friendlyError()` o il messaggio di `LeagueException`.

---

## L. Test

`flutter test --exclude-tags golden` ⇒ **1063 verdi**.
`flutter test --tags golden` ⇒ **7 verdi**, senza `--update-goldens`.

### File nuovi

| File | Prove | Copre |
| --- | --- | --- |
| `test/leagues/league_h2h_model_test.dart` | 22 | parsing del calendario / giornate / classifica, dense rank, pareggio, secondo ciclo, proiezione, nessun ricalcolo |
| `test/leagues/league_ownership_test.dart` | 25 | chi vede i comandi, cessione, scioglimento, successione, idempotenza |
| `test/leagues/league_ownership_widget_test.dart` | 19 | UI owner-only, dialoghi, navigazione, tabellone, 48dp |
| `test/leagues/league_join_lock_test.dart` | 12 | porta chiusa, leghe `points` non toccate, stato archiviato/sciolto |
| `test/leagues/backend_contract_beta_test.dart` | 17 | payload **catturati dalla beta reale** |

### File aggiornati

`backend_contract_test.dart`, `league_rules_test.dart`,
`leagues_invites_admin_test.dart` (nome 40), `fake_leagues_service.dart` (tre
stream H2H, due mutazioni con i loro cancelli, conteggio degli ascolti).

### Le prove che valgono più delle altre

- **La chiave di idempotenza si riusa dopo un guasto di rete e si rigenera dopo
  un rifiuto di merito**: due comportamenti opposti per due situazioni che si
  somigliano.
- **Il ruolo nuovo arriva dallo stream**: subito dopo la callable il client non
  si è promosso né retrocesso da solo.
- **Il client non riordina la classifica del server**, nemmeno per punti
  fantasy fatti.
- **Gli incontri si cercano per NUMERO di turno, non per posizione nella
  lista**: la posizione combacia solo finché il server scrive in ordine.
- **La lega si avvia MENTRE la pagina è aperta** — non c'è un pulsante «Avvia»,
  e con un `.get()` chi guardava il riquadro «in formazione» ci sarebbe rimasto
  davanti.
- **La classifica della beta manda `uid` per primo e `rank` per ULTIMO**: un
  modello che leggesse per posizione prenderebbe l'uid come rank.
- **Una lega a punti non apre nessuno dei tre listener H2H**: tre letture
  pagate per tre documenti che non esistono.

---

## M. E2E sulla beta

Nuovo: `scripts/e2e-leghe-client-beta.js`. **Non è una seconda copia dell'E2E
di gestfyp.** Quello prova che il backend deployato si comporti come il suo
codice; questo prova che i PAYLOAD che manda `LeaguesService` siano quelli che
le callable accettano, e che le CHIAVI che i modelli Dart leggono esistano
davvero nei documenti che il backend scrive — il difetto più silenzioso di
un'integrazione, perché un campo letto con il nome sbagliato non esplode:
restituisce il default, e la schermata mostra zeri credibili.

**Esito: 93 controlli, 93 verdi.**

### Sicurezza dell'ambiente

- Guardia sul progetto letta dalla chiave di servizio: rifiuta qualunque chiave
  che non sia `fanta-youpong-beta`.
- Account **sintetici** `fyp-cli-e2e-*`, creati e distrutti dallo script.
  `entitlement: {status: "active"}` **solo su di essi**. Nessun account di
  tester reale letto, scritto o abilitato.
- `config/season` fotografato PRIMA (`{"deadlineMinutes": 15}`, **senza**
  `currentSeasonId`) e ripristinato campo per campo: si è toccato solo
  `currentSeasonId`, e `deadlineMinutes` è rimasto quello che era.
- **Guardia H2H**: prima di pubblicare una fantagiornata sintetica si verifica
  che nessuna lega VERA sia ammissibile e non avviata. Il trigger passa in
  rassegna tutte le leghe `headToHead`, e una lega di tester verrebbe congelata
  sul calendario di una giornata numero 9101 — `competitionStartedAt` scritto,
  ingressi chiusi per sempre, nessun annullamento possibile. All'esecuzione la
  beta aveva **zero** leghe: la guardia è passata a vuoto ma resta.
- Fantagiornate sintetiche **senza `dataInizio`**, quindi invisibili
  all'orchestratore che scandisce con `orderBy("dataInizio")`, e con `numero`
  fuori scala (9101–9104).

### Copertura — POINTS

create · rename **40** accettato · rename 41 rifiutato con `NAME_INVALID` ·
normalizzazione degli spazi · inviti e ingresso · `listLeagueInvites` ·
trasferimento rifiutato a un non-proprietario (`NOT_AUTHORIZED`) · a se stessi
(`TRANSFER_TO_SELF`) · a un uid inesistente (`NOT_MEMBER`, **stesso codice** di
un non-membro) · trasferimento riuscito con i quattro campi letti dal modello ·
ritentativo idempotente (`idempotente: true`) · chiave già spesa rifiutata
(`REQUEST_ID_INVALID`) **senza toccare un solo documento** · ruoli
owner/member dopo la cessione · `ownerUid` aggiornato · permessi vecchi e nuovi
· scioglimento owner-only · i sei campi della risposta · `dissolvedAt` e
`dissolvedBy` · specchi cancellati · **posto liberato subito** · inviti revocati
· `giaSciolta` senza secondo decremento · `LEAGUE_DISSOLVED` su uscita e
cessione · storico conservato.

### Copertura — H2H

creazione a quattro · ingresso PRIMA dell'avvio · materializzazione alla prima
fantagiornata pubblicata · `status: active` e `competitionStartedAt` ·
**tutte le chiavi** di calendario, giornata e classifica verificate una per una
· nessun nome nei documenti · 3 per la vittoria e 1+1 per il pareggio ·
dense rank · `JOIN_CLOSED_AFTER_START` · `alreadyMember` per chi è già dentro ·
`viewerState: leagueUnavailable` sull'anteprima · **ripetizione del ciclo** con
gli stessi lati · proiezione del client combaciante con il calendario
congelato · scioglimento a competizione avviata con storico conservato.

### Copertura — cancellazione del proprietario

erede = membro rimasto, con il ruolo `owner` nella membership **e nello
specchio**; proprietario solo ⇒ lega **sciolta**.

### Il primo giro è fallito, e aveva torto la prova

Tredici controlli rossi, tutti a valle di uno. La prova sul riuso della chiave
di idempotenza spendeva l'identificativo con `p3` e lo riusava con `p2`; ma la
chiave del registro è **`uid_clientRequestId`** — il contratto lo scrive — e
due utenti diversi hanno due chiavi diverse. Il server faceva bene a lasciar
passare il secondo: la cessione avveniva davvero, e da lì in poi l'intera
sezione misurava una lega con il proprietario sbagliato, riportandolo come se
fosse un guasto dello scioglimento.

Classificazione: **TEST ENVIRONMENT**. Corretta la prova (stesso utente per
spendere e per riusare) e aggiunte due guardie — che il rifiuto non abbia mosso
un solo documento, e che il proprietario sia quello atteso prima di cominciare
la sezione successiva, così un guasto non può più mascherarsi da guasto
diverso. **Nessuna regressione del backend.**

### Ripristino

Eseguito due volte (dopo l'E2E e dopo la revisione sul dispositivo), e
**verificato rileggendo dal remoto** entrambe le volte:

```
config/season: {"deadlineMinutes":15}     ← identico al prima
leagues totali: 0                          leghe headToHead: 0
users totali: 18  sintetici: []            auth sintetici: []
leagueInvites: 0                           leagueIdempotency: 0
classifiche/generale/entries: 13           sintetiche: 0
fantagiornate: 3                           sintetiche: []
```

---

## N. Evidenza sul dispositivo

| | |
| --- | --- |
| Dispositivo | OnePlus Nord **AC2003**, Android 12 (API 31) |
| Connessione | **ADB wireless**, `192.168.178.104:42477` |
| HEAD alla build | `f4653f54204822dfd8e67f5fe1c2c5072a477842` |
| Comando | `flutter clean` → `flutter build apk --debug --flavor beta --dart-define=FYP_ENV=beta` |
| APK | `build/app/outputs/flutter-apk/app-beta-debug.apk` |
| Timestamp | 2026-08-29 11:39:41 +0200 |
| Dimensione | 168 427 983 byte |
| MD5 | `e4f20502b98741f4df7db1d71a6f9cc8` |

`flutter clean` è stato eseguito prima della build, per la cache issue nota.

**Bootstrap beta verificato**: l'app si è avviata su `fanta-youpong-beta`,
l'accesso con l'account sintetico ha funzionato e i dati della fixture sono
comparsi. Versione dichiarata in Profilo: `1.0.0-beta`, piè di pagina
`FANTAYOUPONG · BETA`.

### I dieci flussi, tutti provati sullo schermo

| # | Flusso | Esito |
| --- | --- | --- |
| 1 | Leghe (elenco) | due leghe, pastiglie modalità/membri/stato/fondatore, «2 di 5 leghe usate»; stato vuoto con entrambe le vie d'ingresso |
| 2 | Crea | contatore **`0/40`**, le due modalità con la loro spiegazione |
| 3 | Dettaglio points | stemma, nome, fondatore, pastiglie, «Sei 1°», classifica con **dense rank** (1, 2, 2) e numeri all'italiana |
| 4 | Rinomina | contatore **`40/40`** con un nome di 40 caratteri, salvato e accettato; il nome nuovo arriva dallo stream, SnackBar con il nome normalizzato |
| 5 | Inviti attivi | due codici, «Creato 8 minuti fa · usato 2 volte», Condividi / Copia / Revoca per riga |
| 6 | Trasferisci proprietà | elenco senza chi guarda, «Continua» spento senza scelta, conferma che **nomina** la persona; eseguito: permessi aggiornati **senza restart** |
| 7 | Conferma di scioglimento | cinque conseguenze più l'avviso di irreversibilità; eseguito: ritorno all'elenco, lega sparita, **«1 di 5 leghe usate»** |
| 8 | Dettaglio H2H | copy del blocco ingressi, scontro concluso (81,5 vs 77, «Vittoria · +3»), prossimo scontro (Turno 2 di 3 · ciclo 2) |
| 9 | Calendario H2H | «Prossimo turno · Da giocare», quattro giornate dalla più recente, **ciclo 2 con le stesse coppie del ciclo 1**, pareggio 66–66 senza vincitore in grassetto |
| 10 | Classifica H2H | rank, nome, «4 giocate · 4V 0N 0P», `12 PT`, nota sul pari merito |

Verificati anche: i membri di una lega avviata **non hanno il comando di
rimozione** (`REMOVAL_UNDEFINED_AFTER_START`), e il proprietario non vede «Esci
dalla lega».

**Nessun PNG vecchio è stato usato come autorità**: tutte le catture sono di
questa sessione, da questa build.

### Stato in cui è rimasto il dispositivo

L'account reale che era autenticato nella build beta è stato **disconnesso** per
poter accedere con l'account sintetico, e **va riautenticato**. Al termine
l'APK è stato reinstallato per lasciare una sessione pulita: il dispositivo è
sulla schermata di accesso.

Osservazione registrata, fuori scope: cancellando il documento
`users/{uid}` da sotto una sessione viva (lo smontaggio della fixture), l'app
resta bloccata sull'onboarding perché la guardia del router non trova
`hasSeenOnboarding` e non c'è un'uscita da quella schermata. È un artefatto
dello smontaggio di un account sintetico, non un difetto delle leghe.

---

## O. AppColors

Comando dichiarato in `CLAUDE.md`:

```
grep -rc 'AppColors\.' lib/ | grep -v 'lib/core/theme/' \
  | awk -F: '{n+=$2; if($2>0) f++} END {print n" usi in "f" file"}'
```

| Momento | Fuori dal tema |
| --- | --- |
| Base del branch (`30ae909`) | **589 usi in 77 file** |
| Dopo questo lavoro | **589 usi in 77 file** |

**Invariato.** I due file nuovi hanno **zero** riferimenti `AppColors.`.

Nota: il numero misurato su questo branch (589) è più basso della baseline
scritta in `CLAUDE.md` (637 al 2026-08-19), perché quel documento fotografa un
punto precedente della storia. Il confronto che conta qui è fra **prima e dopo
questo lavoro**, ed è a somma zero.

---

## P. Commit, branch, remoto

Branch: **`auto/fyp-leagues-product-adoption`**.
Base: `origin/auto/fyp-leagues-integration`.

| SHA | Messaggio |
| --- | --- |
| `cc52ea9` | `feat(leghe): il modello adotta le quattro decisioni di prodotto` |
| `501f59a` | `feat(leghe): le due callable nuove e i tre documenti della competizione` |
| `8c2f0e8` | `feat(leghe): cedere, sciogliere, e il tabellone degli scontri diretti` |
| `cc453d3` | `test(leghe): le quattro decisioni, provate dove il client può sbagliare` |
| `f4653f5` | `test(leghe): l'E2E del CLIENT contro la beta, e i payload che ne escono` |
| `a7fa13e` | `test(leghe): la fixture per la revisione sul dispositivo, e il suo smontaggio` |

Push **non-force**, esclusivamente su `auto/fyp-leagues-product-adoption`.
Nessun merge, nessun rebase, nessun force push, nessun tocco a `main`.

---

## Q. Produzione e backend intatti

- **Nessun deploy Firebase**, né generico né specifico. Il backend H2H usa
  `retry: true` e nessun comando di deploy è stato eseguito da questo lavoro.
- **`gestfyp` non è stato modificato**: solo letto (contratto, decisioni,
  script E2E, function di riferimento) da un worktree in sola lettura.
- **Nessuna scrittura sul progetto di produzione.** L'unico progetto Firebase
  toccato è `fanta-youpong-beta`, e la guardia sulla chiave di servizio lo
  rende strutturalmente impossibile altrimenti.
- L'app di produzione (`com.mav.fyp`) non è stata né costruita né installata né
  aperta: sul dispositivo si è lavorato solo su `com.mav.fyp.beta`.

---

## R. `BACKEND_REGRESSION_FOUND`

**Nessuna.**

Il backend si è comportato in tutto e per tutto come il contratto lo descrive,
su 93 controlli. L'unico fallimento incontrato era della prova, non del
prodotto — la chiave di idempotenza spesa da un utente e riusata da un altro,
che il registro `uid_clientRequestId` distingue correttamente — ed è
documentato al §M con la correzione e le due guardie aggiunte perché non possa
ripresentarsi mascherato.

Nessun aggiramento lato client è stato scritto.

---

## Gate finali

| Gate | Esito |
| --- | --- |
| `dart format` (file modificati) | 18 file, **0 cambiati** |
| `dart format` (`lib` + `test`) | 336 file, **0 cambiati** |
| `flutter analyze` | **No issues found** |
| `flutter test --exclude-tags golden` | **1063 verdi** |
| Golden (7, senza `--update-goldens`) | **7 verdi** |
| `git diff --check` | pulito |
| AppColors fuori dal tema | **589**, invariato |
| Working tree | pulito |

Nota su `dart format .` a livello di repository: fallisce con
`PathNotFoundException` su directory temporanee di Gradle dentro `build/`,
che è ignorata da git. Il gate è stato eseguito su `lib` e `test` e sui file
modificati dal branch, che è l'insieme che conta.

---

`PRIVATE LEAGUES PRODUCT ADOPTION COMPLETE — READY FOR FINAL INTEGRATION`
