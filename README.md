# FantaYouPong (FYP)

App Flutter per gli **utenti finali** del FantaYouPong, il fantasy del
tennistavolo italiano: iscrizione con il codice ricevuto via email,
costruzione della rosa, formazione, classifiche.

Non esiste una registrazione pubblica: l'account nasce sul sito, e l'app lo
apre solo a chi dimostra di ricevere posta a quell'indirizzo (schermata
**Iscriviti**, callable `requestSignupCode` / `verifySignupCode` in GestFYP).

- **Backend e amministrazione** vivono nel repo **GestFYP** (Cloud Functions,
  security rules, indici, schema dati, strumenti admin): questo repo consuma
  quel contratto e **non contiene logica amministrativa**.
- Progetto Firebase condiviso: `fanta-youpong` (regione functions: `us-east1`).

> ⚠️ **Le Firestore Rules non stanno qui.** L'unica copia distribuibile è
> `gestfyp/firestore.rules`. Questo repo ne ha ospitato una copia fino al
> 21/07/2026: era rimasta indietro rispetto all'originale e, una volta
> distribuita, ha reso i profili utente leggibili da chiunque fosse
> autenticato e ha tolto l'accesso alla classifica, che nella copia non
> esisteva. Due file per la stessa cosa significano che uno dei due è
> sbagliato senza che nessuno se ne accorga.
>
> Non reintrodurre `firestore.rules`, `firestore.indexes.json` né una sezione
> `firestore` in `firebase.json`: il job `no-firebase-rules` della CI fallisce
> apposta. Per modificare le regole si lavora in GestFYP.

## Sviluppo

```bash
flutter pub get
flutter analyze
flutter test
flutter run            # contro la PRODUZIONE (attenzione)
```

### Verifiche in locale (senza toccare la produzione)

Gli emulatori si avviano **dal repo GestFYP** (possiede `firebase.json`,
rules e functions):

```bash
# nel repo GestFYP
start-emulators.cmd --project demo-fyp
```

Poi l'app si collega agli emulatori con:

```bash
flutter run -d chrome --dart-define=USE_FIREBASE_EMULATORS=true
# su emulatore Android serve la beta (BLK-02); il localhost del PC è 10.0.2.2:
flutter run --flavor beta --dart-define=FYP_ENV=beta --dart-define=USE_FIREBASE_EMULATORS=true --dart-define=FIREBASE_EMULATOR_HOST=10.0.2.2
```

Sul web l'app usa le opzioni fittizie del progetto `demo-fyp`: nessuna
connessione verso la produzione (dettagli in `docs/DEVELOPER_GUIDE.md` §4).

> Nota prestazioni: `flutter run` è una build di DEBUG, sul web molto più
> lenta del prodotto finale. Per giudicare la velocità reale usare
> `flutter run -d chrome --release --dart-define=USE_FIREBASE_EMULATORS=true`.

## Firma release Android

`android/key.properties` (gitignorato) punta al keystore in
`C:\Users\gabri\FYPUSer\keystore\fyp-release.jks`.
⚠️ **Fai il backup di keystore e password**: se si perdono non sarà più
possibile aggiornare l'app sul Play Store.

Senza `key.properties` la build release **fallisce** (`Build release
rifiutata: android/key.properties non trovato`): non esiste alcun fallback
alla firma debug, perché produrrebbe un artefatto non distribuibile e non
installabile sopra una release firmata. Lo stesso rapporto elenca anche
l'host degli App Links se manca (predefinito `fantayoupong.it` in
`android/gradle.properties`). Debug e profile si costruiscono senza keystore.

La release si costruisce con gli script, non a mano:

```powershell
.\scripts\build-prod.ps1 -Bundle   # Play Console: com.mav.fyp
.\scripts\build-beta.ps1           # tester:       com.mav.fyp.beta
```

Dettagli e verifiche dell'artefatto in [TESTING.md](TESTING.md).
