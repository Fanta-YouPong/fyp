# Direzione visiva — FantaYouPong

## Direzioni valutate

### A — "Blu di gara" (scelta)

Fondo chiaro neutro, **ritorno ai blu storici**: `#042E65` (navy profondo) come
inchiostro di brand per titoli, numeri e superfici di enfasi; `#0F64A6` come blu
d'azione (bottoni, link, selezioni). Dati in evidenza con tipografia numerica
tabulare; colori semantici scuri AA; il gold resta accento premio (1° posto).

- Identità: sportiva-editoriale, sobria, credibile; il blu storico torna
  riconoscibile (l'attuale `#1D4ED8` è un drift Tailwind, non il brand).
- Contrasto: `#0F64A6` su bianco ≈ 4.6:1 ✓, bianco su `#0F64A6` ≈ 6.2:1 ✓,
  `#042E65` su bianco ≈ 13:1 ✓ — AA garantito senza compromessi.
- Compatibile mobile e web; dark mode futura naturale (il navy diventa surface).
- Rischi: pochi; richiede disciplina per non riesumare il blu elettrico.

### B — "Broadcast scuro"

Superfici scure stile grafiche TV sportive, accenti neon.
Scartata: la dark mode è rimandata per decisione di prodotto, l'estetica scivola
verso l'app di scommesse, contrasti dei voti più difficili.

### C — "Editoriale magazine"

Display serif, molto bianco, dati in tabelle sottili.
Scartata: servirebbe un font aggiuntivo (dipendenza non necessaria), tono più
da rivista che da strumento operativo; densità dati insufficiente per Formazione.

## Decisione

**Direzione A.** Motivazione: massimizza leggibilità e credibilità con il minimo
rischio; recupera l'identità cromatica storica richiesta dal brand; nessuna nuova
dipendenza; predispone la dark mode senza riscritture.

## Regole della direzione

- Palette: `brandDark #042E65` (inchiostro/enfasi), `brandBlue #0F64A6` (azione),
  neutri slate per testo/bordi, semantici scuri (success `#15803D`,
  warning `#B45309`, error `#E11D48`, info `#0F64A6`), gold `#B45309`/`#FBBF24`
  solo per posizioni podio.
- La scala voti resta quella ufficiale di `scoreColor()` (regola di gioco).
- Tipografia: font di sistema (nessun font aggiunto); scala con ruoli espliciti;
  numeri importanti con `tabularFigures` e peso 800.
- Sentence case ovunque; niente maiuscolo urlato, niente emoji.
- Superfici: card bianche, bordo `#E2E8F0`, radius 12, elevazioni minime;
  una sola superficie di enfasi scura (navy) per header dati/contatori.
- Icone: solo Material Symbols rounded, sempre accompagnate da label quando
  l'azione non è universale.
- Animazioni: solo transizioni funzionali ≤250ms, rispetto di
  `MediaQuery.disableAnimations`.
