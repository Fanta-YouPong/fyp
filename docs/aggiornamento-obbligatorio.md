# Aggiornamento obbligatorio — contratto con il backend

Il client sa già bloccarsi. **Finché `config/appMode` non porta una soglia, non
blocca nessuno**, ed è voluto: il gate è *fail open*.

Questo documento dice cosa deve scrivere **gestfyp** perché il muro entri in
funzione. Nessuna modifica al codice client è necessaria per attivarlo.

---

## Dove vivono i campi

Nel documento **`config/appMode`**, quello che già governa la modalità
operativa. Non un documento nuovo, e non per pigrizia:

- è già letto dal client, con un solo ascolto;
- le regole su `config/{docId}` esistono già e non vanno toccate;
- il ciclo di vita della sottoscrizione rispetto all'autenticazione è già
  risolto lì dentro, e in questo repository quel problema è già costato un
  guasto una volta (vedi il commento in `lib/core/app_mode/app_mode_notifier.dart`).

Tutti i campi sono **facoltativi**. Un documento senza soglie non blocca nulla.

| Campo | Tipo | Significato |
|---|---|---|
| `minVersion` | stringa, es. `"1.2.0"` | Versione semantica minima ammessa |
| `minBuild` | intero, es. `7` | Numero di build minimo ammesso |
| `updateTitolo` | stringa | Titolo del muro. Se manca, ne usa uno suo |
| `updateMessaggio` | stringa | Corpo del muro. Se manca, ne usa uno suo |
| `androidStoreUrl` | stringa | Sovrascrive l'indirizzo Play |
| `iosStoreUrl` | stringa | Indirizzo App Store — **necessario su iOS** |

Basta **una** delle due soglie perché il gate blocchi: si applicano in OR.

---

## Che cosa confronta

`minBuild` è la soglia più affidabile e va preferita. È `versionCode` su
Android e `CFBundleVersion` su iOS, e **entrambi derivano dallo stesso `+N` di
`pubspec.yaml`**: un intero solo, monotòno, uguale sulle due piattaforme.

`minVersion` è la forma leggibile. Il confronto ignora il suffisso di
pre-release: il flavor `beta` dichiara `versionNameSuffix = "-beta"`, quindi
`PackageInfo.version` vale `1.0.0-beta`, e **`1.0.0-beta` conta come `1.0.0`**.
Senza questo taglio l'intera base di collaudo resterebbe fuori dal controllo.

I livelli mancanti valgono zero: `1.2` e `1.2.0` sono la stessa soglia.

**Al momento della scrittura l'app è a `1.0.0+3`.** Una soglia va pubblicata
solo *dopo* che la versione nuova è effettivamente disponibile sullo store,
altrimenti si blocca chi non ha nulla da scaricare.

---

## Che cosa NON blocca (fail open, deliberato)

- nessuna soglia pubblicata;
- soglia illeggibile (`minVersion: "prossimamente"`, `minBuild: "presto"`);
- versione installata non interpretabile;
- disco locale non disponibile o lettura oltre il budget;
- **il web**, sempre. Il muro esiste per portare allo store, e sul web uno
  store non c'è: la pagina si aggiorna da sé al caricamento successivo.
  Bloccare lì sarebbe una schermata senza alcuna azione possibile;
- **una copia su disco più vecchia di 7 giorni**, che scade. È la valvola di
  sicurezza descritta sotto.

Bloccare quando non si sa trasformerebbe un errore di battitura nella console
admin nel blocco dell'intera base utenti: un danno molto più grande di quello
che il controllo serve a evitare.

---

## Prima e dopo il login

Le regole su `config/{docId}` richiedono `isSignedIn()`. Ne discende un
comportamento che va detto, non nascosto:

- **primo avvio in assoluto di un'installazione, da sloggati**: la soglia non è
  leggibile, quindi non si blocca. L'utente raggiunge login/registrazione e
  viene bloccato appena si autentica;
- **da lì in poi**: il client tiene una copia su disco dell'ultimo requisito
  noto, quindi il muro compare **subito**, anche da sloggati e anche senza
  rete;
- **quando l'admin ritira la soglia**: a documento letto e vuoto la copia viene
  cancellata, e il blocco si toglie.

Un blocco *anche al primissimo avvio da sloggati* richiederebbe un documento
leggibile senza autenticazione, cioè una modifica alle regole in gestfyp. Non è
stata fatta: un client troppo vecchio e non autenticato può raggiungere solo le
schermate di autenticazione, e viene fermato prima di fare qualsiasi altra cosa.

### La copia scade dopo 7 giorni, e non è un dettaglio

Il muro copre anche `/login`. Chi è bloccato e nel frattempo perde la sessione
non può più rientrare, quindi **non può nemmeno ricevere la notizia che la
soglia è stata ritirata**: senza scadenza, una soglia pubblicata per sbaglio
resterebbe addosso per sempre, e nessuna azione dell'amministratore potrebbe
toglierla. Con la scadenza il blocco decade da solo e l'app torna usabile.

Sette giorni: abbastanza perché un aggiornamento vero non si aggiri
semplicemente aspettando, abbastanza poco perché un errore non diventi
definitivo. Vale anche per una copia con una data nel futuro — l'orologio del
telefono non è attendibile, e nel dubbio l'app resta aperta.

---

## Indirizzi di store

Il muro **non inventa indirizzi**. Vale la regola già scritta in
`lib/core/constants/store_links.dart`: *un link sbagliato è peggio di un link
assente*.

- **Android prod** (`com.mav.fyp`): l'indirizzo Play si deriva dal package, non
  serve configurarlo.
- **Android beta** (`com.mav.fyp.beta`): è sideloaded e non ha una scheda su
  Play. Quello di prod porterebbe a un'app *diversa*, quindi non viene offerto:
  il muro mostra le istruzioni. Se il canale beta avrà un indirizzo, lo si
  dichiara in `androidStoreUrl`.
- **iOS**: `StoreLinks.appStore` è `null` finché l'app non esiste su App Store
  Connect — l'id numerico non è ricavabile dal bundle identifier. Fino ad
  allora si passa da `iosStoreUrl`, oppure il muro resta senza pulsante.

Senza indirizzo il muro **non finge un pulsante**: dice dove andare. Con
indirizzo, se l'apertura fallisce, l'indirizzo finisce negli appunti.

---

## Come si prova

`test/update_requirement_test.dart` e `test/update_gate_test.dart` coprono
soglie, formati storti, fail open, memoria su disco, ritiro della soglia,
logout e indirizzi per piattaforma.

Sul dispositivo, senza toccare la produzione: si scrive `minBuild` a un valore
superiore a quello installato nel `config/appMode` dell'ambiente **beta** e si
riapre l'app.
