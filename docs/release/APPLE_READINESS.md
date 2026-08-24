# Pubblicazione su App Store — stato e lavoro residuo

**Aggiornato:** 2026-08-24 · **Branch:** `redesign/autonomous-full-redesign`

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
| 13 | **Segnalazione, blocco e supporto raggiungibile** | `lib/core/widgets/report_sheet.dart`, `lib/core/moderation/`, `lib/core/widgets/support_dialog.dart` | Linea guida 1.2: servono un modo per segnalare, uno per bloccare e un contatto pubblicato. Vedi §4 |

---

## 2 · Richiede un Mac o l'account Apple — non fattibile da qui

| # | Che cosa | Chi/dove | Se non si fa |
|---|---|---|---|
| 1 | **Capability Push Notifications** sull'App ID `TH3W7L75QT.com.mav.fyp` e **rigenerazione dei provisioning profile** | portale Apple Developer | La firma **fallisce** con «doesn't include the aps-environment entitlement». È un errore chiaro e bloccante — molto meglio del silenzio di prima |
| 2 | **Chiave APNs `.p8`** caricata in Firebase Console (progetto `fanta-youpong`) | Firebase Console | FCM non consegna a iOS nemmeno con tutto il resto a posto. L'app iOS è già registrata: `lib/firebase_options.dart` |
| 3 | **Primo build iOS reale** | macOS + Xcode | Nel repo **non esiste evidenza di alcuna build iOS**. Esiste un `Podfile.lock` (pod risolti almeno una volta) e un workflow CI per device fisico, ma nulla dice che una build sia stata prodotta e installata. Fino a lì, tutto il resto è verificato solo staticamente |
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

**Come si torna indietro.** Tre righe in `project.pbxproj`, più un giro di
verifica su iPad. La correzione all'ancora di condivisione è già stata fatta,
quindi il rientro non richiede lavoro di codice.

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
| `flutter test --exclude-tags golden` | 889 passati |
| `flutter test --tags golden` | 7 passati, **senza** `--update-goldens` |
| `dart format --set-exit-if-changed lib test` | pulito |
| Debito `AppColors.` fuori da `lib/core/theme/` | **592**, invariato rispetto alla misura precedente (baseline storica 637) |
| Canale alfa nelle 21 icone iOS | 0 (letto dall'IHDR dei PNG) |

**Non verificato, e non lo affermo:** qualunque comportamento a runtime su
iOS. Non esiste un Mac in questa postazione e `flutter build ipa` non è
eseguibile da Windows.
