# Cruscotto KPI

Tre numeri **diversi**, da non sommare né confondere:

- **Download / installazioni** — dagli store.
- **Registrazioni** — account creati (Firebase Auth / gestfyp).
- **Utenti paganti** — account attivati per la stagione (dati di gestfyp).

Un download non è una registrazione, e una registrazione non è un utente
pagante: per giocare serve un account attivato, e l'attivazione avviene fuori
dagli store.

Nessuna metrica è raccolta automaticamente da questa cartella: i numeri si
copiano a mano dalle console a ogni revisione (TASKS.md §1). Non esistono
analytics nell'app (STRATEGY.md §3, punto 7).

## 1 · Funnel e fonti

| Livello | Metrica | Apple (App Store Connect › Analytics) | Google (Play Console › Statistiche) | Altra fonte |
|---|---|---|---|---|
| Visibilità | Impression | Impression | Visitatori della scheda (non sono impression) | |
| Pagina | Visualizzazioni pagina prodotto | Product Page Views | Visitatori della scheda | |
| Conversione store | CVR = installazioni / visualizzazioni | Conversion Rate | Tasso di conversione | |
| Installazioni | Prime installazioni | First-Time Downloads | Acquirenti dalla scheda | |
| Installazioni trattenute | tiene l'app ≥ 1 giorno | — | Acquisizioni trattenute | |
| Registrazione | nuovi account | — | — | Firebase Auth (gestfyp) |
| Attivazione | nuovi account attivati (paganti) | — | — | gestfyp |
| Uso | utenti attivi a giornata (formazione salvata) | Sessioni (solo se l'utente acconsente) | Utenti attivi | formazioni salvate per giornata (gestfyp) |
| Ritenzione | D1 / D7 / D30 | Retention (con consenso) | Ritenzione | — |

Per fonte (ricerca, esplorazione, link, CPP/schede personalizzate) le console
separano già i numeri: è così che si misura se i canali Leghe e Società
portano qualcuno.

Rapporti chiave da calcolare a mano:

- **CVR store** = installazioni / visualizzazioni pagina.
- **Tasso di registrazione** = nuove registrazioni / nuove installazioni (i
  due numeri vengono da fonti diverse: va letto come ordine di grandezza).
- **Tasso di attivazione** = nuovi paganti / nuove registrazioni.

## 2 · Rilevazioni

Una riga ogni 2 settimane, sugli ultimi 14 giorni. Le colonne vuote restano
vuote finché qualcuno non legge il dato: **non si stimano**.

| Periodo | Impression iOS | Visite pagina iOS | CVR iOS | Installazioni iOS | Visitatori Play | CVR Play | Installazioni Play | Registrazioni | Paganti nuovi | Paganti totali | Note |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 02/10-15/10/2026 (base) | | | | | | | | | | | prima dei testi nuovi |

## 3 · Obiettivi

Nessun obiettivo numerico è fissato: senza la base (riga sopra) sarebbe
inventato. Alla prima rilevazione il titolare fissa i valori per i 90 giorni
in DECISIONS.md (D-11).
