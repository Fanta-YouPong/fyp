# Sessione device combinata — FYP-CORE-B02-FIX (#8) + FYP-CORE-002 (#2)

Scopo: raccogliere in **un solo collegamento del device Android** le evidenze
che mancano a due workstream, invece di ripetere due volte build, login e
setup.

Questo documento non sostituisce
[`core-002-market-real-device-runbook.md`](core-002-market-real-device-runbook.md),
che resta la procedura autorevole per la cattura e l'aggregazione delle trace.
Qui si aggiunge soltanto **cosa serve in piu'** per chiudere anche #8, e in
quale ordine conviene farlo.

## 0. Prerequisito di integrazione — da fare PRIMA della sessione

Le due correzioni vivono su branch separati e **nessun build attuale le
contiene entrambe**:

| branch | contiene |
| --- | --- |
| `feat/core-002-market-performance-tracing-v1` | tracing delle sette fasi + aggregazione P50/P95 |
| `fix/market-loading-diagnosis` | tetto di caricamento, `MarketStatus.loadError`, "Riprova" |

Gli scenari B (#2) girano gia' su questo branch. Gli scenari A (#8) richiedono
il tetto e lo schermo di errore, quindi un **branch di integrazione** che
unisca i due. L'integrazione non e' ancora stata autorizzata: va decisa e
fatta prima della sessione, altrimenti si raccoglie solo la parte B.

Punti di contatto noti fra i due delta, entrambi in `_onLoadMarketDraft`:

- il tracing avvolge le tre letture una per una; il tetto di #8 avvolge la
  sequenza intera. Sono annidabili: il `.timeout()` va all'esterno, gli span
  restano dentro;
- #8 introduce `MarketStatus.loadError`. `MarketTraceState` ha gia' `error` ma
  **non** un valore distinto per il caricamento fallito, e
  `_isInitialLoadTerminal` in `market_page.dart` non lo conosce: senza
  aggiornarli, il primo frame utile di uno scenario A2/A3/A5 non viene
  registrato. Va risolto nell'integrazione, non qui;
- il ramo `TimeoutException` di #8 non ha ancora una
  `MarketTraceErrorCategory` propria: `_traceErrorCategory` lo classifica
  `unknown`. Serve un valore dedicato per distinguerlo in aggregazione.

## 1. Ambiente

Serve, e oggi manca tutto:

- un device Android fisico collegato (`adb devices` non vuoto) o un emulatore
  avviato — l'AVD `Medium_Phone_API_36.1` esiste ma non e' in esecuzione;
- gli emulatori Firebase, che vivono in **gestfyp** (worktree di un altro
  workstream: non avviarli da qui senza accordo);
- un account di test **con rosa gia' completata** e uno **senza rosa**: la
  matrice di #8 dipende da entrambi;
- `FYP_ENV=beta` insieme a `USE_FIREBASE_EMULATORS=true`, altrimenti
  `environment.dart` solleva `EnvironmentMismatchError`.

Nessuna scrittura su Firebase di produzione, in nessuno scenario.

## 2. Build unico per tutta la sessione

Il tracing e' opt-in e assente dal binario senza il define, quindi va acceso
esplicitamente:

```bash
flutter build apk --profile --flavor beta --dart-define=FYP_ENV=beta --dart-define=FYP_MARKET_TRACE=true
```

Per gli scenari su emulatori Firebase si usa `flutter run` con gli stessi
define piu' `--dart-define=USE_FIREBASE_EMULATORS=true --dart-define=FIREBASE_EMULATOR_HOST=10.0.2.2`.

La cattura logcat e l'aggregazione sono quelle del runbook CORE-002: avviare
il job di cattura **prima** di aprire il Mercato, una cartella per scenario.

## 3. Ordine consigliato

Prima B (#2), poi A (#8): il campione per i percentili vuole molte aperture
riuscite e va raccolto quando la rete e' stabile; gli scenari di guasto di #8
sporcano la rete e vanno dopo.

### B — FYP-CORE-002

| # | scenario | atteso |
| --- | --- | --- |
| B1 | 20 aperture Mercato, rete stabile, avvio a freddo | 20 trace complete, sette fasi presenti |
| B2 | 20 aperture a caldo (catalogo in cache di sessione) | `source: cache` sulla fase query |
| B3 | 1 apertura con regola Firestore negata | `errorCategory: permissionDenied` |
| B4 | 1 apertura con indice mancante, se riproducibile | `errorCategory: failedPrecondition` |

Per ogni cattura:

```bash
dart run tool/market_trace_summary.dart --input <logcat> --csv <out>.csv --markdown <out>.md
```

Il campione di B1+B2 e' quello che produce **P50/P95 Android**. Va registrato
con modello device, versione Android, tipo di rete e stato termico: senza,
i percentili non sono confrontabili fra sessioni.

### A — FYP-CORE-B02-FIX

Richiede il branch di integrazione della sezione 0.

| # | scenario | atteso |
| --- | --- | --- |
| A1 | rete normale, apri Mercato | contenuto; nessun `ErrorState` |
| A2 | apri Mercato, stacca la rete durante il load | entro ≤15s `ErrorState` + "Riprova" |
| A3 | apri Mercato gia' offline | stato terminale (contenuto da cache **o** `ErrorState`), mai spinner infinito |
| A4 | logout → login → apri Mercato | contenuto; nessuno stato residuo del bloc precedente |
| A5 | Mercato aperto oltre i 15s senza risposta | `ErrorState`; uscendo dalla rotta il bloc si chiude |
| A6 | torna online → "Riprova" | contenuto normale, nessun errore residuo |

Per ciascuno registrare: stato iniziale, fase raggiunta, tempo, stato
terminale, recuperabilita', eccezioni/log. Con il tracing acceso, A2/A3/A5
producono anche la trace del fallimento: e' l'evidenza che lega #8 alla
categoria di errore osservata, cioe' il collegamento fra failure mode
strutturale e comportamento reale che la diagnosi di #7 non ha potuto chiudere.

### iOS

La issue #2 chiede P50/P95 anche su iOS target. Quel percorso passa dal
workflow Test Lab gia' presente sul branch e **non** da questa sessione
Android: vedi la sezione iOS del runbook CORE-002.
