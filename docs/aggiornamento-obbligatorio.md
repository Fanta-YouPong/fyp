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

> **Stato del backend al 2026-09-13 (gestfyp `origin/main` `adb0153`).**
> Nessuno di questi sei campi è scritto da gestfyp. La callable
> `adminSetAppMode` accetta invece `minAppVersion` (stringa), che **questo
> gate non legge**, e scrive `config/appMode` con un `set()` senza `merge` e
> con un elenco chiuso di campi: una soglia scritta a mano dalla console
> Firebase **viene cancellata al primo cambio di modalità** fatto dal
> pannello. Le rules vietano la scrittura di `config/{docId}` ai client, quindi
> oggi la soglia si pubblica solo dalla console o con l'Admin SDK. Allineare i
> nomi (leggere `minAppVersion`, oppure far scrivere a gestfyp `minVersion` /
> `minBuild` preservando i campi) è una decisione da prendere fra le due repo.

---

## Che cosa confronta

**`minVersion` è la soglia da usare.** La versione (`2.0.0`) viene da
`pubspec.yaml` su entrambe le piattaforme: `versionName` su Android,
`CFBundleShortVersionString` su iOS, e la build Codemagic non la sovrascrive.
Il confronto ignora il suffisso di pre-release: il flavor `beta` dichiara
`versionNameSuffix = "-beta"`, quindi `PackageInfo.version` vale `2.0.0-beta`,
e **`2.0.0-beta` conta come `2.0.0`**. Senza questo taglio l'intera base di
collaudo resterebbe fuori dal controllo.

I livelli mancanti valgono zero: `1.2` e `1.2.0` sono la stessa soglia.

**`minBuild` NON è più un numero comune alle due piattaforme.** Su Android è
`versionCode`, cioè il `+N` di `pubspec.yaml` (`+4` oggi). Su iOS è
`CFBundleVersion`, che `codemagic.yaml` prende da App Store Connect (ultimo
build caricato + 1: la scheda ereditata era già a 218). Il gate confronta la
**stessa** `minBuild` con entrambi: un valore pensato per Android non ferma mai
iOS, e uno pensato per iOS blocca **tutti** gli utenti Android. Finché il
contratto non avrà soglie per piattaforma, `minBuild` va lasciato vuoto.

**Al momento della scrittura l'app è a `2.0.0+4`.** Una soglia va pubblicata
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
- **iOS**: `StoreLinks.appStore` è ancora `null`, anche se la scheda esiste
  (Apple ID `6751298249`, vedi `CLAUDE.md` e `codemagic.yaml`). Finché non
  viene compilato, l'indirizzo va dichiarato in `iosStoreUrl`, altrimenti su
  iOS il muro resta senza pulsante.

Senza indirizzo il muro **non finge un pulsante**: dice dove andare. Con
indirizzo, se l'apertura fallisce, l'indirizzo finisce negli appunti.

---

## Debito iOS (risolto su main)

Sul branch d'origine `ios/Podfile.lock` non elencava né `share_plus` né
`url_launcher_ios`. Su main il lock è stato rigenerato e li elenca entrambi:
`url_launcher` è arrivato come dipendenza anche per i link legali (#75), quindi
l'integrazione di questo lavoro non aggiunge plugin nativi.

---

## Come si prova

`test/update_gate_test.dart` contiene la **tabella delle decisioni** completa,
un caso per riga: lettura riuscita sotto/uguale/sopra la soglia, documento mai
letto, documento senza soglie, soglia ritirata, configurazione malformata,
soglia già vista ma non più validabile, assenza di indirizzo, web, e le due
soglie (versione e build). `test/update_requirement_test.dart` copre il
confronto puro — numerico, non lessicografico — e il suffisso `-beta`.

Sul dispositivo, senza toccare la produzione: si scrive `minVersion` a un
valore superiore a quello installato (es. `"2.0.1"`) nel `config/appMode`
dell'ambiente **beta**, si accede e si riapre l'app. Su Android beta va bene
anche `minBuild`, purché il documento venga ripulito prima di qualunque prova
iOS (vedi sopra). Un cambio di modalità dal pannello admin cancella la soglia.
