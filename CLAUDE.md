# CLAUDE.md — fyp (FantaYouPong, app giocatori)

> **Da leggere prima, se è la tua prima volta qui**
> - [docs/AI_CONTEXT.md](docs/AI_CONTEXT.md) — cos'è il sistema, cosa è già
>   stato deciso, quali trappole sono già state pagate
> - [docs/DEVELOPER_GUIDE.md](docs/DEVELOPER_GUIDE.md) — setup, test, build sul
>   device, diagnosi dei guasti ricorrenti
>
> Questo file resta il manuale di **stile e convenzioni**: cosa scrivere e come.

## Scopo

App Flutter Android/iOS per i giocatori del fantasy del tennistavolo FantaYouPong.
Il target web esiste solo per lo sviluppo (`-d chrome` contro gli emulatori):
**non è un canale di rilascio** — nessun hosting in `firebase.json`, la CI
vieta risorse distribuibili, App Check web non attivabile.
La repo gemella **gestfyp** contiene backoffice, Cloud Functions e gestione punteggi:
non modificarla da qui, non creare dipendenze tra le due repo.

## Stack e architettura reali

- Flutter (Material 3), Dart. Dipendenze: `flutter_bloc`, `equatable`, `go_router`,
  `firebase_auth`, `cloud_firestore`, `cloud_functions`, `firebase_storage`,
  `image_picker`, `image_cropper`.
- Routing: `go_router` con `StatefulShellRoute.indexedStack` a 5 branch
  (`/home`, `/team`, `/market`, `/leaderboard`, `/leghe`) + rotte auth/onboarding.
  Il **Profilo NON è un ramo**: è una rotta di primo livello aperta con `push`
  dall'avatar in testata, presente in tutte e cinque le schermate.
  Guardia centralizzata in `resolveRedirect()` ([lib/core/router/app_router.dart](lib/core/router/app_router.dart)).
- Stato: BLoC per Market/Lineup/Leaderboard/UserDetail; stream Firestore per profilo
  e calendario. `AuthServiceScope`/`AuthScope` (InheritedWidget) al posto di singleton.
- Scritture critiche SERVER-AUTHORITATIVE via callable (`saveRoster`, `saveLineup`,
  regione `us-east1` in [lib/core/constants/backend.dart](lib/core/constants/backend.dart)):
  il client NON scrive mai roster/formazione direttamente.

## Fonti di verità (NON toccare durante lavori grafici)

- Vincoli di gioco: [lib/core/constants/fyp_rules.dart](lib/core/constants/fyp_rules.dart)
  (budget 350, rosa 25 = 3/7/10/5 per categoria, 11 titolari = 5 di 1ª/2ª + 6 di 3ª/4ª,
  panchina 5 ordinata).
- Finestra di schieramento: `finestraSchieramento()` in
  [lib/core/models/schieramento_window.dart](lib/core/models/schieramento_window.dart)
  (blocco alla `deadline` del calendario, dataInizio−15min solo se manca). UI sempre via `FinestraBuilder`.
- Scala colori punteggi: `scoreColor()` in
  [lib/core/theme/score_colors.dart](lib/core/theme/score_colors.dart) — UNICA mappatura
  voto→colore (null=SV grigio, ≤4 rosso, 4–6 arancio, 6–8 giallo, 8–10 verde, ≥10 verde scuro).
- Validazione lato server nelle Cloud Functions (repo gestfyp): la validazione client è
  solo UX.

## Regole di lavoro

- MAI BuildContext attraverso gap async: cattura prima dell'`await`.
- Stream Firestore creati una sola volta (initState/didChangeDependencies), mai in `build`.
- Niente business logic nei widget: vincoli da `FypRules`, finestra da `FinestraBuilder`.
- Niente accessi Firestore diretti dalle pagine: passare da servizi/BLoC.
- Niente dati mock nelle schermate.
- Niente nuove dipendenze senza motivazione documentata.
- Priorità smartphone (mobile-first). Il web è solo un bersaglio di sviluppo:
  i layout restano adattivi perché il codice gira anche lì, ma non si
  costruisce né si distribuisce alcun artefatto web.
- Colori/tipografia dal tema e dai token (`lib/core/theme/`), niente valori hard-coded
  nei widget.

