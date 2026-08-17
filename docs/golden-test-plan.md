# Piano golden test — minimale

**Data:** 2026-08-17
**Stato:** piano, **non eseguito**. Nessun file di test è stato creato o modificato.
**Baseline:** `main` = `1f6d521`, Flutter 3.44.1 / Dart 3.12.1
**Documento correlato:** [theming-decision.md](theming-decision.md)

Scopo: una rete di protezione **minima** prima del redesign, non una copertura completa. Tre
widget, uno stato ciascuno, più un pattern riusabile per estenderla senza ripartire da zero.

---

## 1. Setup: `test/flutter_test_config.dart` esiste già, va ESTESO

⚠️ **Correzione a una premessa del piano.** Il file non va creato: esiste, è committato, e fa già
un lavoro importante che non va perso.

Contenuto attuale (19 righe): rende **fatale** il warning di hit-test, così un `tester.tap()` che
non colpisce nulla fa fallire il test invece di lasciarlo verde a vuoto. Il docstring cita il caso
reale in cui questo aveva mascherato un bug (`top_players_page_test.dart`).

Va quindi aggiunto il caricamento dei font **dentro `testExecutable`, prima di `testMain()`**,
conservando `hitTestWarningShouldBeFatal`:

```dart
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  WidgetController.hitTestWarningShouldBeFatal = true;
  await _loadAppFonts();          // <-- da aggiungere
  await testMain();
}
```

### Perché serve, e quale font caricare

Senza font reali `flutter test` usa **Ahem**, che disegna ogni glifo come un rettangolo pieno: i
golden escono con blocchi neri al posto del testo, illeggibili e inutili come riferimento.

Il progetto **non ha font propri**: `pubspec.yaml` non dichiara `fonts:` e `assets/` contiene solo
`logo.png` e i livelli del loader. Non ci sono nemmeno `golden_toolkit` o `alchemist` fra le
dipendenze — e non vanno aggiunti: `CLAUDE.md` vieta nuove dipendenze senza motivazione
documentata, e per tre golden non è motivabile.

La strada senza dipendenze è caricare il **Roboto dell'SDK Flutter** con `FontLoader`, leggendo il
percorso dell'SDK a runtime. Schema:

```dart
Future<void> _loadAppFonts() async {
  final loader = FontLoader('Roboto');
  // Percorso del Roboto dentro l'SDK Flutter, risolto a runtime.
  // Da verificare per la 3.44.1 prima di scriverlo: il layout dell'SDK
  // e' cambiato fra le versioni.
  loader.addFont(_robotoBytes());
  await loader.load();
}
```

> ⚠️ **Punto aperto, da risolvere in fase di scrittura.** Il percorso del Roboto dentro l'SDK non
> è stabile fra le versioni di Flutter, e su CI il path dell'SDK differisce da quello locale
> (`C:\Users\gabri\Flutter\flutter` in locale, gestito da `subosito/flutter-action` in CI). Le
> alternative, in ordine di preferenza:
> 1. risolvere il path via `Platform.environment['FLUTTER_ROOT']`, che `flutter test` imposta;
> 2. committare un font sotto `test/fonts/` usato **solo dai test** — non entra nel bundle
>    dell'app e rende i golden identici in locale e in CI, al costo di un file binario nel repo;
> 3. accettare Ahem e confrontare solo la geometria, rinunciando alla leggibilità.
>
> **Raccomandazione: la (2).** È l'unica che garantisce byte-identità fra locale e CI, che è
> l'intero punto dei golden. Va deciso prima di scrivere il primo test, perché cambiare font
> dopo invalida tutti i golden già generati.

---

## 2. I tre widget da coprire ora

Correzione rispetto alla prima bozza: **`PlayerTile` è stato sostituito da `VoteBadge`**, perché
`PlayerTile` è codice morto — zero call-site — e viene eliminato
([theming-decision.md](theming-decision.md) §3). Un golden su un widget che nessun utente
raggiunge non protegge nulla.

