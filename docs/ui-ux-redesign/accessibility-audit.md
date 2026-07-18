# Audit accessibilità — fyp (baseline 457ca2c)

Metodo: revisione statica del codice (contrasti calcolati sui valori esadecimali,
target misurati dai padding dichiarati). NON è stata eseguita una verifica con
screen reader reale né con utenti: dichiararlo sarebbe falso. Le verifiche
strumentali restano da fare su device (limite documentato).

## Contrasto (WCAG AA: 4.5:1 testo normale, 3:1 testo grande/UI)

| Caso | Valori | Ratio ~ | Esito |
| --- | --- | --- | --- |
| `grey.shade500` (#9E9E9E) su bianco, testo 12px | 2.8:1 | ✗ | diffusissimo (sottotitoli, label) — da sostituire con textSecondary più scuro |
| `grey.shade600` (#757575) su bianco | 4.6:1 | ✓ appena | ok solo per testo ≥14px |
| `metallicGold` #FBBF24 su `electricBlue` #1D4ED8 (contatori completati) | ~2.9:1 | ✗ per testo 18px bold (serve 3:1: borderline) | sostituire con bianco + icona check |
| Bianco su `electricBlue` | 6.3:1 | ✓ | ok |
| `white70` su electricBlue (label contatori) | ~4.4:1 | ~ | portare a bianco pieno |
| `voteYellow` #D97706 su bianco | 3.3:1 | ✓ per testo 18 bold, ✗ per 12px | usato nei badge grandi: ok, evitare in testi piccoli |
| `Colors.green` (#4CAF50) su bianco (budget "X CR") | 2.8:1 | ✗ | usare token success più scuro (#15803D) |
| `Colors.white38` su blu (bottone disabilitato NextMatchday) | ~2:1 | ✗ | stato disabled leggibile |

## Target touch (minimo ~48×48 dp)

- IconButton standard: 48dp ✓ (azioni riga, filtri).
- Gender buttons Mercato: padding 16/8 → ~36dp altezza ✗.
- Sort chips: ChoiceChip ~32dp ✗ (accettabile per M3 ma al limite: area estesa).
- Bottoni primari 52–56dp ✓.
- Chip progresso formazione: non interattive ma sembrano tali (confusione).

## Text scaling

- Altezze fisse che tronca(no) il testo a scale >1.3: `SizedBox(height: 34/30)`
  nomi giocatore (TeamSummary), slider `height: 140/160`, contatori header.
- Nessun uso di `MediaQuery.textScaler` né test a scala aumentata.
- Redesign: rimuovere altezze fisse sui testi, verificare a 1.3× e 2.0× nei test.

## Semantics / screen reader

- Positivo: `_VoteBadge` ha `semanticsLabel` ("Voto X"/"Senza voto"); IconButton
  hanno `tooltip` in team_page e swap_sheet.
- Mancante: icone di stato senza label (block/money_off nel mercato = nessuna
  spiegazione vocale); card classifica `GestureDetector` senza semantica di
  bottone; avatar `NetworkImage` senza descrizione (decorativi: da escludere
  esplicitamente); chip progresso senza valore letto.

## Solo-colore

- Selezione (verde) accompagnata da icona check ✓.
- Fasce voto: colore + numero ✓ (da mantenere; aggiunta label "SV"/"Media").
- Filtro sesso M/F: colore+lettera ✓.
- Contatori completati: SOLO cambio colore oro ✗ → aggiungere icona check.

## Focus e tastiera (web)

- Nessuna gestione esplicita: né `FocusTraversalGroup`, né focus visibile
  personalizzato; ordine di default accettabile ma non verificato.
- `GestureDetector` (classifica, rank card, gender buttons) NON focusabili da
  tastiera ✗ → sostituire con InkWell/controlli Material focusabili.

## Movimento

- Animazioni presenti minime (AnimatedContainer 200–300ms): nessun rischio serio.
- `MediaQuery.disableAnimations` non consultato; le nuove animazioni dovranno
  rispettarlo dove significative.

## Azioni del redesign

1. Token colore testo con contrasto AA garantito (textSecondary ≥ 4.5:1).
2. Sostituire GestureDetector interattivi con InkWell/bottoni focusabili.
3. Estendere aree tap sotto i 48dp (gender filter, chips).
4. Etichette semantiche per stati disabilitati e contatori.
5. Rimuovere altezze fisse sui testi; widget test con textScaler 1.3.
6. Stato disabled con contrasto sufficiente.
