# Pubblicazione su App Store — stato e lavoro residuo

**Aggiornato:** 2026-09-13 (prima build su TestFlight) · prima stesura 2026-08-25

> **Stato al 2026-09-13.** La build **2.0.0 (219)** e' firmata, caricata ed elaborata su
> TestFlight (Codemagic, #84): §2.1 e §2.3 sono chiuse, §3bis.4 e §3.3 superate.
> Procedura, pezzi della firma e scadenze stanno in [`docs/RELEASE_IOS.md`](../RELEASE_IOS.md);
> questo file resta l'elenco di cio' che manca per la **revisione App Store**.

Questo file dice tre cose, separate perché si risolvono in posti diversi: cosa
è stato **corretto nel repo**, cosa richiede **un Mac o l'account Apple**, e
cosa richiede una **decisione di prodotto**.

Ogni riga è stata verificata leggendo il codice, non per memoria. Dove non ho
potuto verificare, lo dichiaro.

---

## 1 · Corretto in questo repo

| # | Che cosa | Dove | Perché contava |
|---|---|---|---|
| 1 | **Notifiche locali su iOS**: aggiunte `DarwinInitializationSettings` e `DarwinNotificationDetails` | `lib/features/notifications/services/local_notification_service.dart` | Senza, `initialize()` **lancia sempre** su iOS. L'eccezione risaliva a `main.dart`, che chiama `init()` senza `await`: l'intero sottosistema notifiche moriva all'avvio, in silenzio |
| 2 | **La sentinella d'inizializzazione si alza solo a fine riuscita** | `push_notification_service.dart` | Stava in cima: dopo un guasto, ogni tentativo successivo usciva subito credendo di aver già lavorato. Il difetto (1) diventava permanente per la vita del processo |
| 3 | **`aps-environment`** aggiunto come variabile (`development` in Debug, `production` in Release) | `ios/Runner/Runner.entitlements`, `ios/Flutter/*.xcconfig` | Mancava del tutto, e il commento che ne spiegava l'assenza era **falso**. L'app chiedeva il permesso di notifica e poi non poteva riceverne nessuna |
| 4 | **Token APNs distinto dagli altri guasti** (`PushTokenIndisponibile`) | `push_notification_service.dart`, `notifications_settings_cubit.dart` | Su iOS FCM non emette token finché APNs non consegna il suo. L'utente leggeva «Riprova», che è un consiglio inutile: riprovare non cambia nulla |
| 5 | **`ITSAppUsesNonExemptEncryption = false`** | `ios/Runner/Info.plist` | Senza, **ogni** caricamento resta in «Missing Compliance» finché qualcuno non risponde a mano al questionario |
| 6 | **`FirebaseCrashlyticsCollectionEnabled = false`** | `ios/Runner/Info.plist` | Su Apple l'assenza della chiave significa raccolta **attiva**: una build di produzione avrebbe inviato crash — il contrario di quanto dichiara `main.dart` — e senza simbolicazione |
| 7 | **Icone iOS senza canale alfa** | `flutter_launcher_icons.yaml` + 21 PNG rigenerati | ITMS-90717: App Store Connect rifiuta l'icona 1024×1024 con canale alfa. Verificato leggendo il colour type dell'IHDR: era `6` (RGBA) su tutte e 21, ora è `2` |
| 8 | **App Check non blocca più l'avvio** | `lib/features/bootstrap/startup.dart` | È monitoring: se App Attest fallisce (capability assente, dispositivo non idoneo) l'app finiva sulla schermata d'errore d'avvio |
| 9 | **Canale `fyp/notifications` anche su iOS** | `ios/Runner/AppDelegate.swift` | Esisteva solo su Android: «Apri impostazioni» non faceva nulla e non lo diceva |
| 10 | **Condivisione ancorata** (`sharePositionOrigin`) e con ripiego visibile | `lib/features/leagues/league_detail_page.dart` | Su iPad/macOS il plugin **rifiuta** la chiamata senza ancora: il foglio non si apriva e nessuno se ne accorgeva, perché quel `Future` non era atteso |
| 11 | **Solo iPhone** (`TARGETED_DEVICE_FAMILY = 1`) | `ios/Runner.xcodeproj/project.pbxproj` | Vedi §3.1: è una decisione, ed è reversibile in una riga |
| 12 | **Versione `1.0.0+3`** | `pubspec.yaml` | Era `0.1.0+2`. Il `+3` è strettamente maggiore del `versionCode 2` già costruito per la beta (`docs/beta/beta-release-manifest.json`), quindi monotòno su entrambi gli store |
| 14 | **Manifesto della privacy** creato e **registrato nel target** | `ios/Runner/PrivacyInfo.xcprivacy`, 4 inserimenti in `ios/Runner.xcodeproj/project.pbxproj` | Obbligatorio da maggio 2024: senza, il caricamento si ferma con ITMS-91061. Mancava del tutto, e non lo aggiungono né `flutter` né `pod install`. Il modo in cui questa cosa fallisce in silenzio è il file presente ma non registrato: allora resta nella cartella e non entra nell'app. `test/core_002_ios_pre_macos_gate_test.dart` verifica entrambe le metà, compresa la riga nella fase Resources |
| 13 | **Segnalazione, blocco e supporto raggiungibile** | `lib/core/widgets/report_sheet.dart`, `lib/core/moderation/`, `lib/core/widgets/support_dialog.dart` | Linea guida 1.2: servono un modo per segnalare, uno per bloccare e un contatto pubblicato. Vedi §4 |
| 15 | **Firma dell'archive nel progetto**: `CODE_SIGN_STYLE = Automatic` e `DEVELOPMENT_TEAM = TH3W7L75QT` sulle tre configurazioni del target Runner; tolta `CODE_SIGN_IDENTITY[sdk=iphoneos*] = "iPhone Developer"` dal livello di progetto | `ios/Runner.xcodeproj/project.pbxproj` | Il Team ID esisteva solo sulla riga di comando di `core-002-ios-physical.yml`, che firma in *development* per gli XCTest. `flutter build ipa --release` non sapeva con che identità archiviare, e l'identità forzata dal progetto valeva anche in Release: l'archive sarebbe nato firmato per lo sviluppo e App Store Connect lo rifiuta al caricamento. Fissato da `test/ios_release_signing_gate_test.dart` |
| 16 | **Lingua dichiarata del progetto** portata a `it`, con `it` fra le `knownRegions` | `ios/Runner.xcodeproj/project.pbxproj` | `CFBundleDevelopmentRegion` vale `$(DEVELOPMENT_LANGUAGE)`, che viene da lì: con `en` la scheda su App Store nasceva con la lingua primaria sbagliata e le descrizioni d'uso che il revisore legge — in italiano — risultavano dichiarate come inglesi |

---

## 2 · Richiede un Mac o l'account Apple — non fattibile da qui

| # | Che cosa | Chi/dove | Se non si fa |
|---|---|---|---|
| 1 | ✅ **Fatto 2026-09-12/13.** **Capability Push Notifications** *e* **Associated Domains** sull'App ID `TH3W7L75QT.com.fantayoupong.ios` (**non** `com.mav.fyp`, che e' l'applicationId Android: su iOS il bundle e' quello della scheda App Store esistente), e **rigenerazione dei provisioning profile** | portale Apple Developer | La firma **fallisce** con «doesn't include the aps-environment entitlement». È un errore chiaro e bloccante — molto meglio del silenzio di prima. **Le capability sono due, non una:** `Runner.entitlements` dichiara anche `com.apple.developer.associated-domains` (per i link d'invito), e quell'entitlement va abilitato sull'App ID esattamente come `aps-environment`, o codesign fallisce allo stesso modo. Non era scritto qui e non è controllato dal gate CI dei profili, che verifica team, application identifier e `get_task_allow` |
| 2 | **Chiave APNs `.p8`** caricata in Firebase Console (progetto `fanta-youpong`). La chiave «FantaYouPong APNs» (`GPA28J3SDN`, 2026-09-10) esiste nell'account Apple; che sia caricata in Firebase **non e' verificato da qui**: lo dimostra solo una push ricevuta su iPhone (#47) | Firebase Console | FCM non consegna a iOS nemmeno con tutto il resto a posto. L'app iOS è già registrata: `lib/firebase_options.dart` |
| 3 | ✅ **Fatto 2026-09-13: 2.0.0 (219) su TestFlight**, firmata su Codemagic con certificato Apple Distribution e profilo App Store (entrambi scadono il 2027-09-13). La cronologia qui sotto resta per contesto. **Primo build iOS firmato e installabile** | Codemagic (macOS) | Precisato rispetto a prima, che diceva «nessuna evidenza di alcuna build iOS» ed era troppo forte. Evidenza che **esiste**: `core-002-ios-physical.yml` cita run reali su runner macOS che arrivano a `xcodebuild build-for-testing` (pilot 31962858935, 31964185164) e a una prova di codesign (31952824500). Evidenza che **non esiste**: una build firmata e installabile, o un archive. Non è mai stato eseguito `flutter build ipa`; quel workflow costruisce `-configuration Profile` per XCTest ed è ristretto a un branch di evidenza. Fino a una build firmata, tutto il resto è verificato solo staticamente |
| 4 | **Collaudo del delegate delle notifiche** | device reale | `firebase_messaging` e `flutter_local_notifications` competono per il delegate di `UNUserNotificationCenter`. Compila e sembra a posto anche quando il tap non naviga |
| 5 | **Account demo per il revisore** | App Store Connect | L'app è interamente dietro login: senza credenziali di prova il rifiuto è automatico (2.1) |
| 6 | **URL pubblico della privacy policy**, nutrition labels, classificazione per età, screenshot, descrizione, support URL | App Store Connect | Metadati obbligatori. I documenti legali esistono già **dentro** l'app (Firestore), ma ASC vuole un URL |
| 7 | **Dichiarazione di export compliance** | titolare dell'account | Il valore in `Info.plist` riflette lo stato del codice (nessuna dipendenza di cifratura). La **dichiarazione** resta di chi pubblica |

---

## 3 · Decisioni di prodotto ancora aperte

### 3.1 · iPad: escluso, ed è reversibile

`TARGETED_DEVICE_FAMILY` è stato portato da `"1,2"` a `1`.

**Perché.** L'app non è mai stata provata su iPad, e Apple collauda ciò che si
dichiara. I layout adattivi esistono (`NavigationRail` sopra i 600 px), ma
«esistono» non è «verificati»: il difetto della condivisione (§1.10) era
esattamente un guasto solo-iPad che nessuno aveva visto. Dichiarare l'iPad
significa anche doverne fornire gli screenshot.

**Come si torna indietro — non in tre righe.** Le tre righe di
`TARGETED_DEVICE_FAMILY` in `project.pbxproj` sono la parte facile. C'è anche
l'orientamento: `Info.plist` dichiara `UISupportedInterfaceOrientations~ipad`
solo verticale e **non** ha `UIRequiresFullScreen`. Un'app che si dichiara per
iPad e non rinuncia al multitasking deve reggere tutti e quattro gli
orientamenti, quindi rientrare significa decidere anche questo (o aggiungere
`UIRequiresFullScreen`), oltre a fornire gli screenshot iPad. La correzione
all'ancora di condivisione è già stata fatta, quella sì.

### 3.2 · L'abbonamento comprato fuori dall'app — il rischio maggiore

Le leghe private sono dietro un abbonamento il cui pagamento **vive sul sito**
(`invite_confirmation_page.dart`, `pending_invite_coordinator.dart`). L'app non
linka al checkout — ed è bene — ma mostra un invito ad attivarlo altrove per
sbloccare una funzione.

È l'innesco classico della linea guida **3.1.1**: o l'acquisto passa da In-App
Purchase, o va inquadrato nell'eccezione «Multiplatform Services» (3.1.3(b)),
che consente di **usare** un abbonamento comprato altrove ma vieta il richiamo
all'acquisto.

**Questa non è una decisione tecnica e non è stata presa qui.** È, a mio
giudizio, il singolo motivo di rifiuto più probabile.

### 3.3 · Cancellazione dell'account: metà è fuori da questo repo

> **Superato (2026-09-10).** La cancellazione con 30 giorni di ripensamento e' in app (#74,
> `account_deletion_service.dart`) e la cancellazione dei dati e' nel backend (gestfyp #209).
> Il testo sotto descrive lo stato del 2026-08-25.

