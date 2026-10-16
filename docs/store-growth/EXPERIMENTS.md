# Esperimenti A/B — Product Page Optimization (Apple) e Store Listing Experiments (Play)

Nessun esperimento è attivo. Ciascuno parte solo con l'approvazione del
titolare (DECISIONS.md) e dopo che i testi e gli screenshot nuovi sono live
da almeno 2 settimane: prima si misura la nuova base, poi si testa.

## 1 · Quando un risultato vale

Campione minimo per braccio, con conversione di base *p* e differenza da
rilevare *δ* (potenza circa 80%, significatività 5%):

```
n ≈ 16 · p · (1 − p) / δ²
```

| Conversione base | Differenza cercata | Visitatori per braccio |
|---|---|---|
| 30% | +10 punti | ~336 |
| 30% | +5 punti | ~1.344 |
| 15% | +5 punti | ~816 |

**Regole di lettura:**

1. Si dichiara un vincitore solo se Apple/Google lo indicano con confidenza
   ≥ 90% **e** ogni braccio ha superato il campione della tabella.
2. Durata minima **14 giorni** (due cicli settimanali di giornata), anche se la
   soglia arriva prima: il sabato di gara cambia chi visita la pagina.
3. Se a 90 giorni (limite Apple) il campione non c'è: esito **«non
   concluso»**, non «pareggio» e non «vince il controllo». Si scrive in
   DECISIONS.md e si sceglie su base qualitativa, dichiarandolo.
4. Un esperimento alla volta per store, così la causa è una.

Prima di partire si legge in console la media dei visitatori della pagina
prodotto degli ultimi 30 giorni: se in 90 giorni non si arriva al campione
per +10 punti, l'esperimento non parte e si cambia direttamente la scheda.

## 2 · Esperimenti proposti

### X1 — Primo screenshot: voto contro rosa

| Campo | Valore |
|---|---|
| Ipotesi | Chi arriva sulla pagina capisce il gioco più in fretta vedendo **il voto di un atleta vero** che il mercato: il voto è ciò che nessun'altra app ha |
| Controllo | sequenza di APP_STORE.md §3 con lo screenshot 2 (Mercato) in prima posizione |
| Variante | stessa sequenza con lo screenshot 1 (Pagella) in prima posizione |
| Metrica | Apple: tasso di conversione della pagina prodotto. Play: acquisizioni trattenute |
| Traffico | 50% / 50% |
| Criterio | §1 |
| Risultato atteso | +3/+8 punti di conversione per la variante (stima, non un dato) |
| Decisione successiva | vince la variante → resta così e si passa a X2. Non concluso → si tiene la sequenza con il voto, che è la scelta di design dichiarata |

### X2 — Didascalie: meccanica contro comunità

| Campo | Valore |
|---|---|
| Ipotesi | Per un pubblico che si conosce, una didascalia che parla dei **compagni** («Sfida i compagni della tua società») converte più di una che spiega la meccanica |
| Controllo | didascalie di APP_STORE.md §3 |
| Variante | stesse schermate; didascalie 1-3 riscritte sul tema compagni/società (da validare con lo script prima di partire) |
| Metrica | come X1 |
| Traffico | 50% / 50% |
| Criterio | §1 |
| Risultato atteso | ignoto: è il test che dice quale storia raccontare |
| Decisione successiva | vince la variante → le CPP Leghe e Società diventano la scheda principale come tono |

### X3 — Descrizione breve Play

| Campo | Valore |
|---|---|
| Ipotesi | Nominare «leghe con gli amici» nella descrizione breve aumenta le installazioni da ricerca rispetto alla sola meccanica |
| Controllo | `Il fantasy del tennistavolo: rosa, formazione, voti veri e leghe con gli amici` |
| Variante | `Il fantasy del tennistavolo con i voti veri degli atleti del ranking italiano` (da validare con lo script) |
| Metrica | acquisizioni trattenute |
| Traffico | 50% / 50% |
| Solo | Play (su Apple il testo non si testa con PPO) |
| Decisione successiva | vince → aggiornare anche il sottotitolo Apple alla prossima versione |

### Non proposti

- **Icona**: su Apple serve l'icona alternativa nel binario; e l'icona è il
  logo del marchio, che si cambia per decisione, non per test.
- **Video di anteprima**: nessun video pronto; da valutare dopo X1.

## 3 · Registro

| ID | Store | Inizio | Fine | Visitatori/braccio | Esito | Decisione |
|---|---|---|---|---|---|---|
| — | | | | | | |
