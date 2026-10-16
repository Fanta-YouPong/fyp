# Store Growth Studio — FantaYouPong

Cartella di lavoro per la crescita sugli store (App Store e Google Play):
testi, asset, esperimenti, calendario, metriche e decisioni. **Lo stato vive
qui, nel repo**: chi riprende il lavoro (persona o agente) parte da questo file
e da [TASKS.md](TASKS.md), non dalla memoria di una conversazione.

Aperta il 16/10/2026. Contesto di prodotto: [docs/AI_CONTEXT.md](../AI_CONTEXT.md)
(il file `FANTAYOUPONG_CODEX_CONTEXT.md` citato nella richiesta non esiste nel
repo).

## Regole che valgono per tutto ciò che sta qui

1. **Niente di live senza approvazione del titolare.** Nulla di questa
   cartella è stato pubblicato o caricato su App Store Connect o Play Console.
   Ogni elemento ha uno stato in [ASSET_INVENTORY.md](ASSET_INVENTORY.md).
2. **Prezzi, acquisti, policy, disponibilità geografica e configurazioni di
   produzione non si toccano** da qui.
3. **Si descrive solo ciò che l'app fa oggi** (elenco verificato in
   [STRATEGY.md](STRATEGY.md) §2). La grafica condivisibile del punteggio, per
   esempio, esiste solo nel design: non compare in nessun testo.
4. **Lessico.** Nei testi pubblici niente riferimenti a pagamenti, acquisti,
   abbonamenti o a YouPong ASD; niente «gratis», niente promesse di premi o
   denaro, niente superlativi non dimostrabili. Lo verifica
   `tool/store_growth/check_listing.py`.
5. **Nessun esperimento è «vincente» senza dati sufficienti**: criterio in
   [EXPERIMENTS.md](EXPERIMENTS.md) §1.
6. **Nessuna attività continua dichiarata**: non esiste un'automazione
   configurata che lavori su questa cartella. Il lavoro avanza solo quando
   qualcuno apre una sessione e segue la procedura di [TASKS.md](TASKS.md) §1.

## Mappa

| File | Contenuto |
|---|---|
| [STRATEGY.md](STRATEGY.md) | Diagnosi, funzioni verificate, top 10 interventi per impatto/sforzo, ASO e concorrenza, budget |
| [APP_STORE.md](APP_STORE.md) | Audit della scheda Apple, testi nuovi, screenshot, In-App Events, Custom Product Pages, PPO |
| [GOOGLE_PLAY.md](GOOGLE_PLAY.md) | Audit Play, scheda principale, schede personalizzate, esperimenti, Promotional Content, scheda doppia |
| [ASSET_INVENTORY.md](ASSET_INVENTORY.md) | Ogni asset: percorso, scopo, store, misura verificata, stato, approvazione |
| [EXPERIMENTS.md](EXPERIMENTS.md) | Piano A/B con ipotesi, controllo, variante, metrica, soglia, decisione successiva |
| [CAMPAIGN_CALENDAR.md](CAMPAIGN_CALENDAR.md) | 90 giorni dal 16/10/2026 al 13/01/2027, sul calendario reale della stagione |
| [METRICS.md](METRICS.md) | Cruscotto KPI: download, registrazioni e utenti paganti tenuti separati |
| [TASKS.md](TASKS.md) | Procedura di ripresa tra sessioni, backlog, checklist finale |
| [DECISIONS.md](DECISIONS.md) | Registro delle decisioni (prese e da prendere) |

## Sorgenti e strumenti

```
docs/store-growth/listing/     testi pronti da incollare, un file per campo
docs/store-growth/assets/      grafiche generate (PNG)
tool/store_growth/check_listing.py      limiti di lunghezza, lessico, regole keyword
tool/store_growth/make_assets.py        rigenera feature graphic e card eventi
tool/store_growth/frame_screenshots.py  incornicia catture REALI dal device
```

```
python3 tool/store_growth/check_listing.py   # deve stampare solo OK
python3 tool/store_growth/make_assets.py     # verifica anche le misure
```

Un testo si modifica nel suo `.txt` e si ricontrolla con lo script, poi si
aggiorna lo stato in ASSET_INVENTORY. Il testo nel `.txt` è la versione
candidata; quella live è quella della console.