La voce «Elimina account» esiste in-app (5.1.1(v) soddisfatta come gesto), ma
`AuthService.deleteAccount()` esegue solo `user.delete()`: cancella il record
di autenticazione, **non** il documento `users/{uid}` né la rosa. Apple legge
«eliminazione account» come record **più** dati associati.

La cancellazione dei dati è una Cloud Function in **gestfyp**.

### 3.4 · Ambiente beta su iOS: non esiste

`lib/core/constants/environment.dart` vieta `beta` fuori da Android, e
`lib/firebase_options_beta.dart` non ha opzioni iOS. Conseguenza: **ogni build
iOS punta a produzione**, e gli emulatori su iOS sono impossibili.

Va deciso se è una scelta accettata o un effetto collaterale mai discusso.
Sbloccarla richiede tre modifiche coordinate (opzioni beta iOS, guardia
d'ambiente, configurazioni Xcode) e riscrive parte di
`test/environment_guard_test.dart`.

---

## 3bis · Assenze verificate che non bloccano, ma vanno sapute

Nessuna di queste ferma la pubblicazione. Sono qui perché erano note a nessuno
e la prossima persona che apre il progetto su un Mac le incontrerà.

### 3bis.1 · `UIBackgroundModes` non c'è, e oggi è coerente

`Info.plist` non dichiara `remote-notification`. Conseguenza reale: un push
**data-only** non sveglia l'app, e
`push_background_handler.dart` lo dice già esplicitamente — i messaggi
silenziosi sono una scelta di prodotto, non una dimenticanza. Va aggiunto
**solo** se un giorno si vorranno push silenziosi; finché no, la posizione
giusta è questa riga, non la chiave.

### 3bis.2 · I link universali rivendicano un dominio che non li serve ancora

`ios/Flutter/AppLinks.xcconfig` vale `fantayoupong.it` dal 2026-09-07
(decisione registrata in `docs/app-links-contract.md`, issue #46); prima
valeva `applinks.invalid`, dominio riservato da RFC 2606. Quel dominio **non
serve ancora** `/.well-known/apple-app-site-association` (repo fyp-site,
#19): finché manca, `https://fantayoupong.it/invito/<token>` **non apre
l'app**, apre il browser. Non è un guasto — l'invito viaggia come **codice**
da incollare, non come link, e lo schema custom `fyp://` funziona. Quando il
file sarà pubblicato, iOS avrà in cache l'esito negativo: servirà una
reinstallazione dell'app per rivalutarlo.

### 3bis.3 · La lingua dichiarata era l'inglese — risolto

`project.pbxproj` aveva `developmentRegion = en` e `knownRegions = (en,
Base)`, mentre ogni stringa dell'interfaccia — comprese le descrizioni d'uso
di fotocamera e libreria che il revisore legge — è in italiano. Ora dichiara
`it` (§1). Non bloccava, ma la scheda su App Store sarebbe nata con la lingua
primaria sbagliata, e una scheda si corregge dopo la pubblicazione soltanto
con una nuova versione.

### 3bis.4 · `ios/Podfile.lock` è vecchio

> **Risolto (#77):** il lock e' stato rigenerato su un Mac, e la build 219 l'ha usato.

Elenca 16 pod e **non contiene `share_plus`**, che dal `pubspec.yaml` è una
dipendenza **diretta** con un plugin iOS suo, né `path_provider_foundation`,
che è transitivo. Il lock fu aggiunto quando quelle dipendenze non c'erano.
Conseguenza: il primo `pod install` su un Mac lo riscriverà, e il gate CI non
se ne accorge — verifica che il file sia **tracciato**, non che sia
**aggiornato**. Rigenerarlo richiede un Mac: da qui si può solo saperlo.

### 3bis.5 · Niente accesso con Google o Apple: la 4.8 non si applica

L'autenticazione è solo email e password. Non esiste nessun accesso sociale di
terze parti, quindi la linea guida **4.8** («Sign in with Apple» obbligatorio
accanto agli altri) non è applicabile. Scritto qui perché non venga sollevato
come blocco: la verifica è che in `lib/` e in `pubspec.yaml` non compaia
nessun provider OAuth.

---

## 4 · Segnalazione e blocco: cosa è stato fatto e cosa dichiara

**Fatto, senza toccare gestfyp e senza dipendenze nuove:**

- **Segnalare** un utente (dalla scheda in Classifica e dalla riga membro in
  una lega) o una lega (dalla sua testata). Motivi a **elenco chiuso**: un
  campo libero sarebbe contenuto generato dagli utenti dentro lo strumento
  nato per gestirlo. La segnalazione viene composta per intero — con
  identificativo tecnico, motivo, ambiente e commit — e messa negli appunti
  insieme all'indirizzo di supporto.
- **Bloccare**: elenco locale di `uid`, con mascheramento di nome e immagine in
  Classifica, nella scheda utente e nelle righe membro. Gestibile e
  reversibile da `Profilo → Utenti bloccati`.
- **Contatto di supporto** raggiungibile anche da un **account bloccato**:
  prima viveva solo dentro il Profilo, cioè la schermata che una persona
  bannata non può aprire. La sola persona che aveva bisogno di scrivere era
  l'unica senza voce.

**Dichiarato apertamente nella UI**: il blocco vale su **questo dispositivo**,
non rimuove nulla per gli altri, non impedisce all'altra persona di vedere il
profilo di chi blocca, e non attraversa i dispositivi.

**Se App Review chiedesse di più** — segnalazione persistita lato server, con
coda di moderazione — serve una callable e una collezione in **gestfyp**. Il
client è già pronto: `showReportSheet` produce un payload strutturato e il
dispatcher di `LeaguesService` offre già timeout, sentinella di sessione e
traduzione dell'errore.

---

## 5 · Verifiche eseguite

| Gate | Esito |
|---|---|
| `flutter analyze` | No issues found |
| `flutter test --exclude-tags golden` | **913** passati |
| `flutter test --tags golden` | 7 passati, **senza** `--update-goldens` |
| `dart format --set-exit-if-changed lib test` | pulito |
| Debito `AppColors.` fuori da `lib/core/theme/` | **592**, invariato (baseline storica 637) |
| Canale alfa nelle 21 icone iOS | 0 (letto dall'IHDR dei PNG) |
| `ios/Runner/PrivacyInfo.xcprivacy` | presente, plist valido, e registrato in tutti e quattro i punti del progetto Xcode — verificato da test |

**Non verificato, e non lo affermo:** qualunque comportamento a runtime su
iOS. Non esiste un Mac in questa postazione e `flutter build ipa` non è
eseguibile da Windows.
