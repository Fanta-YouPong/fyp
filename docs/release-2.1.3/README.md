# FantaYouPong 2.1.3 — preparazione release

Correzioni implementate e verificate. Commit e push autorizzati dal titolare per preparare le pubblicazioni. G01 e g02 rimangono invariate; nessun ricalcolo storico fa parte del rilascio.

## Decisione finale vincolante

Il titolare ha escluso ogni ricalcolo o modifica pubblicata della giornata 2. G01 e g02 rimangono storiche: la nuova equivalenza automatica degli stranieri parte da g03 (`primaGiornataEquivalenza: 3`). Le sette associazioni confermate in chat sono conservate solo in `C:/Users/gabri/FYP/audit/g02-fix-2026-10-28/associazioni-confermate-locali.json`; non sono state scritte in produzione.

## Contenuto

- Archivio privato versionato: 595 stranieri e 9558 italiani; soglie per punti e sesso, parita inclusive, fonte e fingerprint. Il rank straniero non rinumera il listone e non cambia prezzi/disponibilita.
- Omonimi riconosciuti dalle identita dell'archivio completo, mai dai soli orari. Gli italiani fuori listone con identita ambigue ma contributo provatamente identico non bloccano il calcolo e rimangono distinti nell'audit.
- La formazione successiva si apre solo oltre la fine sportiva della precedente, anche se i risultati sono in lavorazione, rispettando apertura e deadline successive. Gli input storici sono protetti da snapshot e versioni atomiche.
- La scheda della giornata terminata e non pubblicata indica il mercoledi successivo in data italiana/Roma. Esempio: 25 ottobre -> 28 ottobre 2026.
- Incluse tutte le modifiche UX completate: skeleton ritardati, letture notifiche ottimistiche, annullamento blocchi, classifica in cache, fogli accessibili, riduzione movimento, predictive back, tap target e angoli continui. Audit completo: `docs/ux-details-audit-2026-10-28.md`.

## Verifica

- App: `flutter analyze --no-pub` senza problemi; 1885 test passati. I cinque precedenti fallimenti Home sono risolti dalla propagazione dell'orologio iniettato anche a FinestraBuilder.
- Console backend: analyze senza problemi; 606 test Flutter passati, 1 gia marcato skipped dalla suite.
- Backend: 1826 test unitari passati, ESLint senza errori.
- Emulatori: suite completa 659/659 passata; dopo la decisione finale g03, 33 test mirati di import/cutover nuovamente passati.
- Formattazione: app 463 file e console 181 file verificati; `git diff --check` pulito.
- Revisione indipendente: nessuna criticita o regressione importante confermata.
- Le date civili del calendario sono testate anche sui cambi d'ora di Roma, a cavallo d'anno, con testo al 200% e schermo da 320 px.
- Collaudo su iPhone/Android fisici ancora necessario prima del rilascio pubblico.

## Android

Play Console verificata il 28/10/2026: tutti i bundle caricati hanno codici 10, 9, 8, 6, 5, 4. Produzione attuale: 2.1.2 (10). Nuova versione predisposta: **2.1.3 (11)**, package `com.mav.fyp`.

Sono stati generati APK e AAB firmati con il keystore esistente usando la procedura del repository. Verificati package, versione, firma APK e presenza della targa nel payload AAB.

- APK locale: `build/app/outputs/flutter-apk/app-prod-release.apk`.
- AAB locale: `build/app/outputs/bundle/prodRelease/app-prod-release.aab`.
- Manifest e SHA256: `android-candidate-verification.json`.

Il primo build di collaudo e stato marcato `038c4e8-dirty`; il relativo verbale rimane in `android-candidate-verification.json`. Gli artefatti destinati agli store devono essere rigenerati dal commit approvato con `./scripts/build-prod.ps1 -Bundle`, quindi verificati per firma, versione e payload. Il verbale finale viene conservato fuori dal checkout per non sporcare il commit compilato.

## iOS

La versione commerciale proviene da pubspec: **2.1.3**; bundle invariato `com.fantayoupong.ios`. La build firmata richiede macOS/Xcode e non e producibile su questo host Windows. Il workflow esistente `codemagic.yaml` consulta App Store Connect e imposta l'ultimo build number + 1; non usare 11 come numero iOS per deduzione dal pubspec.

Il titolare ha aperto la sessione App Store Connect in Chrome. Apple mostra un accordo aggiornato che deve essere accettato dal titolare dell’account; l’automazione non accetta accordi legali. Il workflow Codemagic esistente esegue controlli, firma e caricamento TestFlight dal branch approvato; non invia una release pubblica. Registrare l’esito effettivo della build nel verbale di rilascio.

Note italiane predisposte in `novita-it.txt` per entrambi gli store. La creazione della versione 2.1.3 in App Store Connect e l'associazione della build avvengono dopo la build firmata.

## Ordine operativo rimanente

1. Usare i commit approvati app e backend. Le due codebase sono in worktree separati e non condividono dipendenze runtime. Commit/push autorizzati dal titolare in questa chat.
2. Attivare il backend/rules approvato per le giornate future prima del rilascio pubblico dell'app. **Non eseguire import, ricalcolo o pubblicazione della g02.** Controllare `saveLineup`, `adminSetUserLineup`, `adminImportRisultati`, gli ingressi della pipeline che usano snapshot, i controlli della finestra e le rules della history privata.
3. Generare AAB definitivo da commit pulito e build iOS su Mac/Codemagic, seguendo le procedure gia presenti nel repository; nessun fallback di firma.
4. Collaudare apertura dopo fine sportiva, preservazione formazione precedente, messaggio mercoledi, accessibilita/gesti e aggiornamento da 2.1.2.
5. Caricare e inviare agli store solo dopo il collaudo. Nessuna pubblicazione pubblica e inclusa nelle operazioni eseguite qui.

## Percorsi

App: `C:/Users/gabri/FYP/worktrees/fyp-ux-details` (branch `feat/ux-details-20`).
Backend: `C:/Users/gabri/FYP/worktrees/gestfyp-giornate-release` (branch `feat/giornate-stranieri-release`).
Analisi privata read-only della giornata 2: `C:/Users/gabri/FYP/audit/g02-fix-2026-10-28` (non distribuire gli export privati).
