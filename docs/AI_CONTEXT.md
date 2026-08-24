# AI_CONTEXT — fyp (app giocatori)

Contesto per chi (o cosa) arriva su questo repo senza averlo mai visto.

**Non è una guida operativa** — quella è [DEVELOPER_GUIDE.md](DEVELOPER_GUIDE.md).
**Non è un manuale di stile** — quello è [CLAUDE.md](../CLAUDE.md).

Aggiornato al **3 agosto 2026**.

---

## 1. Cos'è questo repo, e cosa NON è

FantaYouPong è un fantacalcio del **tennistavolo**: si compra una rosa di 25
atleti reali, se ne schierano 11 per giornata, si prendono punti dai voti che
quegli atleti ottengono nelle partite.

Questo repo è **solo l'app dei giocatori** (Android, iOS, web).

Tutto il resto — Cloud Functions, Security Rules, indici, console
amministrativa, motore dei punteggi — vive nel repo gemello **gestfyp**.

**Questo repo consuma il contratto, non lo definisce.** Non contiene
`firestore.rules`, né indici, né target di deploy Firestore, e un job di CI
(`no-firebase-rules`) fallisce se ricompaiono. Non è pedanteria: il 20/07/2026
esistevano due copie divergenti delle rules e è stata distribuita la più
vecchia, riaprendo in lettura i profili di tutti gli utenti e rompendo la
Classifica.

Se una modifica richiede di cambiare permessi, indici o logica di punteggio:
**va fatta in gestfyp**, non qui.

---

## 2. Il confine con il server

Il client **non è mai fonte di verità** sui dati competitivi.

| Operazione | Come |
|---|---|
| Salvare la rosa | callable `saveRoster` |
| Salvare la formazione | callable `saveLineup` |
| Leggere i propri punteggi | `users/{uid}/scores/{gid}` (solo i propri) |
| Leggere la classifica | `classifiche/{gid\|generale}/entries` |
| Leggere i voti pubblici | `fantagiornate/{gid}/results` |

Le Security Rules vietano al client di scrivere `roster`, `budgetResiduo`,
`rosterCompletato`, `rosterCompletatoAt` e i punteggi. La validazione in Dart
(`FypRules`, `validateRoster`-equivalenti) esiste **per la UX**: abilita o
disabilita un pulsante, non protegge niente. Il confine vero è la callable.

Le callable stanno in **`us-east1`** (`lib/core/constants/backend.dart`): usare
sempre `FirebaseFunctions.instanceFor(region: kFunctionsRegion)`.

---

## 3. Regole di gioco che l'interfaccia deve rispettare

- **Rosa**: 25 atleti, 3 di 1ª categoria + 7 di 2ª + 10 di 3ª + 5 di 4ª, entro
  **350 crediti**.
- **Formazione**: 11 titolari (5 di 1ª/2ª + 6 di 3ª/4ª) + 5 in panchina
  **ordinata** — l'ordine decide chi subentra.
- **Finestra**: la formazione si blocca 15 minuti prima dell'inizio della
  giornata. Logica in `finestraSchieramento()`, UI sempre via `FinestraBuilder`.
- **Sostituzioni**: un titolare assente viene rimpiazzato dal primo panchinaro
  idoneo dello stesso blocco (alto = 1ª/2ª, basso = 3ª/4ª). Se non ce n'è, lo
  slot vale **4** (voto politico).
- **Voto d'ufficio: 44.** Due cause distinte, stesso numero — formazione non
  schierata, oppure iscrizione successiva alla deadline di quella giornata.
- **Classifica**: **dense rank**. Due pari merito hanno la *stessa* posizione.
  Usare sempre il campo `rank` che arriva dal server, **mai** l'indice nella
  lista.

Le costanti sono in `lib/core/constants/fyp_rules.dart`, che è uno **specchio**
di `functions/validators.js` in gestfyp. Le due copie possono divergere in
silenzio: è una lacuna nota, non un invariante garantito.

---

## 4. Architettura

- **Routing**: `go_router` con `StatefulShellRoute.indexedStack` a 5 rami
  (`/home`, `/team`, `/market`, `/leaderboard`, `/leghe`); il Profilo è una
  rotta di primo livello, non un ramo. La guardia è
  centralizzata in `resolveRedirect()`, **pura e testabile**.
- **Stato**: BLoC per Market, Lineup, Leaderboard, UserDetail. Stream Firestore
  per profilo e calendario. `AuthScope` / `AuthServiceScope` (InheritedWidget)
  al posto dei singleton.
- **Punteggi**: **unica** fonte in `lib/core/services/scores_repository.dart`.
  Non aggiungere altri servizi punteggi.
- **Presentazione pagelle**: `lib/features/scores/pagelle_logic.dart`.

---

## 5. Cosa è già stato deciso — non riproporlo

| Decisione | Perché |
|---|---|
| **Il cambio email non deve essere possibile** | è l'identità dell'account; le rules rendono `users/{uid}.email` immutabile e nessuna chiamata `updateEmail` esiste. Chi deve cambiarla passa dal supporto |
| **Verifica email non bloccante** | resta così: i controlli più severi arriveranno dopo |
| Leghe private, scontri diretti, notizie: **fuori dalla v1** | `codex/future-features-foundation` esiste e **non va mergiato** |
| Il redesign in `docs/ui-ux-redesign/` **non è mergiabile** | nato su una base priva di `top_players`, `scores`, `calendar` e 4 servizi core. Si migra un file alla volta |
| App Check integrato ma **enforcement spento** | scelta consapevole, vedi gestfyp/docs/app-check.md |

