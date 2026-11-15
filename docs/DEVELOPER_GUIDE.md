# DEVELOPER_GUIDE — fyp (app giocatori)

Come si lavora su questo repo, da zero al device.

Per capire *cosa* sia il sistema: [AI_CONTEXT.md](AI_CONTEXT.md).
Per le convenzioni di scrittura del codice: [CLAUDE.md](../CLAUDE.md).

---

## 1. Cosa serve installato

Flutter 3.44+ e l'SDK Android. Nient'altro: il backend sta in **gestfyp**, e da
qui non si distribuisce nulla di Firebase.

```bash
flutter pub get
```

---

## 2. Ambienti — la trappola numero uno

Esistono due app distinte, che convivono sullo stesso telefono:

| Flavor | Application id | Progetto Firebase |
|---|---|---|
| `prod` | `com.mav.fyp` | `fanta-youpong` — **produzione** |
| `beta` | `com.mav.fyp.beta` | `fanta-youpong-beta` |

**Il build di default punta a produzione.** Per il collaudo si usa **sempre**:

```bash
flutter build apk --debug --flavor beta --dart-define=FYP_ENV=beta
```

Se ti ritrovi a guardare dati che non riconosci, la prima ipotesi è che stai
usando la build sbagliata.

---

## 3. Eseguire i test

```bash
flutter analyze                                    # deve restare a zero
dart format --output=none --set-exit-if-changed .  # gate di CI
flutter test                                       # 1328 test (2026-09-10)
```

Il test sul CSV FITeT reale si auto-salta quando il file non c'è (in CI).

---

## 4. Sviluppo con gli emulatori

Il backend gira dal repo **gestfyp**. Da lì si avviano gli emulatori, sul
progetto `demo-fyp` (lo stesso dei test delle Functions):

```bash
# nel repo gestfyp
start-emulators.cmd --project demo-fyp
```

Da qui ci si collega:

```bash
flutter run -d web-server --web-port=4444 \
  --dart-define=USE_FIREBASE_EMULATORS=true
```

e si apre `http://localhost:4444`. Niente `FYP_ENV`: sul web gli emulatori
hanno un ambiente loro (`emulatore`), con le opzioni Firebase fittizie del
progetto `demo-fyp`. Le opzioni di produzione non vengono mai inizializzate, e
il prefisso `demo-` impedisce all'SDK qualsiasi contatto con Google: è la
stessa soluzione della console gestfyp. Se gli emulatori girano su un altro
progetto l'app parte lo stesso, ma legge un Firestore vuoto.

La build debug web è lenta: il primo caricamento della pagina può richiedere
un paio di minuti, e fino ad allora la pagina resta blu senza alcun messaggio.

