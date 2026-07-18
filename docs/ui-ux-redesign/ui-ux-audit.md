# Audit UI/UX — fyp (baseline 457ca2c)

Gravità: **B** bloccante · **A** alto · **M** medio · **B/basso** basso.
"Appr." = richiede approvazione utente (regole/dati/sicurezza). Tutti i problemi
elencati sono risolvibili senza approvazione salvo dove indicato.

## Problemi trasversali

| # | Problema | Grav. | Causa | Impatto | Soluzione |
| --- | --- | --- | --- | --- | --- |
| T1 | Nessun design system: colori, text style, radius e padding inline in ogni widget (`Color(0xFFF8FAFC)` ripetuto ~10 volte, `FontWeight.w900` ovunque) | A | tema mai costruito | incoerenza diffusa, dark mode impossibile | token semantici + `ThemeData` completo |
| T2 | Gerarchia tipografica piatta: quasi tutto bold/w900, differenze affidate solo alla size | A | nessun TextTheme | i numeri importanti non emergono | scala tipografica con ruoli (display/title/body/label/numeric) |
| T3 | Bottoni URLATI IN MAIUSCOLO con letterSpacing ovunque | M | stile ereditato | tono aggressivo, leggibilità ridotta | sentence case, enfasi da peso/colore |
| T4 | Emoji in UI (`Ciao, X 👋`) | B/basso | — | tono incoerente col target professionale | rimozione |
| T5 | Icona "Squadra" = pallone da CALCIO (`sports_soccer`) in un fantasy di tennistavolo | A | svista | mina la credibilità al primo sguardo | icona coerente (racchetta/gruppo) |
| T6 | Errori tecnici grezzi mostrati all'utente (`e.toString()` in login, register, profile, snackbar `Errore: ${state.errorMessage}`) | A | mancata mappatura errori | messaggi Firebase illeggibili | mappatura in copy comprensibile + retry |
| T7 | Spinner full-screen come unico loading (home, team, leaderboard, market) | M | nessuno skeleton | percezione di lentezza | skeleton per liste/card prevedibili, loading locale |
| T8 | Empty state = testo grigio nudo, senza icona né azione | M | — | vicoli ciechi | componente EmptyState con icona+titolo+CTA |
| T9 | AppBar ridefinita a mano identica in 8 pagine (bianca, elevation 0, titolo blu w900) | M | nessun tema AppBar | duplicazione, drift | `AppBarTheme` centrale |
| T10 | Snackbar con colori diretti (verde/rosso/blu) e senza tema | B/basso | — | incoerenza | `SnackBarTheme` + helper |

## Formazione (`/team`) — priorità 1

| # | Problema | Grav. | Impatto | Soluzione |
| --- | --- | --- | --- | --- |
| F1 | La deadline NON è visibile durante composizione/modifica: solo nel riepilogo. Chi sta scegliendo i titolari non vede quanto tempo ha | A | rischio di perdere la scadenza proprio nel momento operativo | barra deadline persistente in testa al flusso (riusa `FinestraBuilder`) |
| F2 | Errore di validazione in snackbar in basso, lontano dalle chip che indicano cosa manca | M | correzione lenta | messaggio contestuale sopra il bottone Salva + enfasi chip esistente |
| F3 | Naming incoerente: tab "DISPONIBILI" vs sezione "Riserve" nel riepilogo vs `MovePlayerToRiserve` | M | disorienta | un solo termine utente: "Riserve" |
| F4 | Chip progresso 12.5px, tap-target nullo (non interattive ma sembrano bottoni) | B/basso | confusione | ridisegno come indicatori chiari di avanzamento |
| F5 | Microcopy panchina "Fino a 5 sostituti" ma il salvataggio richiede esattamente 5 (R3 audit regole) | M | utente convinto di poter salvare con 3 | "Scegli i 5 sostituti in ordine di subentro" |
| F6 | Nel selettore, righe disabilitate con `Opacity 0.4` + icona block rossa: il motivo non è spiegato | M | frustrazione | motivo inline ("Slot 1ª/2ª completi") |
| F7 | `PlayerRow` non mostra il punteggio medio: si scelgono i titolari alla cieca | A | scelta senza dati | badge media/valore nella riga (dato già nel modello) |
| F8 | Dialog "Titolari al completo!" interrompe il flusso a ogni completamento | B/basso | interruzione ripetitiva | ok la prima volta; alternativa CTA inline nel footer |
| F9 | Uscita dalla modifica (X) scarta le modifiche senza conferma | A | perdita lavoro con un tap | conferma se draft ≠ salvato |
| F10 | A finestra chiusa il riepilogo è forzato correttamente, ma se l'utente era GIÀ nel selettore full-screen il route pushato resta aperto (il salvataggio fallirebbe server-side, ma la UI non lo comunica) | M | tentativo di modifica destinato a fallire | il selettore ascolta la finestra e mostra il blocco |

## Mercato