---

## 6. Testi informativi: sono dati, non codice

Regolamento, informativa privacy, termini di servizio e contatto di supporto
arrivano da **`config/documenti`** su Firestore, letti da
`lib/core/services/documenti_service.dart`.

Non sono nel codice di proposito: privacy e termini sono documenti legali che
cambiano senza che cambi l'app, e legarli a un rilascio significherebbe
pubblicare una versione vecchia a ogni ritardo dello store.

Testo vuoto o voce assente ⇒ l'app dice «non ancora pubblicato» invece di
aprire una pagina bianca. Se una di quelle schermate è vuota, il posto da
guardare è Firestore, non il codice.

---

## 7. Cosa manca

1. **Test assenti** su `ProfilePage` (quattro sezioni aggiunte di recente),
   `LoginPage`, `RegisterPage`, `CalendarPage`, `HomeDashboard`.
2. **Icona notifiche**: `ic_stat_notify.xml` esiste e funziona, ma non è il
   logo fedele e non ha un golden test.
3. **Comportamento con token scaduto**: oggi la UI mostra i dati dalla cache.
   Da decidere se è quello che si vuole.
4. **Migrazione del design system**: le pagine in `lib/features/` usano ancora
   alias legacy (`electricBlue`, `rubberRed`, `metallicGold`), `TextStyle`
   inline e spaziature hardcoded.

---

## 8. Trappole già pagate

- **Il 44 come stringa.** Una schermata scriveva «44 punti» a mano accanto a un
  totale letto dai dati: con una correzione amministrativa i due valori si
  contraddicevano nella stessa pagina. Il punteggio d'ufficio si **legge**.
- **Un valore predefinito è una bugia che aspetta.** `UfficioView` aveva
  `punteggio = 44`: sarebbe comparso solo quando il valore reale era diverso da
  44, cioè nell'unico caso in cui contava.
- **Testare con il valore d'esempio uguale a quello hardcoded non prova nulla.**
  Il test del voto d'ufficio usa 50 apposta.
- **`setState(() => x = f())`** restituisce il valore assegnato: se è un Future,
  Flutter solleva un'asserzione. Usare il corpo a blocco.
- **`initializeFirebase()` senza guardia d'ambiente punta a PRODUZIONE.** Il
  build di default usa `DefaultFirebaseOptions`: sul device serve sempre il
  flavor beta.
- **Verificare su un build vecchio non è verificare.** Una sessione di collaudo
  è stata dichiarata riuscita su un APK di tre giorni prima che non conteneva
  nessuna delle modifiche in esame.

---

## 9. Aggiunte del 3 agosto 2026

### Due sentinelle globali

L'app ha ora due condizioni dichiarate, entrambe mostrate come striscia in cima
allo shell (`ScaffoldWithNavBar`) e spente per default:

**`RegoleSentinella`** (X-03). `FypRules` è uno specchio di
`functions/validators.js`, e le due copie potevano divergere in silenzio. Il
server allega la firma delle regole che applica alle risposte di `saveRoster` e
`saveLineup`; il client la confronta con `FypRules.firma`. Una firma **assente**
non è un disallineamento — un backend precedente non la manda — perché un
allarme che c'è sempre viene ignorato anche il giorno in cui è vero.

**`SessioneSentinella`**. Con la persistenza offline di Firestore un token
scaduto non ha sintomi: le pagine si popolano dalla cache e sembrano vive.
Scelta: i dati restano visibili (buttare fuori l'utente al primo singhiozzo di
rete sarebbe peggio), ma lo stato diventa **dichiarato** e le azioni che
richiedono il server si fermano *prima* di partire. Solo `unauthenticated`
conta: `permission-denied` significa «sei tu ma non puoi», e mandare a rifare
l'accesso non risolverebbe nulla.

Entrambe sono globali di proposito, in deroga alla regola sugli InheritedWidget:
non appartengono a una schermata né a una sessione, e passarle di widget in
widget significherebbe attraversare mezzo albero per casi che si spera non
accadano mai. Restano azzerabili (`reimposta()`).

### Decisioni aggiunte all'elenco del §5

| Decisione | Perché |
|---|---|
| **Il budget residuo è DERIVATO**, non assegnabile | è `350 − costo(rosa)`, non un valore che l'admin regala o toglie. Premi e penalità, se arriveranno, saranno un campo separato |
| **Token scaduto: si avvisa, non si sloggia** | la cache è l'ultima cosa vera che abbiamo visto; il problema era che nulla la distingueva dai dati freschi |

### Trappole aggiunte al §8

- **Riconoscere un errore dal suo testo.** L'editor voti (gestfyp) capiva che una
  giornata era pubblicata cercando la parola «ricalcolo» nel messaggio. I codici
  esistono per questo: `details.codice` viaggia fino al client.
- **Un singleton dentro un widget rende non testabile tutto ciò che lo contiene.**
  `NotificationBell` leggeva `FirebaseAuth.instance`: essendo montata nell'AppBar
  del Profilo, bastava a far fallire l'intera pagina in un widget test.