**Android contro gli emulatori** resta legato alla beta (BLK-02: il flavor è
la fonte canonica dell'ambiente):

```bash
flutter run --flavor beta --dart-define=FYP_ENV=beta \
  --dart-define=USE_FIREBASE_EMULATORS=true \
  --dart-define=FIREBASE_EMULATOR_HOST=10.0.2.2
```

`10.0.2.2` è il PC visto dall'emulatore Android.

---

## 5. Come è organizzato

```
lib/
  core/
    constants/     fyp_rules.dart (SPECCHIO del server), backend.dart (regione)
    models/        schieramento_window.dart e i modelli dati
    router/        app_router.dart — resolveRedirect() è puro e testato
    services/      scores_repository.dart è l'UNICA fonte dei punteggi
    theme/         token, colori semantici, score_colors.dart
    widgets/       componenti condivisi
  features/
    auth  signup  activation  onboarding  home  team  market  leaderboard
    profile  calendar  scores  top_players  leagues  notifications  bootstrap
```

`auth` è solo accesso e password dimenticata. L'ingresso di chi non ha ancora
una password è `signup` (`/iscriviti`: email → codice a 6 cifre → sessione →
password), e la creazione del profilo di gioco è `activation` (`/attivazione`,
dove si arriva solo dalla guardia). Non esiste una registrazione pubblica:
`createUserWithEmailAndPassword` non compare nel client, e un test lo pretende
(`test/signup/signup_contract_test.dart`).

**Regole che tengono insieme il repo** (dettagli in CLAUDE.md):
niente `BuildContext` attraverso gap async; stream Firestore creati una sola
volta, mai in `build`; niente accessi Firestore diretti dalle pagine — si passa
da servizi o BLoC; niente business logic nei widget.

---

## 6. Installare sul device

```bash
adb devices                       # se la lista è vuota: adb kill-server && adb start-server
flutter build apk --debug --flavor beta --dart-define=FYP_ENV=beta
adb install -r build/app/outputs/flutter-apk/app-beta-debug.apk
```

`-r` conserva i dati dell'app, quindi la sessione resta aperta.

**Prima di dichiarare che una modifica funziona**, controlla la data del build
installato:

```bash
adb shell dumpsys package com.mav.fyp.beta | grep lastUpdateTime
```

Non è zelo: una sessione di collaudo è già stata dichiarata riuscita su un APK
di tre giorni prima, che non conteneva nessuna delle modifiche in esame.

---

Prima di usare un Android App Bundle per collaudo o revisione, verifica
package, versione, firma, commit incorporato e allineamento nativo con
`scripts/verify-release-aab.py`. Il workflow Release Android esegue
gli stessi controlli sul bundle da distribuire. Confronta inoltre l'impronta
del certificato di upload con Play Console e prova un'installazione tramite
il canale di test su Android con pagine da 16 KiB.

Per la migrazione ad AGP 9 e Kotlin integrato, aggiorna prima Flutter
almeno alla 3.47 e verifica la compatibilità dei plugin Firebase, notifiche
e condivisione. Prova le due varianti firmabili e l'avvio su Android minimo
e recente prima di aggiornare la toolchain di release.
[Guida Flutter](https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin).

## 7. Scrivere un test che prova qualcosa

Due criteri, imparati sul campo:

**Il valore d'esempio deve poter distinguere.** Se stai verificando che una
schermata mostri il punteggio letto dai dati invece di una costante scritta a
mano, usa un valore **diverso** da quella costante. Con 44 contro 44 le due
versioni sono indistinguibili — ed è esattamente per questo che il difetto è
sopravvissuto.

**Inietta le dipendenze.** Le pagine che costruiscono da sé `ScoresRepository` o
leggono `FirebaseFirestore.instance` non sono montabili in un widget test, e
restano scoperte. Il pattern del repo è un parametro opzionale nel costruttore
con risoluzione pigra:

```dart
late final Servizio _s = widget.servizio ?? Servizio();
```

Per Firestore si usa `fake_cloud_firestore`.

---

## 8. Prima di aprire una PR

- [ ] `flutter analyze`, `dart format` e `flutter test` verdi
- [ ] nessun file di regole, indici o target Firebase (il job `no-firebase-rules`
      fallisce, ed è voluto)
- [ ] se hai cambiato un vincolo di gioco: **verifica che il server sia
      d'accordo**. `FypRules` è uno specchio, non l'originale
- [ ] nessun `Colors.*` o `Color(0x…)` diretto nelle schermate migrate
- [ ] il messaggio di commit spiega **perché**, non cosa mostra già il diff

---

## 9. Quando qualcosa non torna

| Sintomo | Dove guardare |
|---|---|
| `permission-denied` salvando il profilo | il campo non è nella allowlist delle rules (`userClientKeys`, in **gestfyp**) |
| La classifica è vuota o negata | si legge `classifiche/*/entries`, non `users` |
| «Formazione bloccata» fuori orario | `finestraSchieramento()` + `config/season.deadlineMinutes` |
| Regolamento/privacy dicono «non pubblicato» | è corretto: il testo sta in `config/documenti` su Firestore |
| Una callable risponde `not-found` | regione sbagliata: dev'essere `us-east1` |
| Dati che non riconosci | build senza `--flavor beta`: stai guardando produzione |

---

## 10. Cosa NON è ancora testabile, e perché

`ProfilePage` non è montabile in un widget test. Il blocco è
`NotificationsProfileSection`: costruisce `NotificationPermissionService`, che
ricade su `FirebaseMessaging.instance`, e richiede un `NotificationsScope` nel
tree. Il disaccoppiamento è **iniziato** — `NotificationBell` accetta un
`FirebaseAuth`, `ProfilePage` accetta `DocumentiService` e i due servizi delle
notifiche, che a loro volta erano già iniettabili — ma manca l'ultimo tratto:
un doppio di `FirebaseMessaging` e uno `Scope` di prova.

Chi ci mette mano parta da lì. Le stesse pagine restano scoperte: `LoginPage`,
`CalendarPage`, `HomeDashboard`. (`RegisterPage` non esiste più: l'iscrizione
con il codice, `SignupPage`, ha i suoi widget test in `test/signup/`.)