| # | Widget | File | Stato scelto | Perché questo |
|---|---|---|---|---|
| 1 | **`VoteBadge`** | `lib/core/widgets/vote_badge.dart` | `value: null` ⇒ label `S.V.` | **Fonte dimostrata di deriva**: la label è già cambiata una volta (§4). Piccolo, deterministico, usato da più aree. |
| 2 | **`StatusBanner`** | `lib/core/widgets/status_banner.dart` | `kind: StatusKind.warning`, con `title`, `message` e `action` | Rilevante per il consolidamento dei 3 banner specifici: il golden fissa l'aspetto verso cui convergere. |
| 3 | **`SkeletonPlayerTile`** | `lib/core/widgets/skeletons.dart` | stato unico, non ha varianti | **Non verrà ridisegnato**, quindi è rete di protezione pura: qualunque differenza è una regressione involontaria. |

### Nota sul #3: sta per essere riallineato

`SkeletonPlayerTile` è disallineato rispetto a `PlayerRow`
([theming-decision.md](theming-decision.md) §5). Il suo golden va generato **dopo** il
riallineamento, non prima, altrimenti si fissa il layout sbagliato e il golden va rigenerato
subito. Se il riallineamento non è ancora avvenuto quando si scrivono i test, **coprire prima #1
e #2** e aggiungere #3 dopo.

### Il golden del componente riga NON si scrive adesso

`PlayerRow` è il componente più usato (14 call-site) e non ha alcun test, quindi sarebbe il
candidato naturale. Ma sta per essere spostato in `lib/core/widgets/`, tokenizzato, dotato di
`disabledReason` e `showPrice`, e riverniciato dal redesign. **Il suo golden si scrive durante il
redesign, sul `PlayerRow` spostato e già riverniciato.** Farlo ora significherebbe generare un
riferimento destinato a essere invalidato in ogni suo pixel.

---

## 3. Il pattern riusabile

Uno schema unico da copiare per ciascuno dei 17 widget restanti. La convenzione conta più della
singola asserzione: rende i golden estendibili senza decisioni nuove ogni volta.

### Convenzioni proposte

| Aspetto | Scelta | Motivo |
|---|---|---|
| Posizione dei test | `test/goldens/<widget>_golden_test.dart` | separati da `test/widgets/`, che resta per i test di comportamento |
| Posizione dei file `.png` | `test/goldens/images/<widget>__<stato>.png` | sottocartella dedicata: un `git status` sporco si legge a colpo d'occhio |
| Nome del golden | `<widget>__<stato>.png`, doppio underscore | `vote_badge__sv.png`, `status_banner__warning.png` |
| Dimensione della surface | fissa e dichiarata per test | un golden a dimensione variabile è un golden che cambia da solo |
| Host | `testApp()` da `test/widgets/test_helpers.dart` | già esiste ed è già usato dai test di comportamento |
| Tema | **sempre** `buildAppTheme()` | senza tema il widget usa i default Material e il golden non rappresenta l'app |

### Schema

```dart
// test/goldens/vote_badge_golden_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/core/widgets/vote_badge.dart';

import '../widgets/test_helpers.dart';

void main() {
  group('VoteBadge golden', () {
    testWidgets('valore nullo mostra S.V.', (tester) async {
      // Surface fissa: piccola e dichiarata, cosi' il golden non dipende
      // dallo schermo di chi lo genera.
      tester.view.physicalSize = const Size(200, 120);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        testApp(
          const Center(child: VoteBadge(value: null, caption: 'Media')),
          theme: buildAppTheme(),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(VoteBadge),
        matchesGoldenFile('images/vote_badge__sv.png'),
      );
    });
  });
}
```

Punti del pattern che vanno mantenuti identici negli altri:

1. **`tester.view.physicalSize` + `devicePixelRatio` + `addTearDown(reset)`.** Senza il reset la
   dimensione resta impostata per i test successivi nello stesso file.
2. **`theme: buildAppTheme()` esplicito.** `testApp()` accetta un `ThemeData?` opzionale che di
   default è `null`: un golden senza tema fotografa i default Material, non l'app.
3. **`find.byType(...)` invece di `find.byType(MaterialApp)`.** Si fotografa il componente, non
   l'intera schermata: il golden resta piccolo e non cambia se cambia lo Scaffold.
4. **`pumpAndSettle()` prima di `expectLater`.** Necessario se il widget ha animazioni; per
   `SkeletonBox`, che potrebbe avere uno shimmer, va verificato che l'animazione sia deterministica
   o va bloccata, altrimenti il golden è instabile (flaky).

