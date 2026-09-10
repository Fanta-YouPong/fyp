# TESTING — FantaYouPong

Comandi copy/paste per verificare il progetto in locale. Tutti sicuri: nessuno tocca produzione.

> **Regola non negoziabile:** il progetto di produzione `fanta-youpong` non si usa per test, **nemmeno con account fittizi**. Ogni comando Firebase porta `--project fanta-youpong-beta` o gira su emulatore.

---

## Toolchain di riferimento

| Strumento | Versione verificata |
|---|---|
| Flutter | 3.44.1 (stable) |
| Dart | 3.12.1 |
| JDK | 21 (Temurin 21.0.11) |
| Node | 20.17.0 |
| npm | 11.8.0 |
| Firebase CLI | 15.19.0 |
| Android SDK build-tools | 36.1.0 |

La CI usa la **stessa** versione Flutter fissata: col solo canale `stable` la toolchain si sposta e un fallimento non è più riconducibile al commit.

---

## Client (`fyp`)

```powershell
flutter pub get
flutter analyze          # atteso: No issues found!
flutter test             # atteso: All tests passed! (1328 al 2026-09-10)
```

### Test delle fixture beta

```powershell
node --test tool/beta_fixtures/     # atteso: 70 pass
```

Non richiedono rete: verificano le guardie che impediscono al seeder di puntare a un progetto diverso da `fanta-youpong-beta`.

---

## Backend (`gestfyp`)

Dal worktree del backend:

```powershell
cd functions
npm ci
npm run lint             # atteso: nessun output (0 errori)
npm test                 # atteso: 147 pass
npm run test:emulator    # atteso: 62 pass — richiede Java 21
```

`test:emulator` avvia l'emulatore Firestore su `demo-fyp`: un progetto finto, mai uno reale.

> **Se `npm run lint` mostra migliaia di errori `linebreak-style`** il checkout ha materializzato CRLF. Il `.gitattributes` forza `eol=lf`; per riallineare un worktree già esistente:
> ```powershell
> git rm --cached -r . ; git reset --hard
> ```
> Farlo **solo** con working tree pulito: `reset --hard` scarta le modifiche non committate.

---

## Build Android

### Debug (non richiede keystore)

```powershell
flutter build apk --debug --flavor beta --dart-define=FYP_ENV=beta
```

### Release (richiede `android/key.properties`)

```powershell
.\scripts\build-beta.ps1           # beta: APK      (com.mav.fyp.beta)
.\scripts\build-beta.ps1 -Bundle   # beta: APK + App Bundle
.\scripts\build-prod.ps1 -Bundle   # prod: APK + App Bundle per Play Console (com.mav.fyp)
```

Entrambi sono involucri di `scripts/build-release.ps1`, che contiene tutta la logica: esistono perché il comando da digitare non contenga il flavor. Passano anche `-PfypAppLinkHost=fantayoupong.it` (parametro `-AppLinkHost`), l'host degli App Links deciso il 2026-09-07 (issue #46, `docs/app-links-contract.md`).

**Non costruire la release a mano**, e in particolare non lanciare `flutter build apk` senza `flutter clean`.

#### L'AAB per Play si costruisce in CI, non sul portatile

Gli script sopra restano la via locale, ma **l'artefatto da caricare su Play
Console lo produce GitHub Actions**: workflow `Release Android`
(`.github/workflows/release-android.yml`), avviato a mano con
`workflow_dispatch` scegliendo il flavor.

Il motivo è che gli script dipendono da una macchina sola — quel keystore,
quel Flutter, quell'albero — e un binario firmato non deve dipendere da chi lo
ha costruito. Il workflow fa le stesse cose, dallo stesso commit, incidendo la
stessa targa `GIT_SHA`, ma su un runner pulito e con un log che chiunque può
rileggere.

**Non distribuisce niente**: l'AAB finisce fra gli artefatti del run (30
giorni) e da lì si carica a mano. È la stessa regola di `ci.yml` — nessun
deploy automatico.

Servono quattro segreti del repository, e senza di essi il run si ferma in
dieci secondi dicendo quali mancano:

I quattro valori sono gli stessi che stanno in `android/key.properties`, e
**quel file è la fonte**: non fidarsi di un nome di keystore scritto in un
documento, nemmeno di questo. Il percorso della chiave si legge da lì:

```powershell
Select-String -Path android\key.properties -Pattern '^storeFile'
```