| # | Problema | Grav. | Impatto | Soluzione |
| --- | --- | --- | --- | --- |
| M1 | Lista Acquista non mostra il punteggio medio (solo prezzo e sesso), il brief lo richiede quando disponibile | A | acquisto alla cieca | colonna/badge media con `scoreColor` |
| M2 | Filtri attivi invisibili a pannello chiuso; nessun "azzera filtri" | M | filtri dimenticati, liste "vuote" inspiegabili | chip riassuntive filtri attivi + azzera |
| M3 | Icone di stato disabilitato (block/money_off) senza spiegazione testuale | M | il perché non è chiaro | tooltip/etichetta ("Budget insufficiente") |
| M4 | Budget visibile ma il costo del giocatore non è confrontato (nessun "ti restano X dopo l'acquisto") | B/basso | calcolo mentale | de-prioritizzato: il budget resta visibile in header |
| M5 | Wizard 4 categorie: bottone "Conferma categoria N" grigio disabilitato senza motivo visibile | M | blocco percepito | testo dinamico "Mancano N giocatori" |
| M6 | `TeamSummaryPage` (riepilogo roster) con FAB "Modifica" che copre le card in griglia | B/basso | occlusione | padding già presente; rivisto con bottom bar coerente |
| M7 | Sort "Prezzo ↓" con frecce unicode come label | B/basso | poco leggibile | label esplicite |
| M8 | Progress bar del wizard senza etichetta step (solo colore) | B/basso | orientamento | "Categoria 2 di 4" testuale |

## Home

| # | Problema | Grav. | Impatto | Soluzione |
| --- | --- | --- | --- | --- |
| H1 | Doppia card ridondante: "Posizione" e "Punteggio" mostrano due viste dello stesso `punteggioTotale`; nessuna gerarchia (tutte le card pari livello) | A | dashboard piatta | una sola fascia di metriche (posizione+punti), azione del giorno in cima |
| H2 | L'azione richiesta (schierare/completare mercato) è sotto il saluto e le metriche | A | l'utente non sa cosa fare | ordine: 1) azione richiesta 2) giornata 3) metriche 4) resto |
| H3 | `TopPlayersSlider` mostra sempre "SV" anche quando esiste `punteggioMedio` | M | dato falso a video | usare il dato reale (R4) |
| H4 | `LastMatchdayPage` (dettaglio giornata) È MOCK (R1) | A | dettaglio finto | ricostruzione su `GiornataScoreModel.dettaglio` reale |
| H5 | Countdown chip "In corso" anche prima dell'inizio giornata (R2) | M | informazione errata | copy correto ("Bloccata, inizia tra…") |
| H6 | Saluto 28px + emoji occupa la parte più preziosa dello schermo | M | spazio sprecato | header compatto |

## Classifica e dettaglio utente

| # | Problema | Grav. | Impatto | Soluzione |
| --- | --- | --- | --- | --- |
| C1 | Card classifica: nessuna affordance di tap (nessun chevron/inkwell) | M | dettaglio non scoperto | InkWell + affordance |
| C2 | Posizioni 2/3 con grigi/bronzo hard-coded fuori palette | B/basso | incoerenza | token dedicati |
| C3 | Dettaglio utente: sheet senza punteggi per giocatore quando la formazione non esiste; sezione "Rosa Completa" ambigua | B/basso | comprensione | copy e stati espliciti |
| C4 | `_VoteBadge` mostra `punteggioMedio` etichettato implicitamente come voto (R4) | M | semantica confusa | label "Media" |
| C5 | Su desktop la DraggableScrollableSheet full-width è innaturale | M | esperienza web scadente | dialog laterale/centrale sopra breakpoint |

## Profilo

| # | Problema | Grav. | Impatto | Soluzione |
| --- | --- | --- | --- | --- |
| P1 | Errore stream mostrato grezzo (`Errore: $error`) | M | illeggibile | stato errore standard |
| P2 | "Reimposta password" invia subito la mail al tap, senza conferma | M | azione a sorpresa | conferma leggera + feedback esito |
| P3 | Nessuna voce regolamento/supporto/versione app | M | il regolamento esiste solo post-mercato | voce "Regolamento" che riusa la pagina esistente |
| P4 | Elimina account: dialog denso, error `e.toString()` | M | fiducia | copy chiaro, errore mappato (flusso e sicurezza INVARIATI) |

## Auth + Onboarding

| # | Problema | Grav. | Impatto | Soluzione |
| --- | --- | --- | --- | --- |
| A1 | Errori Firebase grezzi in testa alla card | A | "Exception: …" a video | mappatura messaggi |
| A2 | Register: 5 campi + avatar in un'unica colonna senza indicazioni requisiti password | M | tentativi falliti | helper text requisiti, errori per campo |
| A3 | Onboarding: CTA oro usato SOLO qui (gerarchia colore incoerente) | B/basso | incoerenza | CTA primaria standard |
| A4 | Su desktop le pagine auth sono una colonna mobile centrata senza limite armonico | M | aspetto "allargato" | max width + layout dedicato |

## Flussi end-to-end verificati (esito sintetico)

1. Registrazione → onboarding → mercato: coerente, errori grezzi (A1/A2).
2. Completamento rosa: wizard funziona; scoperta filtri debole (M2), budget ok.
3. Formazione prima volta: flusso guidato valido; deadline invisibile (F1).
4. Correzione selezione: toggle nel selettore ottimo (righe stabili, deselezione 1 tap).
5. Salvataggio → riepilogo: redirect corretto, feedback snackbar ok.
6. Dopo scadenza: riepilogo forzato ok; caso selettore aperto (F10).
7. Classifica → dettaglio: funziona; scoperta del tap debole (C1).
8. Errori di rete: timeout callable gestiti con messaggi chiari (buono); stream
   profilo con retry assente in Home (solo messaggio).
9. Liste lunghe: catalogo ~1400 con ListView.builder + cache: ok.
10. Dati mancanti: fail-open finestra documentato; card che spariscono silenziosamente
    in Home (LastMatchday/IncompleteLineup) rendono la dashboard "vuota" senza spiegare.
