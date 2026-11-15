# Rilascio iOS — TestFlight e App Store

Come nasce una build iOS firmata, dove vivono i pezzi che la firmano e cosa
fare quando qualcosa si rompe. Nel team non c'e' un Mac: firma e caricamento
avvengono su Codemagic.

Valori verificati sul portale Apple, su App Store Connect e su Codemagic il
12-13/09/2026.

---

## 1 · Stato ereditato dall'app Adalo

Su App Store esiste gia' la scheda «FantaYouPong», costruita l'anno scorso con
Adalo. Questa app Flutter si pubblica come **aggiornamento di quella scheda**,
non come scheda nuova: i nomi sull'App Store sono unici, e cancellare la vecchia
scheda farebbe perdere il nome. Il bundle quindi non si sceglie, si eredita.

| Elemento | Valore |
|---|---|
| Team | «Fabio Di Silvio», Team ID `TH3W7L75QT` |
| Titolare dell'account | Dario Russo (fantayoupong@gmail.com), anche Amministratore |
| Apple ID dell'app | `6751298249` |
| Bundle ID e SKU | `com.fantayoupong.ios` (entrambi) |
| Ultima versione pubblicata | 1.4.1, build 218 (Adalo) |
| Dispositivi | solo iPhone (`TARGETED_DEVICE_FAMILY = 1`). Un aggiornamento non puo' togliere dispositivi supportati prima, e la scheda Adalo era gia' solo iPhone |
| iOS minimo | 15.0 (Adalo: 15.1; abbassarlo e' permesso) |
| App ID sul portale | si chiama «prova»: e' solo un'etichetta, l'identificatore e' quello giusto |
| Capability dell'App ID | In-App Purchase, Push Notifications, Associated Domains (abilitata il 12/09/2026) |
| App Firebase iOS | «fyp (ios App Store)», `1:766080838846:ios:bb3881ffaee0f50a3742ef`, bundle `com.fantayoupong.ios` — e' quella in `lib/firebase_options.dart` |

Due cose che sembrano errori e non lo sono:

- **L'applicationId Android e' un altro** (`com.mav.fyp`). Sul portale Apple
  esiste anche un App ID `com.mav.fyp`: non va usato per iOS.
- **`ios/Runner/GoogleService-Info.plist` non esiste.** Firebase si inizializza
  con le opzioni esplicite di `lib/firebase_options.dart`, che nominano gia'
  l'app iOS giusta.

## 2 · Chi firma, e con cosa

| Pezzo | Dove vive | Scadenza |
|---|---|---|
| Chiave API App Store Connect «Codemagic FYP», Key ID `Z24F2337B7`, ruolo App Manager | App Store Connect > Utenti e accessi > Integrazioni; su Codemagic come integrazione Developer Portal `fantayoupong-asc`. Il `.p8` e' custodito dal titolare, **mai nel repository** (`.gitignore` copre `*.p8`, `*.p12`, `*.mobileprovision`) | non scade |
| Certificato Apple Distribution `fyp_distribution` | generato da Codemagic, che ne tiene la chiave privata; backup `.p12` custodito dal titolare | 13/09/2027 |
| Profilo App Store «FYP App Store com.fantayoupong.ios», riferimento `fyp_app_store` | creato sul portale Apple, importato in Codemagic > Code signing identities | 13/09/2027 |
| Workflow `ios-testflight` | `codemagic.yaml` nella radice del repository | — |

`ios_signing` in `codemagic.yaml` **scarica** certificato e profilo da Code
signing identities: non li crea. Se mancano, la build si ferma al passo
«Set up code signing identities».

Il progetto Xcode dichiara `CODE_SIGN_STYLE = Automatic` e `DEVELOPMENT_TEAM =
TH3W7L75QT` sulle tre configurazioni; in build `xcode-project use-profiles` lo
porta sui profili scaricati. `test/ios_release_signing_gate_test.dart` impedisce
che team e stile di firma spariscano con una rigenerazione del progetto.

## Verifica della toolchain per aprile 2027

Prima di aggiornare il workflow firmato, compilare in un runner macOS di
collaudo con Xcode 27.1 o successivo e SDK iOS 27. Conservare il target
minimo iOS 15, verificare il launch storyboard, il packaging del privacy
manifest, gli entitlement e i simboli dSYM. Provare avvio, aggiornamento,
notifiche APNs e App Check su un iPhone e la resa nei due formati di
iPhone Duo. Usare le specifiche Apple in vigore per gli screenshot.

[Requisiti di invio](https://developer.apple.com/app-store/submitting/) ·
[Specifiche screenshot](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications)

## 3 · Procedura: una build su TestFlight

1. Il codice da distribuire e' su un branch del repository `Fanta-YouPong/fyp`
   (per il rilascio: `main`).
2. Codemagic > Applications > **fyp** > **Start new build**.
3. **Build branch**: il branch; **Select file workflow**: `iOS TestFlight`.
   **Start new build**.
4. Il workflow esegue, in ordine: `flutter pub get`, `flutter analyze`,
   `flutter test --exclude-tags golden`, `xcode-project use-profiles`,
   calcolo del numero di build, `flutter build ipa --release` con
   `FYP_ENV=prod` e `GIT_SHA`, caricamento dei **dSYM su Crashlytics**,
   caricamento su App Store Connect. Se il passo dei dSYM fallisce la build
   prosegue lo stesso (`ignore_failure`), ma i crash nativi iOS di quella
   build arrivano senza simboli: il passo va guardato nel log.
5. Il **numero di build** e' l'ultimo presente su App Store Connect + 1 (la
   prima build Flutter e' la 219). Il `+N` di `pubspec.yaml` su iOS non conta;
   la **versione** (`2.0.0`) invece viene da `pubspec.yaml` e deve restare
   maggiore di quella pubblicata.
6. Dopo il caricamento Apple elabora la build (di solito 10-30 minuti, arriva
   una mail). Codemagic la aggiunge al gruppo interno indicato in
   `beta_groups`: questa parte non consuma minuti di build.

La build **non parte da sola**: `codemagic.yaml` non ha `triggering`. Il piano
personale gratuito ha 500 minuti macOS al mese. La prima build completa
(13/09/2026) ha usato circa 10 minuti: `flutter test` 3m16s, `flutter build
ipa` 3m32s, caricamento 1m21s, il resto sotto il minuto. Senza abbonamento
attivo non c'e' addebito: finiti i minuti, le build aspettano il mese dopo.

## 4 · Promuovere una build ai tester

**Tester interni** (nessuna revisione Apple, fino a 100 persone): devono essere
utenti del team App Store Connect.

1. App Store Connect > App > FantaYouPong > **TestFlight**.
2. Nella colonna a sinistra, sotto **TEST INTERNI**, apri il gruppo (oggi
   `gab`) oppure crea un gruppo con il «+».
3. Scheda **Tester** > «+» per aggiungere un utente del team: riceve l'invito
   TestFlight via mail.
4. Scheda **Build** > «+» per aggiungere una build, se non e' gia' stata
   aggiunta da Codemagic.
5. Sul telefono: app **TestFlight** con lo stesso Apple Account dell'invito >
   FantaYouPong > **Installa**.

**Tester esterni** (chiunque, fino a 10.000): la prima build di ogni versione
passa dalla Beta App Review. Servono le «Informazioni per i test» compilate
(descrizione, email di feedback, account di prova per la revisione, perche'
l'app richiede l'accesso). In `codemagic.yaml` si attiva con
`submit_to_testflight: true`: e' un invio in revisione, va deciso dal titolare.

## 5 · Troubleshooting

### `flutter analyze` fallisce su file in `build/ios/SourcePackages/...`
Su macOS la build iOS mette i sorgenti dei plugin, test compresi, in
`build/ios/SourcePackages` per Swift Package Manager; i loro test importano
mockito, che nel progetto non c'e'. Risolto con `analyzer: exclude: build/**`
in `analysis_options.yaml` (primo run Codemagic, 13/09/2026).

### «dSYM su Crashlytics» rosso: `upload-symbols: No such file or directory`
Con Flutter 3.44 i plugin Firebase arrivano da Swift Package Manager: il
binario sta sotto `build/ios/SourcePackages`, non in `ios/Pods`, e il passo lo
cerca in entrambi (13/09/2026, build 220 senza simboli, 221 con). Se cambia
di nuovo posto, `find build ios -name upload-symbols` nel log lo ritrova. I
dSYM di una build gia' uscita si caricano anche dopo, dall'archive.

### «Set up code signing identities» fallisce, o `use-profiles` non trova profili
Certificato o profilo mancano in Codemagic > Code signing identities, oppure il
profilo non e' firmato con il certificato che c'e'. Controllare che esistano
`fyp_distribution` e `fyp_app_store`, e che il profilo nomini
`com.fantayoupong.ios` (non `com.mav.fyp`).

### «Provisioning profile … doesn't include the `aps-environment` / `com.apple.developer.associated-domains` entitlement»
`ios/Runner/Runner.entitlements` chiede una capability che l'App ID non ha, o il
profilo e' stato creato prima che la capability fosse abilitata. Abilitare la
capability sull'App ID `com.fantayoupong.ios`, poi **rigenerare** il profilo sul
portale (cambiare le capability invalida i profili esistenti) e rifare **Fetch
profiles** in Codemagic con lo stesso riferimento.

### «You already have a current Distribution certificate or a pending certificate request»
Apple ammette al massimo 3 certificati Apple Distribution per team. Riusare
`fyp_distribution` invece di generarne un altro; se serve davvero, revocare un
certificato vecchio sul portale. Revocare un certificato di distribuzione non
tocca le app gia' su App Store.

### Profilo «Invalid» o scaduto
Succede alla scadenza (13/09/2027) o dopo una modifica delle capability.
Rigenerarlo sul portale (Edit > Save sul profilo, oppure un profilo nuovo con lo
stesso certificato) e rifare Fetch profiles in Codemagic.

### Caricamento rifiutato per numero di build o versione
- *Redundant Binary Upload* / numero di build gia' usato: il passo «Numero di
  build» legge da App Store Connect; se una build e' stata caricata a mano con
  un numero piu' alto, il passo lo trova e riparte da li'.
- Versione non maggiore di quella approvata: aumentare `version:` in
  `pubspec.yaml` (la parte prima del `+`).

### 401 / 403 dall'API di App Store Connect
La chiave e' stata revocata, oppure il ruolo non basta. Rigenerare la chiave
(App Store Connect > Integrazioni) e sostituirla in Codemagic > Integrations >
Developer Portal mantenendo il nome `fantayoupong-asc`. Il caricamento richiede
almeno App Manager.

### Controlli di App Store Connect gia' coperti nel repository
- icona con canale alfa (ITMS-90717): icone rigenerate senza alfa;
- manifesto della privacy mancante (ITMS-91061): `ios/Runner/PrivacyInfo.xcprivacy`
  registrato nel target;
- «Missing Compliance» a ogni caricamento: `ITSAppUsesNonExemptEncryption = false`
  in `Info.plist`.

## 6 · Scadenze da ricordare

- **13/09/2027**: certificato `fyp_distribution` e profilo App Store. Dopo, le
  build non si firmano finche' non vengono rinnovati.
- **Iscrizione all'Apple Developer Program**: annuale; se scade, l'app viene
  tolta dall'App Store.
- Le build TestFlight scadono dopo 90 giorni.