## Comandi

```
flutter pub get
dart format .
flutter analyze        # deve restare a zero problemi
flutter test           # devono restare verdi (1328 al 2026-09-10)
dart format --output=none --set-exit-if-changed .   # gate di formattazione
flutter run -d chrome  # solo sviluppo, con gli emulatori (vedi sotto)
```

Non esiste `flutter build web`: il web non è un canale di rilascio.

Emulatori Firebase (backend nella repo gestfyp, avviati con
`start-emulators.cmd --project demo-fyp`):
`flutter run -d web-server --web-port=4444 --dart-define=USE_FIREBASE_EMULATORS=true`
— sul web niente `FYP_ENV`: l'app usa le opzioni fittizie di `demo-fyp`.
Su Android gli emulatori richiedono `--flavor beta --dart-define=FYP_ENV=beta`
(dettagli in docs/DEVELOPER_GUIDE.md §4).

## Build Android: SEMPRE con --flavor

L'app ha **due flavor** sulla dimensione `env`, dichiarati in
[android/app/build.gradle.kts](android/app/build.gradle.kts):

| Flavor | `applicationId` | Nome visibile |
|---|---|---|
| `prod` | `com.mav.fyp` | FantaYouPong |
| `beta` | `com.mav.fyp.beta` | FYP Beta |

**Su iOS il bundle è un altro: `com.fantayoupong.ios`.** Non è una svista ed è
la prima cosa da sapere prima di toccare qualcosa che nomini un
identificativo. Sull'App Store esiste già una scheda «FantaYouPong» — la
vecchia app Adalo, `com.fantayoupong.ios`, Apple ID `6751298249` — e i nomi
sull'App Store sono unici: una seconda scheda con lo stesso nome non è
creabile, e cancellare la prima farebbe **perdere il nome**, che Apple rimette
a disposizione di chiunque (App Store Connect Help, *Remove an app*). Quindi
questa app si pubblica come **aggiornamento di quella scheda**, e per farlo
deve portarne il bundle. Da qui discendono due cose che sembrano errori e non
lo sono: la versione parte da **2.0.0** (sull'App Store la 1.4.1 esiste già) e
`apple-app-site-association` e `assetlinks.json` nominano identificativi
diversi.

Ogni comando Android va quindi qualificato. Il `--dart-define=FYP_ENV` deve
corrispondere al flavor, altrimenti l'app punta all'ambiente sbagliato:

```
flutter run   --profile --flavor prod --dart-define=FYP_ENV=prod -d <device-id>
flutter build apk --debug   --flavor prod --dart-define=FYP_ENV=prod
flutter build apk --profile --flavor prod --dart-define=FYP_ENV=prod
.\scripts\build-prod.ps1 -Bundle    # release prod (AAB + APK)
.\scripts\build-beta.ps1            # release beta (APK)
```

La **release non si lancia a mano**: `flutter build apk --release ...` senza
`android/key.properties` fallisce di proposito, e lo stesso rapporto elenca
l'host degli App Links se manca (`fypAppLinkHost`, predefinito
`fantayoupong.it` in `android/gradle.properties`). Gli script fissano flavor,
define, host e targa di commit da un solo punto; il perché è in `TESTING.md`.

### ⚠️ Senza --flavor Flutter dice che la build è fallita QUANDO NON LO È

`flutter build apk --debug` (o `--profile`, `--release`) **senza** `--flavor`
stampa:

```
Gradle build failed to produce an .apk file. It's likely that this file was
generated under <progetto>\build, but the tool couldn't find it.
```

**Non è un errore di build: è un errore di lookup.** Gradle ha costruito
entrambi i flavor correttamente, ma Flutter non sa quale dei due APK riportare e
conclude che non ne esiste nessuno.

Gli APK ci sono, in `build/app/outputs/`:

```
build/app/outputs/flutter-apk/app-prod-<mode>.apk
build/app/outputs/flutter-apk/app-beta-<mode>.apk
build/app/outputs/apk/<flavor>/<mode>/app-<flavor>-<mode>.apk
```