> ⚠️ Da verificare quando si scrive #3: se `SkeletonBox` anima, un golden è affidabile solo
> fermando l'animazione a un istante fisso (es. `pump(Duration)` mirato invece di
> `pumpAndSettle()`). Un golden che dipende dal timing fallisce a caso in CI.

---

## 4. Le due derive rilevate da `player_tile_test.dart`

Il file è stato scartato — copre `PlayerTile`, che si elimina — ma i suoi 2 fallimenti su 8 hanno
documentato due cambi reali di comportamento avvenuti dopo il 2026-07-18. **Si salvano qui perché
sono esattamente il tipo di deriva che i golden devono intercettare.**

### 4.1 `vote_badge.dart`: la label per valore nullo è `'S.V.'`, non `'SV'`

```diff
- final label = value == null ? 'SV' : value.toStringAsFixed(1);
+ final label = value == null ? 'S.V.' : value.toStringAsFixed(1);
```

`'S.V.'` con i punti è la **convenzione ufficiale del progetto**, con 10 occorrenze in
`player_model.dart`, `scores_repository.dart`, `player_detail_sheet.dart`, `market_players_page.dart`,
`team_summary_page.dart`, `user_giornata_repository.dart`, `pagelle_logic.dart`.

Il test legacy asseriva `find.text('SV')` e falliva con
`Found 0 widgets with text "SV"`. **Il codice era giusto, il test era vecchio.** È il motivo per
cui `VoteBadge` è il widget #1 del piano: la sua label è già derivata una volta senza che nessun
test lo rilevasse.

### 4.2 `player_tile.dart`: la media si legge da `player.media`, non da `punteggioMedio`

```diff
- value: player.punteggioMedio == 0 ? null : player.punteggioMedio
+ value: player.media
```

Distinzione di dominio, non stilistica: `punteggioMedio` è la media **di import** del seed e resta
ferma al valore iniziale; `player.media` è la media **viva** scritta dalla publish. `null` significa
«mai sceso in campo a voto» ⇒ `S.V.`. Il commento nel codice lo dice: la media di import
«mostrerebbe un dato falso».

Lo stesso vale per `PlayerRow`, che usa già `player.media` tramite il suo `_MediaChip`.

### 4.3 ⚠️ Proposta: aggiungere `media` a `testPlayer()`

**Trappola già scattata una volta, destinata a riscattare.** `testPlayer()` in
`test/widgets/test_helpers.dart` costruisce un `PlayerModel` **senza impostare `media`**, che resta
`null`. Conseguenza: qualunque test futuro su un componente che mostra la media otterrà `S.V.`
**senza motivo apparente**, e chi lo scrive cercherà l'errore nel widget.

È esattamente ciò che è accaduto al test 4 di `player_tile_test.dart`: passava
`testPlayer(punteggioMedio: 7.5)` aspettandosi `7.5` e otteneva `S.V.`, perché il widget legge
`media` e l'helper non la imposta.

Modifica proposta — **non applicata**, e da fare in un commit dedicato:

```dart
PlayerModel testPlayer({
  String id = 'p1',
  String nome = 'Mario Rossi',
  int categoria = 1,
  int rank = 10,
  int prezzo = 30,
  double punteggioMedio = 0,
  double? media,          // <-- aggiunto: null = S.V., esplicito e voluto
  String sesso = 'M',
}) {
  return PlayerModel(
    // ...
    punteggioMedio: punteggioMedio,
    media: media,         // <-- passato attraverso
    // ...
  );
}
```

Il default resta `null`, quindi **nessun test esistente cambia comportamento**: `S.V.` continua a
essere lo stato di default, ma diventa una scelta esplicita invece di un effetto collaterale. Chi
vuole una media reale scrive `testPlayer(media: 7.5)`.

Commit suggerito: `test(helpers): allow explicit media in testPlayer`

---

## 5. Come lanciarli e aggiornarli

```bash
flutter test test/goldens/
```

Prima generazione, e ogni volta che una differenza è **voluta** (redesign, riallineamento dello
skeleton, cambio di token):