| Segreto | Da dove |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | il file indicato da `storeFile`, in base64 (comando sotto) |
| `ANDROID_KEYSTORE_PASSWORD` | `storePassword` di `key.properties` |
| `ANDROID_KEY_ALIAS` | `keyAlias` |
| `ANDROID_KEY_PASSWORD` | `keyPassword` |

```powershell
$ks = (Select-String -Path android\key.properties -Pattern '^storeFile=(.+)$').Matches.Groups[1].Value
[convert]::ToBase64String([IO.File]::ReadAllBytes($ks)) | Set-Clipboard
```

Il comando ricava il percorso invece di ripeterlo, così non può puntare al
keystore sbagliato. **La prima versione di questa tabella nominava
`fyp-release.jks`, che non è la chiave configurata**: firmare con quella
produce un AAB che Play rifiuta al caricamento, cioè un errore che si scopre
in fondo al percorso.

Il keystore viene ricostruito in `$RUNNER_TEMP`, `android/key.properties` è
scritto al volo (resta gitignorato) e l'ultimo passo li cancella comunque,
anche se il job fallisce.

**Nessun offuscamento, nessun minify, nessun `--split-debug-info`**: decisione
del titolare del 2026-09-07 per la prima release — riduce il rischio di crash
da regole keep mancanti con Firebase e tiene semplice la simbolicazione con
Crashlytics appena acceso. Da rivalutare dopo la prima stagione. La
motivazione è ripetuta accanto al passo di build, che è dove qualcuno cercherà
«perché non offuschiamo».

Il 20/07/2026 si è scoperto che gli APK beta contenevano codice Dart del **19 luglio**, qualunque cosa venisse compilata. La compilazione Dart era corretta e produceva un `app.so` fresco, ma la up-to-date check di Gradle considerava aggiornati i task sulle librerie native e non lo ricopiava: nell'APK finiva un `libapp.so` fermo al 19 luglio. L'artefatto risultava nuovo sotto ogni aspetto controllato — zip del giorno, firma valida, `versionCode` giusto — perché quei metadati erano davvero aggiornati. Solo il payload non lo era.

Il sintomo osservato era un `0.0 PT` in home, corretto a HEAD da `00d87ce`, e uno `GIT_SHA` che dichiarava `3a84e11`. Quello SHA non era "derivato": era vecchio quanto il resto del payload, ed è stato l'unico indizio visibile.

Lo script quindi:

1. esegue `flutter clean` prima di ogni release — non costa nulla in pratica (149s puliti contro 157s "incrementali": quella cache non faceva risparmiare tempo, produceva artefatti sbagliati);
2. legge e incide `GIT_SHA` in un'operazione sola, e rifiuta di costruire con modifiche non committate. La vecchia procedura teneva i due passi separati (`$sha = git rev-parse ...` e poi `flutter build ... GIT_SHA=$sha`), quindi una shell riusata poteva incidere la targa di un altro commit. Non è stata la causa dell'incidente, ma porta allo stesso esito.

Per provare in locale una modifica non committata: `-AllowDirty`, che marca la targa `<sha>-dirty`. Quell'artefatto **non va dato ai tester**.

### Verifica del payload (non saltarla)

Firma e package non dicono nulla sull'età del codice Dart. L'unico controllo che l'avrebbe intercettato è cercare la targa dentro il binario:

```powershell
$apk = 'build\app\outputs\flutter-apk\app-beta-release.apk'
$sha = git rev-parse --short HEAD
if (Select-String -Path $apk -Pattern $sha -Quiet) {
  "OK: il payload contiene $sha"
} else {
  "STOP: l'APK non contiene $sha. Payload stantio, non distribuire."
}
```

La ricerca funziona perché `libapp.so` è memorizzato non compresso dentro l'APK, quindi la targa è leggibile come testo. Se un domani cambiasse la compressione delle librerie native, questo controllo darebbe un falso "STOP": in quel caso estrarre `lib/arm64-v8a/libapp.so` e cercare lì.

**Non omettere mai né il flavor né il define.** Non è più solo una raccomandazione: una combinazione incoerente fa fallire l'app all'avvio, prima di inizializzare Firebase. Era il difetto BLK-02 — `--flavor beta` da solo produceva un'app marchiata "FYP Beta" che scriveva in **produzione**.

Senza `android/key.properties` la build release **fallisce di proposito**: non esiste più il fallback silenzioso alla firma debug, che produceva un artefatto non distribuibile. Verificato il 2026-09-07 con `flutter build apk --release --flavor prod --dart-define=FYP_ENV=prod` senza keystore:

```
Build release rifiutata: android/key.properties non trovato.
La firma debug NON e' un fallback valido per una release: ...
```

Lo stesso gate rifiuta una release con l'host degli App Links vuoto o assente (`-PfypAppLinkHost=`), e riporta **tutti i motivi insieme** — keystore e host — in un unico rapporto, così la CI (che non ha il keystore) verifica anche il gate dell'host. Con il predefinito di `android/gradle.properties` quel ramo scatta solo se qualcuno svuota la property.

### Verifica della firma

```powershell
$apksigner = 'C:\Users\gabri\AppData\Local\Android\sdk\build-tools\36.1.0\apksigner.bat'
& $apksigner verify --print-certs build\app\outputs\flutter-apk\app-beta-release.apk
```

Atteso: `CN=FantaYouPong, OU=FYP, ...`. Se leggi `CN=Android Debug, O=Android, C=US` l'artefatto **non è distribuibile**: non installarlo e non condividerlo.

### Metadati dell'APK

```powershell
$aapt = 'C:\Users\gabri\AppData\Local\Android\sdk\build-tools\36.1.0\aapt2.exe'
& $aapt dump badging build\app\outputs\flutter-apk\app-beta-release.apk |
  Select-String -Pattern '^package|application-label:'
```

Atteso: `package: name='com.mav.fyp.beta'`, `application-label:'FYP Beta'`.

---

## Esecuzione su device

```powershell
$adb = 'C:\Users\gabri\AppData\Local\Android\sdk\platform-tools\adb.exe'
& $adb devices -l
flutter devices
```

`adb` non è nel PATH: usare il percorso completo o aggiungerlo alla sessione.

```powershell
flutter run -d <seriale> --flavor beta --dart-define=FYP_ENV=beta
```

**Prima di qualunque login o scrittura**, aprire **Profilo → Versione** e verificare:

- `ambiente beta`;
- `progetto fanta-youpong-beta`;
- nome app `FYP Beta`, package `com.mav.fyp.beta`.

Se il progetto non è quello atteso, **fermarsi** e non autenticarsi.

### Contro gli emulatori (preferito per i test distruttivi)

Dal worktree GestFYP:

```powershell
start-emulators.cmd
```

Poi, con un device fisico collegato:

```powershell
& $adb -s <seriale> reverse tcp:9099 tcp:9099
& $adb -s <seriale> reverse tcp:8080 tcp:8080
& $adb -s <seriale> reverse tcp:5001 tcp:5001
& $adb -s <seriale> reverse tcp:9199 tcp:9199

flutter run -d <seriale> --flavor beta `
  --dart-define=FYP_ENV=beta `
  --dart-define=USE_FIREBASE_EMULATORS=true `
  --dart-define=FIREBASE_EMULATOR_HOST=0.0.0.0
```

Con l'Android Emulator usare `FIREBASE_EMULATOR_HOST=10.0.2.2` e nessun `adb reverse`.

Gli emulatori sono ammessi **solo** con `FYP_ENV=beta`: con `prod` la app si rifiuta di partire, perché inizializzerebbe le opzioni di produzione prima di reindirizzare.

---

## Log

```powershell
flutter logs -d <seriale>

& $adb -s <seriale> logcat -c
& $adb -s <seriale> logcat -v time |
  Select-String -Pattern 'flutter|FYP|Firebase|Firestore|Functions|Crashlytics|AndroidRuntime|FATAL'
```

All'avvio l'app stampa `FYP: ambiente=<env> projectId=<id>`: è la conferma più rapida di dove sta scrivendo.

---

## Ricompilazione completa

Necessaria dopo modifiche a plugin, Gradle, Manifest, flavor, `google-services.json`, FirebaseOptions o codice nativo:

```powershell
flutter clean
flutter pub get
flutter run -d <seriale> --flavor beta --dart-define=FYP_ENV=beta
```

---

## Piattaforme non supportate

La beta è **Android-only**. `FYP_ENV=beta` su web, iOS, macOS, Windows o Linux fallisce con un messaggio esplicito invece di ripiegare su produzione.

---

## Deploy

**Non incluso in questi comandi.** Il deploy su Firebase richiede autorizzazione esplicita e passa sempre da `--project fanta-youpong-beta`. `.firebaserc` non ha più un alias `default`: un `firebase deploy` senza `--project` fallisce di proposito.