**Regola: prima di concludere che qualcosa è rotto, verificare che i file
esistano.** Un `ls build/app/outputs/flutter-apk/` distingue in un secondo una
build fallita da un messaggio fuorviante. Con `--flavor` il messaggio non
compare e la riga finale è quella giusta:
`√ Built build\app\outputs\flutter-apk\app-prod-profile.apk`.

## Git

- Lavorare su branch dedicati; mai commit/push senza richiesta esplicita.
- Niente operazioni distruttive (reset --hard, clean, force push) né modifiche
  ad altri worktree.
- Messaggi commit in Conventional Commits, come lo storico del repo.

## Mappa delle feature

`lib/features/`: `auth`, `onboarding`, `home`, `team` (rosa + formazione),
`market`, `leaderboard`, `profile`, `calendar`, `scores` (pagelle e breakdown
bonus/malus), `top_players`.

Letture dei punteggi: UNICA fonte in `lib/core/services/scores_repository.dart`
(ultimo score, score per giornata, giornate calcolate, voti pubblici della vista
`results`). La logica di presentazione delle pagelle sta in
`lib/features/scores/pagelle_logic.dart`. Non aggiungere altri servizi punteggi.

## Design system

- Token: `lib/core/theme/app_tokens.dart` (spacing, radius, breakpoint, layout).
- Colori: `lib/core/theme/app_colors.dart` — token semantici in alto, **alias
  legacy** (palette Tailwind) in fondo. Gli alias sono ancora usati dalle
  schermate non migrate: non aggiungerne di nuovi, migrare verso i semantici.
- Tema: `lib/core/theme/app_theme.dart`, cablato in `main.dart`. È l'unico posto
  dove definire stile di AppBar, bottoni, input, card, chip, dialog, sheet.

  **«`app_theme.dart` non si tocca» significa: non si riscrive l'IMPIANTO.**
  Non si cambia quali sotto-temi Material esistono né come sono cablati, non si
  converte ad alcuna `ThemeExtension`, non si spezza il file in più file. I
  **valori** al suo interno invece cambiano: i `TextStyle` del `textTheme`, il
  `fontFamily`, `scaffoldBackgroundColor`, i colori e i raggi dei sotto-temi.
  Un redesign che cambia la tipografia **deve** modificare questo file: la
  scala tipografica vive qui e da nessun'altra parte.
- Responsive: `lib/core/layout/responsive.dart` (`context.appSize`,
  `ContentWidth`); breakpoint 600/1024, NavigationRail sopra i 600px.

### Gerarchia delle fonti quando si contraddicono

L'export di Claude Design si è già contraddetto più volte (raggio `xs` 6 nel
commento del token contro `radius-sm` 9 nel componente, quattro diametri avatar
diversi, commenti sui diff che non corrispondono ai valori, `size="sm"` nella
JSX contro una pastiglia più GRANDE nello screenshot). Serve un ordine di
precedenza, non un caso per caso:

1. **Il REGOLAMENTO DI GIOCO vince su tutto.** Se l'export contraddice una
   regola di gioco, si segue la regola e si annota lo scostamento. Esempio
   pagato: il regolamento prevede voti > 10 e malus negativi, quindi
   l'etichetta della pastiglia può essere di 4 caratteri; una `minWidth`
   dell'export che ne contiene 3 è una regressione, non una scelta di design.
2. **Gli SCREENSHOT vincono su CSS e JSX**: `design/screenshots/` è il design
   come è stato approvato. CSS e JSX sono la sua ricostruzione, e sbagliano.
3. **L'export vince sui valori estetici** (colori, spaziature, tipografia) dove
   non c'è contraddizione con 1 e 2.
4. **I valori si misurano, i commenti dell'export non si citano come diff.**

## Autorità del redesign

**Revision adottata:** `design/current/` — snapshot versionata delle sorgenti
del Published Design System, con i loro SHA-256. Il codice di questa revision
implementa quella, non «l'ultimo design».

**Upstream:** progetto Claude Design `7b0ce218-afb1-4a91-a582-256644559b7a`
(*FantaYouPong Design System*), leggibile via `DesignSync`.

**Non consumare in silenzio valori live più recenti.** Una modifica al Design
System live va confrontata, approvata e **ri-congelata** prima di essere
implementata: altrimenti il bersaglio si muove mentre il codice lo insegue.