```bash
flutter test --update-goldens test/goldens/
```

Aggiornare un solo widget, per non rigenerare tutto:

```bash
flutter test --update-goldens test/goldens/vote_badge_golden_test.dart
```

### Regola di disciplina, la più importante del documento

`--update-goldens` **non va mai lanciato per far passare un test rosso.** Un golden rosso è
un'informazione: dice che la UI è cambiata. La sequenza corretta è:

1. guardare l'immagine di diff che `flutter test` scrive in `test/goldens/images/failures/`;
2. decidere se la differenza è voluta;
3. **solo se voluta**, rigenerare, e il `.png` rigenerato entra nel commit **insieme** al cambio
   di codice che l'ha causata, così la review vede causa ed effetto insieme.

Un commit che contiene solo `.png` aggiornati, senza cambi di codice, è un segnale d'allarme: o è
una deriva non intenzionale, o è un `--update-goldens` usato per silenziare un fallimento.

Da aggiungere a `.gitignore` quando si scrive il primo test:

```gitignore
# Immagini di diff dei golden falliti: artefatti locali, non evidenza.
test/goldens/images/failures/
```

---

## 6. Integrazione nella CI esistente

Il job `flutter` in `.github/workflows/ci.yml` è oggi:

```yaml
- run: flutter pub get
- run: flutter analyze
- run: flutter test
```

**`flutter test` senza argomenti include già `test/goldens/`**: i golden entrano in CI da soli,
senza modifiche al workflow. Questo è un vantaggio, ma con un'avvertenza pesante.

### ⚠️ Il rischio vero: golden generati su Windows, verificati su Ubuntu

Il job gira su `runs-on: ubuntu-latest`; i golden verrebbero generati in locale su **Windows 11**.
Il rendering dei font differisce fra piattaforme per antialiasing e hinting: **golden generati su
Windows falliscono quasi sempre su Linux**, per differenze di pochi pixel invisibili all'occhio.

Il fallimento non sarebbe informativo — sarebbe rumore costante che rende il gate inutile e
insegna a ignorarlo.

Tre strade, da decidere **prima** di generare il primo golden:

| Strada | Descrizione | Valutazione |
|---|---|---|
| **A. Generare i golden in CI** | Un workflow manuale (`workflow_dispatch`) che esegue `--update-goldens` su ubuntu e apre una PR con i `.png`. I golden diventano artefatti Linux, verificati su Linux. | ✅ **Raccomandata.** Un solo ambiente di verità. Costo: i golden non si generano più dal proprio PC. |
| **B. Escludere i golden dalla CI** | `flutter test --exclude-tags golden` in CI, golden solo in locale. | 🟡 Semplice ma dimezza il valore: una regressione arriva su `main` senza che nessuno la veda. |
| **C. Tolleranza sul confronto** | Comparatore custom con soglia percentuale di pixel differenti. | 🔴 Sconsigliata: nasconde anche le regressioni vere, e la soglia giusta non esiste. |

Con la strada **A**, il job resta invariato e si aggiunge un workflow separato per la
rigenerazione. Con la **B** servono i tag e la modifica del comando.

**Decisione da prendere insieme prima di scrivere il primo test**, perché condiziona sia il
setup dei font (§1) sia il flusso di aggiornamento (§5).

---

## 7. Riepilogo dei punti aperti

Nessuno di questi va risolto adesso, ma tutti prima del primo golden generato.

| # | Punto aperto | Blocca |
|---|---|---|
| 1 | Font: path dall'SDK o font committato in `test/fonts/`? (§1) | il setup, e cambiarlo dopo invalida tutti i golden |
| 2 | Golden generati in CI o in locale? (§6) | l'intera strategia, idem |
| 3 | `SkeletonBox` anima? Se sì, come fermarla in modo deterministico (§3) | solo il widget #3 |
| 4 | `SkeletonPlayerTile` va riallineato a `PlayerRow` prima del suo golden (§2) | solo il widget #3 |
| 5 | Aggiungere `media` a `testPlayer()` (§4.3) | nulla, ma va fatto prima di coprire componenti con media |

Ambito confermato: **3 widget, 1 stato ciascuno.** Il resto della copertura si costruisce dopo,
riusando il pattern di §3.
