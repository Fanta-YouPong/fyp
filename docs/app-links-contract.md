# Contratto di associazione di dominio — inviti alle leghe private

Questo documento descrive **cosa il sito deve servire** perché un link
d'invito apra l'app invece del browser. Non modifica il sito: i due file di
associazione e la rotta `/invito/<token>` appartengono al repository del sito,
e vanno creati là.

Qui c'è solo il lato app: cosa è già configurato, cosa manca, e quali valori
**non sono ricavabili da questo repository** e vanno forniti a mano.

---

## 1. Identificativi reali (verificati in questo repository)

| Cosa | Valore | Dove è definito |
|---|---|---|
| Package Android (prod) | `com.mav.fyp` | `android/app/build.gradle.kts` → `applicationId` |
| Package Android (beta) | `com.mav.fyp.beta` | stesso file, `productFlavors.beta.applicationIdSuffix = ".beta"` |
| Bundle ID iOS | `com.mav.fyp` | `ios/Runner.xcodeproj/project.pbxproj` → `PRODUCT_BUNDLE_IDENTIFIER` |
| Percorso dell'invito | `/invito/<token>` | `kInvitePathPrefix` in `lib/core/services/invite_link.dart` |
| Schema proprietario | `fyp://invite/<token>` | `AndroidManifest.xml`, `Info.plist` |

**Le due varianti Android sono package diversi.** Se prod e beta devono aprire
lo stesso dominio, `assetlinks.json` deve elencarli **entrambi**, ciascuno con
le impronte del proprio certificato di firma. Se invece la beta userà un
dominio separato, si passa un host diverso alla sua build (vedi §4) e ogni
dominio serve solo il proprio.

---

## 2. Valori che NON sono in questo repository

Vanno recuperati fuori e inseriti a mano. **Non sono stati inventati.**

| Valore | Perché manca | Dove si trova |
|---|---|---|
| **SHA-256 del certificato di rilascio Android** | `android/key.properties` è gitignorato e il keystore sta fuori dal repository — qui non esiste | `keytool -list -v -keystore <keystore> -alias <alias>` |
| **SHA-256 di Play App Signing** | Se l'app è distribuita dal Play Store, Google **rifirma** l'artefatto: l'impronta che conta è la sua, non quella del keystore di caricamento | Play Console → *Test and release* → *App integrity* → *App signing key certificate* |
| **Dominio di produzione** | Non è deciso in nessuno dei repository ispezionati | decisione di prodotto |

> **L'Apple Team ID non è in questo elenco, ed è una correzione.** Ci stava,
> con la motivazione «`DEVELOPMENT_TEAM` non è impostato in `project.pbxproj`».
> L'osservazione è vera — quella chiave davvero non c'è — ma la conclusione no:
> il valore `TH3W7L75QT` **è** in questo repository, cablato nel gate dei
> profili di `.github/workflows/core-002-ios-physical.yml` (righe 586-591) e
> citato in `docs/release/APPLE_READINESS.md`. Non va recuperato da nessuna
> parte: va semmai deciso se scriverlo anche nel progetto Xcode, ed è una
> scelta diversa (la firma di quella pipeline è manuale e il team lo inietta
> lei).

