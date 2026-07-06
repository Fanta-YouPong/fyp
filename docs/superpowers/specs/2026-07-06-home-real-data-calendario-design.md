# Home reale: calendario fantagiornate + timer — Design

Data: 2026-07-06
Branch: feature/classifica-real-data

## Contesto

La `HomeDashboard` mostra oggi diversi dati **mock/hardcoded** che erodono la
fiducia dell'utente e non riflettono lo stato reale della stagione:

- Posizione fissa `12°`
- Card giornata con titolo `1ª Giornata`, countdown finto `2g 14h 30m`,
  scadenza `Sabato, ore 15:00`
- Card "Ultima Giornata" con `+ 75.5` e "Nessun malus registrato"
- Slider "Top Player" con 3 giocatori inventati

Obiettivo: rendere la home **interamente data-driven** (zero numeri finti),
introdurre il **calendario delle fantagiornate** e far dipendere il **timer di
giornata** dalla deadline reale della prossima giornata. Dove il dato reale non
esiste ancora, si applica la filosofia degli **stati intenzionali** delle grandi
app del settore: mai vuoti bianchi, mai dati finti.

## Non-goal

- L'**import** dei dati calendario in Firestore avviene dal repo admin/gestFYP.
  Questo repo produce **solo il documento JSON** (fonte di verità) e il codice
  Flutter di lettura. Nessun tooling Node/importer viene aggiunto qui.
- Nessun calcolo punteggi lato client (resta server-authoritative).

## Decisioni di prodotto (empty/zero states)

| Sezione | Nessun dato reale | Dato reale presente |
|---|---|---|
| Posizione | rank reale (pre-stagione può essere `1°`/pari merito) | rank reale |
| Card giornata + timer | nessuna giornata futura → stato "Calendario in arrivo", **nessun countdown** | countdown live verso la deadline |
| Ultima Giornata | nessuno score → **card nascosta** | punti reali dall'ultimo score |
| Top Player | nessun voto → giocatori reali della rosa, **badge voto grigio** (placeholder) | (evoluzione futura: voto reale) |

## Componenti

### 1. Documento calendario JSON (`docs/data/fantagiornate.json`)

Fonte di verità leggibile/modificabile a mano, hand-off verso il repo admin che
lo importerà nella collection `fantagiornate`. Formato **ISO 8601 con fuso
esplicito** (Europe/Rome: `+02:00` ora legale, `+01:00` ora solare) per evitare
ambiguità di conversione in `Timestamp`.

Schema per entry (allineato a `FantagiornataModel`):

```json
{
  "numero": 1,
  "tipo": "campionato",
  "stato": "programmata",
  "dataInizio": "2026-09-13T15:00:00+02:00",
  "dataFine":   "2026-09-13T18:00:00+02:00",
  "deadline":   "2026-09-13T14:00:00+02:00"
}
```

- `tipo` ∈ `campionato | torneo | ci | giovanile`
- `stato` ∈ `programmata | aperta | chiusa | calcolata`
- `deadline` = scadenza schieramento. Se omessa in una entry, la convenzione è
  `deadline = dataInizio` (documentata in testa al file). Il **timer conta verso
  la deadline**.
- Il calendario è **incompleto**: conterrà le giornate note oggi; in futuro
  altre entry verranno aggiunte e re-importate. Id documento suggerito lato
  import: `g01`, `g02`, … (deterministico → upsert idempotente).

Le date reali le fornisce Gabriele.

### 2. `SeasonService` (`lib/core/services/season_service.dart`)

Accesso in sola lettura al calendario (pattern già prototipato su un branch non
mergiato):

```dart
Stream<List<FantagiornataModel>> get giornateStream => _firestore
    .collection('fantagiornate')
    .orderBy('dataInizio')
    .snapshots()
    .map((snap) => snap.docs.map(FantagiornataModel.fromFirestore).toList());
```

Più una **funzione pura testabile** per la selezione della prossima giornata,
isolata dal Firestore:

```dart
// lib/core/services/season_logic.dart (o top-level in season_service.dart)
FantagiornataModel? prossimaGiornata(List<FantagiornataModel> giornate, DateTime now);
```

Regola: se esiste una giornata `aperta`, è quella; altrimenti la prima
`programmata` con `deadline` (o `dataInizio` se deadline null) `> now`, ordinata
per data. `null` se non c'è nessuna giornata futura.

### 3. Refactor `HomeDashboard`

La home viene spezzata in sotto-widget focalizzati (file `home_dashboard.dart`,
eventuali widget privati nello stesso file o in `lib/features/home/widgets/`):

- **Riga Posizione/Punteggio**: rank reale via nuovo metodo leggero
  `LeaderboardService.getUserRank(uid, punteggioTotale)` che riusa la query di
  aggregazione `count()` già presente (utenti con punteggio strettamente
  maggiore + 1). Punteggio resta `user.punteggioTotale`.
- **`_NextMatchdayCard`** (StatefulWidget con `Timer.periodic`): consuma
  `SeasonService.giornateStream` → `prossimaGiornata`. Mostra `Nª Giornata`,
  countdown live formattato `Xg Yh Zm` verso la deadline, e la scadenza
  formattata in italiano. Bottone "SCHIERA FORMAZIONE" abilitato quando la
  giornata è schierabile (`isSchierabile`). Nessuna giornata → stato
  "Calendario in arrivo".
- **`_LastMatchdayCard`**: legge l'ultimo documento in `users/{uid}/scores`
  ordinato per `calcolatoAt` desc (limit 1) via `GiornataScoreModel`. Se vuoto →
  la card **non viene renderizzata**. Se presente → punti reali.
- **`_TopPlayersSlider`**: carica la rosa reale via
  `LineupService.getRosterPlayers(uid)`, mostra i primi N (per `rank` migliore),
  con nome/categoria/avatar reali e **badge voto grigio** (placeholder, es. `—`).

Loading per-sezione con stati leggeri (nessun dato → empty state curato), senza
bloccare l'intera pagina.

### 4. Utility formato countdown

Funzione pura `formatCountdown(Duration d) → String` (`Xg Yh Zm`), testabile,
riusata dalla card giornata.

## Test

- `test/core/season_logic_test.dart`: `prossimaGiornata` con casi — nessuna
  giornata, tutte passate, una `aperta`, più `programmata` future (sceglie la
  più vicina), deadline null (fallback a dataInizio).
- `test/core/countdown_format_test.dart`: `formatCountdown` (giorni/ore/minuti,
  durata < 1 giorno, durata negativa → `0g 0h 0m`).

## Verifica end-to-end

1. `flutter analyze` e `flutter test` verdi.
2. Seed manuale minimo della collection `fantagiornate` sull'emulatore (o import
   dal repo admin) con almeno una giornata `programmata` futura → la home mostra
   titolo giornata, countdown che scala, scadenza formattata.
3. Nessuna giornata futura in `fantagiornate` → card mostra "Calendario in
   arrivo", nessun countdown.
4. Nessun documento in `users/{uid}/scores` → card "Ultima Giornata" assente.
5. Rosa popolata → slider Top Player mostra giocatori reali con badge grigio.
6. Grep di conferma: nessuna stringa mock residua (`2g 14h 30m`, `+ 75.5`,
   `12°`, `Mutti L.`, `Bobocica`, `Puppo A.`) in `home_dashboard.dart`.