Regolamento e accessibilità prevalgono sul design. Gli scostamenti intenzionali
sono in [docs/design-deviations.md](docs/design-deviations.md), che spiega le
differenze approvate ma **non** supera il DS.

**Mai risolvere una contraddizione in silenzio:** si guarda
`docs/design-deviations.md`, e se non è registrata si chiede.

Gerarchia completa e stato dei reference legacy: [design/README.md](design/README.md).

## Documentazione redesign

Il redesign UI/UX 2026 è documentato in `docs/ui-ux-redesign/`
(baseline, mappa applicazione, audit, design system, report finale).

Il redesign è nato su una base precedente, priva di `top_players`, `scores`,
`calendar` e di quattro servizi core: **quel branch non è mergiabile**, un merge
cancellerebbe lavoro funzionale. La migrazione procede portando i file uno a uno.

Stato della migrazione:

- **Fatto** — i componenti condivisi sono in `lib/core/widgets/` e
  `friendlyError()` in `lib/core/utils/error_messages.dart`.
- **Da fare** — le pagine in `lib/features/` usano ancora gli alias legacy
  (`electricBlue`, `rubberRed`, `metallicGold`), `TextStyle` inline e spaziature
  hardcoded. Migrare una schermata alla volta verso token, `textTheme` e i
  componenti condivisi.

Regola per le schermate migrate: niente `Colors.*` né `Color(0x…)` diretti,
niente `TextStyle` inline, spaziature da `AppSpacing`, stati vuoto/errore/
caricamento dai componenti condivisi, errori all'utente sempre via
`friendlyError()`.

### Debito `AppColors` — CONGELATO, con baseline datata

**Nessun NUOVO riferimento `AppColors.` in codice nuovo o modificato, fuori da
`lib/core/theme/`.** I riferimenti dentro `app_theme.dart` sono corretti per
costruzione: è il posto dove i colori vanno riferiti. I **637 usi fuori da
`lib/core/theme/`** sono **debito congelato, non un modello da seguire**: in un
widget nuovo il colore si prende da `Theme.of(context)` / `colorScheme` /
`textTheme`.

Baseline misurata: **726 usi in 67 file al 2026-08-19**, così ripartiti:
**82** in `app_theme.dart`, **7** negli altri file di `lib/core/theme/`
(`app_colors.dart` 1, `score_colors.dart` 6), **637** fuori dal tema — che sono
quelli che la regola congela. Comando:

```bash
grep -rc 'AppColors\.' lib/ | awk -F: '{n+=$2; if($2>0) f++} END {print n" usi in "f" file"}'
```

**Vincolo operativo: 637 fuori dal tema non deve salire senza decisione
esplicita.** Non è un numero da inseguire al ribasso durante il redesign — è un
tetto: chi lo alza deve dire perché, qui.

**Eccezione approvata, la sola registrata.** I **+2** rispetto alla baseline
precedente (724/66/635 al 2026-08-17) sono le due righe di
`lib/core/widgets/vote_badge.dart`:

```dart
final tinta = votoPolitico ? AppColors.voteGrey : scoreColor(value);
final pastiglia = AppColors.votePill(tinta);
```

Sono la **scala voti, che è regolamento di gioco** e per costruzione non passa
da `Theme.of(context)`: `scoreColor()` è l'unica autorità sulle soglie e
`votePill()` è l'accessore fatto apposta per non riscriverle altrove. Prendere
quei due colori dal tema significherebbe duplicare una regola di gioco nel
`ColorScheme`. L'eccezione vale per la **scala voti e basta**: non è un
precedente per altri colori.

**Rimisurare a fine redesign: se il numero è salito, la regola non ha
funzionato.** Il debito era già cresciuto da 673/60 a 724/66 durante il
consolidamento, cioè mentre nessuno lo stava guardando — per questo la regola
vale da subito e non dalla fase di riverniciamento.

Contesto e conseguenze: [docs/theming-decision.md](docs/theming-decision.md) e
[docs/design-export-inventory.md](docs/design-export-inventory.md) §3.5, dove è
annotato che la scala tipografica dentro `buildAppTheme()` soffre dello stesso
vizio — valori di design cablati dove non sono token.