> Se l'app passa dal Play Store servono **due** impronte in `assetlinks.json`:
> quella di Play App Signing (con cui gli utenti ricevono davvero l'app) e
> quella del keystore di caricamento (per gli APK installati a mano). Metterne
> una sola è il modo più comune di far fallire la verifica solo in produzione.

---

## 3. File che il sito deve servire

### 3.1 `/.well-known/assetlinks.json` (Android)

```json
[
  {
    "relation": ["delegate_permission/common.handle_all_urls"],
    "target": {
      "namespace": "android_app",
      "package_name": "com.mav.fyp",
      "sha256_cert_fingerprints": [
        "<SHA-256 DI PLAY APP SIGNING>",
        "<SHA-256 DEL KEYSTORE DI CARICAMENTO>"
      ]
    }
  },
  {
    "relation": ["delegate_permission/common.handle_all_urls"],
    "target": {
      "namespace": "android_app",
      "package_name": "com.mav.fyp.beta",
      "sha256_cert_fingerprints": ["<SHA-256 DELLA FIRMA BETA>"]
    }
  }
]
```

Requisiti di servizio, tutti verificati da Android:

- **HTTPS obbligatorio**, con certificato valido. Niente autofirmati.
- `Content-Type: application/json`. Un `text/plain` fa fallire la verifica.
- **Nessun redirect**, nemmeno da `http` a `https` o da apex a `www`: il file
  deve rispondere `200` direttamente sull'host dichiarato nell'intent-filter.
- Raggiungibile **senza autenticazione, senza cookie e senza User-Agent
  particolari**: a scaricarlo è Google, non un browser dell'utente.
- Il blocco `beta` va omesso se la beta non usa questo dominio.

Verifica dopo la pubblicazione:

```bash
curl -sI https://<dominio>/.well-known/assetlinks.json
```

### 3.2 `/.well-known/apple-app-site-association` (iOS)

```json
{
  "applinks": {
    "apps": [],
    "details": [
      {
        "appID": "<TEAM_ID>.com.mav.fyp",
        "paths": ["/invito/*"]
      }
    ]
  }
}
```

Requisiti di servizio:

- **Nessuna estensione `.json` nel nome del file.** Il percorso è esattamente
  `/.well-known/apple-app-site-association`.
- `Content-Type: application/json`.
- **HTTPS senza redirect**, come sopra.
- **Non firmato** (il formato CMS firmato non serve da iOS 9).
- `paths` limitato a `/invito/*`: dare `*` all'app significherebbe che ogni
  pagina del sito prova ad aprirla, homepage compresa.

> Con il formato più recente si può usare `components` al posto di `paths`;
> `paths` è ancora supportato ed è sufficiente qui.

---

## 4. Cosa è già pronto lato app

**Android** — `android/app/src/main/AndroidManifest.xml` dichiara l'App Link:

```xml
<intent-filter android:autoVerify="true">
    <action android:name="android.intent.action.VIEW"/>
    <category android:name="android.intent.category.DEFAULT"/>
    <category android:name="android.intent.category.BROWSABLE"/>
    <data android:scheme="https"
          android:host="${fypAppLinkHost}"
          android:pathPrefix="/invito"/>
</intent-filter>
```

L'host arriva dalla build:

```bash
flutter build apk --release --flavor prod -PfypAppLinkHost=<dominio>
```

Il predefinito è `applinks.invalid` — TLD riservato da RFC 2606, che nessun
registro delega. Una build **release** senza `-PfypAppLinkHost` viene
**rifiutata**, con lo stesso fail-closed del keystore.

**iOS** — `ios/Runner/Runner.entitlements` dichiara
`applinks:$(FYP_APPLINK_HOST)`; il valore sta in
`ios/Flutter/AppLinks.xcconfig` e ha lo stesso predefinito riservato.

**Lo schema `fyp://invite/<token>` resta e non dipende da tutto questo.** È il
ripiego che funziona senza alcuna associazione di dominio.

---

## 5. Handoff `/invito/<token>` — cosa deve fare la pagina web

L'app riconosce **tre** forme dello stesso token, tutte già implementate e
coperte da test (`inviteIdFromUri`):

| Forma | Quando serve |
|---|---|
| `https://<dominio>/invito/<token>` | il link che gira nelle chat |
| `fyp://invite/<token>` | ripiego senza associazione di dominio |
| `?invite=<token>` su qualsiasi rotta | ritorno dal web quando la rotta è già occupata (es. dopo un pagamento) |

Il token è **base64url** (`A–Z a–z 0–9 - _`), 16–64 caratteri. Va passato
**così com'è**: niente re-encoding, niente lowercase, niente normalizzazione.
Il `-` e il `_` sono significativi.

Regole che la landing deve rispettare:

1. **Il token non autorizza niente.** È un identificatore opaco. Chi può
   entrare lo decide `resolveLeagueInvite` / `joinLeague`, sul server, in
   transazione. La pagina web non deve dedurre nulla dal token né trattarlo
   come prova di qualcosa.
2. **Non metterlo in un redirect verso un host di terzi**, e non accettare un
   host di destinazione da query string: sarebbe un open redirect con un
   identificatore attaccato.
3. **Preservarlo attraverso onboarding e pagamento.** L'app lo conserva già su
   disco per 7 giorni (`PendingInviteCoordinator`), quindi al ritorno lo
   ritrova da sola; ma se il giro passa dal web, il token deve arrivare in
   fondo. Al ritorno basta una qualsiasi delle tre forme sopra.
4. **Non trattarlo come segreto pubblicabile.** Non finisca in analytics, log
   di accesso condivisi o URL di terze parti: chi lo conosce può usarlo.

Chi apre il link senza avere l'app installata deve poter comunque vedere di
quale lega si tratta e installare l'app: la verifica dell'App Link fallisce in
modo innocuo e il browser mostra la pagina.

---

## 6. Ordine di attivazione (conta)

1. Il sito pubblica **prima** i due file, sul dominio definitivo.
2. Si verifica che rispondano `200`, `application/json`, senza redirect.
3. **Solo dopo** si costruiscono gli artefatti con l'host reale.

Invertire l'ordine ha un costo asimmetrico: iOS mette in cache l'esito
negativo dell'associazione, e recuperare richiede una reinstallazione. Su
Android la verifica si può forzare con:

```bash
adb shell pm verify-app-links --re-verify com.mav.fyp
```

Stato della verifica su un dispositivo:

```bash
adb shell pm get-app-links com.mav.fyp
```

---

## 7. Prova locale senza dominio di produzione

Per collaudare il flusso serve un host reale che serva `assetlinks.json`. Per
una build **debug** l'impronta è quella del keystore di debug, che non è
materiale di produzione (password nota `android`):

```
SHA256: 15:62:13:99:DB:F6:CD:10:B2:83:80:57:6C:67:DB:69:09:A5:45:3F:31:E5:6C:9A:5C:09:0C:C0:D9:AC:D4:FE
```

Va usata **solo** in un `assetlinks.json` di collaudo, mai in produzione: è la
chiave di debug condivisa da tutte le installazioni Android della macchina.

Senza dominio si collauda comunque il resto del percorso con lo schema
proprietario:

```bash
adb shell am start -a android.intent.action.VIEW -d "fyp://invite/<token>"
```
