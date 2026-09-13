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

## Che cosa NON blocca (fail open, in senso stretto)

**La regola è una sola: si blocca solo su una soglia LETTA IN QUESTA SESSIONE.**

Non esiste alcuna copia su disco. Una copia che blocca è una copia che decide
*senza* aver potuto verificare la politica corrente — cioè esattamente il caso
che il requisito vieta.

Quindi non bloccano:

| Situazione | Esito |
|---|---|
| Nessuna soglia pubblicata | passa |
| Documento non leggibile (offline, sloggato, regole) | passa |
| Documento letto ma senza campi di versione | passa |
| `minVersion: "prossimamente"` / `minBuild: "presto"` | passa — una soglia illeggibile non è una soglia, e si scarta alla lettura |
| Versione installata non interpretabile | passa |
| Lettura del pacchetto oltre il budget | passa |
| **Web**, sempre | passa — non c'è uno store dove mandare, e la pagina si aggiorna da sé |
| Soglia vista prima, ora non più validabile (es. dopo il logout) | **passa** |

L'ultima riga è la più importante, ed è la ragione per cui la copia locale è
stata tolta. Il muro copre anche `/login`, e `config/appMode` si legge solo da
autenticati: chi fosse bloccato da una copia e nel frattempo perdesse la
sessione non potrebbe più rientrare, quindi non potrebbe **mai** ricevere la
notizia che la soglia è stata ritirata — anche il ritiro passa da quella stessa
lettura. Una soglia pubblicata per sbaglio sarebbe diventata definitiva.

È anche la semantica che il repository ha già scelto per lo **stesso
documento**: `AppModeNotifier` è dichiaratamente fail-safe — «un errore di
lettura o una modalità sconosciuta valgono `normal`, così un problema di rete
sul documento non blocca i giocatori» — e non tiene alcuna copia.

**Conseguenza dichiarata.** Un client troppo vecchio e non ancora autenticato
non viene fermato: raggiunge login e registrazione — le uniche schermate che
può raggiungere — e viene fermato appena si autentica. Le scritture restano
comunque validate dal server.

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

## Debito iOS (pre-esistente, aggravato qui)

`ios/Podfile.lock` non elenca `url_launcher_ios`. **Non è un difetto nato con
questo lavoro**: `share_plus` è dipendenza diretta dal commit base
`c259982`, porta un `share_plus.podspec` per iOS, ed è già assente dallo stesso
`Podfile.lock`. Il lock era quindi già disallineato dal set di plugin.

Questo lavoro ne aggiunge uno. La rigenerazione richiede macOS e non si fa a
mano: `pod install` va eseguito prima di qualunque build o pilota iOS — la
`plan` di `.github/workflows/core-002-ios-physical.yml` lo fa già ed è il
posto dove il gate va reso obbligatorio.

---

## Come si prova

`test/update_gate_test.dart` contiene la **tabella delle decisioni** completa,
un caso per riga: lettura riuscita sotto/uguale/sopra la soglia, documento mai
letto, documento senza soglie, soglia ritirata, configurazione malformata,
soglia già vista ma non più validabile, assenza di indirizzo, web, e le due
soglie (versione e build). `test/update_requirement_test.dart` copre il
confronto puro — numerico, non lessicografico — e il suffisso `-beta`.

Sul dispositivo, senza toccare la produzione: si scrive `minBuild` a un valore
superiore a quello installato nel `config/appMode` dell'ambiente **beta** e si
riapre l'app.
