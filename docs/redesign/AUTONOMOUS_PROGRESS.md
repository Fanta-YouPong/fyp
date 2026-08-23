# Redesign autonomo — stato

> File di stato della sessione autonoma di redesign visivo.
> **Si rilegge prima di iniziare una schermata e si aggiorna dopo averla chiusa.**

## Posizione

| | |
|---|---|
| Repo | `Fanta-YouPong/fyp` |
| Branch | `redesign/autonomous-full-redesign` |
| Base | `17173f2` |
| HEAD | _aggiornato a ogni checkpoint_ |

## Reference — ordine di autorità applicato

1. **Regolamento di gioco** (`lib/core/constants/fyp_rules.dart`, `score_colors.dart`,
   `schieramento_window.dart`) — vince su tutto.
2. **Accessibilità e piattaforma** — target 48dp, contrasto AA, nessuno `scaleX`,
   nessun ritaglio finto.
3. **`design/current/`** — token e metriche di componente congelati (18 sorgenti,
   SHA-256 in `SOURCE_DIGESTS.sha256`).
4. **Claude Design approvato, READ-ONLY** — progetto `7b0ce218-afb1-4a91-a582-256644559b7a`,
   `ui_kits/app/*.jsx` + `components/**`. **È la fonte della COMPOSIZIONE delle
   schermate**, che `design/current/` non contiene. Letto via `DesignSync`, mai scritto.
5. `docs/design-deviations.md`.
6. Codice Flutter reale.

`design/screenshots/*.png` **non** è autorità geometrica né tipografica
(renderizzati senza Manrope/Archivo: testo sovrapposto e troncato).

### Mappa schermata → reference del kit

| Schermata app | Reference |
|---|---|
| Home / Oggi | `ui_kits/app/OggiScreen.jsx` (01) |
| Squadra · Formazione / Rosa / Pagelle | `ui_kits/app/SquadraScreen.jsx` (05) |
| Selettore titolari | `ui_kits/app/SelettoreScreen.jsx` (06) |
| Mercato | `ui_kits/app/MercatoScreen.jsx` (22) |
| Classifica | `ui_kits/app/ClassificaScreen.jsx` (30) |
| Profilo | `ui_kits/app/ProfiloScreen.jsx` (16) |
| Pagella / breakdown | `ui_kits/app/PagellaScreen.jsx` (03) |
| Leghe private | `ui_kits/app/LegheScreen.jsx` (13) |
| Accesso | `ui_kits/app/AccessoScreen.jsx` (18) |
| Shell / bottom nav / TopBar / Body | `ui_kits/app/AppShell.jsx` |
| Notifiche, Ultima giornata, Calendario, Onboarding | **REFERENCE_MISSING** — vedi sotto |

## Inventario schermate

| # | Schermata | Rotta | Stato |
|---|---|---|---|
| 1 | Home / Oggi | `/home` | **DONE** |
| 2 | Squadra / Formazione | `/team` | **DONE** |
| 3 | Mercato | `/market` | **DONE** |
| 4 | Classifica | `/leaderboard` | **DONE** |
| 5 | Profilo | `/profile` | **DONE** |
| 6 | Pagella / voto breakdown | dentro `/team`, `/home` | IN PROGRESS |
| 7 | Ultima giornata | `/home` → dettaglio | TODO |
| 8 | Leghe private | `/leghe`, `/leghe/:id`, `/leghe/nuova`, invito | TODO |
| 9 | Notifiche | `/notifications` | TODO |
| 10 | Navigation shell | globale | TODO |
| 11 | Dialog / bottom sheet / snackbar | globale | TODO |
| 12 | Altre rotte utente (login, registrazione, password, onboarding, calendario, top players, manutenzione, account bloccato, splash) | varie | TODO |

## DONE

### 1 · Home / Oggi — reference `ui_kits/app/OggiScreen.jsx`

**Ricomposizione, non riverniciatura.**

| Prima | Ora |
|---|---|
| Saluto «Ciao, X» + squadra dentro il corpo scorrevole | **Testata fissa**: avatar (→ Profilo), «Oggi», nome squadra, campanella |
| Superficie navy = countdown della **prossima** giornata | Superficie navy = **verdetto** dell'ultima giornata calcolata; la prossima scende ad avviso contestuale |
| Ultima giornata = riga bianca con `+ 57` letto come variazione | Totale di giornata a 46 in Archivo, dentro il comando, con «Vedi il verdetto» |
| Due avvisi in fila sulla rosa incompleta | **Un** avviso, con il numero degli atleti mancanti |
| Metric card: icona in cima, etichetta in fondo | Etichetta, cifra, riga di contesto — nell'ordine in cui si leggono |
| Ritmo verticale a 24 | Ritmo a 12 (`space-md`), come il corpo del design |
| Bottone primario blu d'azione | Bottone primario **inchiostro di brand** (navy) |

**Componenti condivisi nati qui** (`lib/core/widgets/`): `CommandSurface`,
`DeltaChip`, `PageHeader`, `NavRowCard`, `PlayerRowCard`, `CategoryBadge`,
`SlotTile`, `BudgetRing`, `AppSegmented`, `DashedBorder`; riscritti
`StatusBanner` (geometria del Banner del DS), `MetricCard`, `SectionHeader`,
`PlayerAvatarCircle` (ripiego tinto della categoria).

**Estrapolazione dichiarata.** Il design mostra *sempre* un verdetto. Quando non
c'è ancora alcun punteggio, qui la superficie di comando passa alla prossima
giornata invece di lasciare la Home senza comando. La regola «un solo blocco
navy per schermata» è resa esplicita nel codice da `HomeCommandArea`.

**Dato non disponibile, non inventato.** Il design mostra accanto alla posizione
una pastiglia di variazione (`▲4 POSIZIONI`) e la riga `128 → 124`: la posizione
precedente non è nel modello, e la pastiglia non compare invece di mostrare uno
zero che significherebbe «invariato».

**Verifica su device** — OnePlus Nord AC2003, Android 12, flavor `beta`.
`ambiente=beta projectId=fanta-youpong-beta` letto da logcat.

### 2 · Squadra / Formazione — reference `ui_kits/app/SquadraScreen.jsx` + `SelettoreScreen.jsx`

**La formazione si guarda come una formazione, non come una lista.**

| Prima | Ora |
|---|---|
| 16 righe a piena larghezza, 11 titolari indistinti | **griglia a tre colonne** divisa nei due blocchi del regolamento, con la quota di ciascuno scritta |
| panchina come altre 5 righe | **catena di subentro**: caselle numerate separate da chevron, slot liberi a contorno tratteggiato |
| a finestra chiusa la pagina non diceva NULLA | **fascia di stato sempre presente**, che distingue «punteggi in calcolo» / «non ancora aperte» / «bloccata» e porta il motivo per esteso |
| bottone blu «SALVA FORMAZIONE» dentro un padding | **barra d'azione** con bordo superiore, che porta lo stato accanto al comando |
| selettore: contatori su `brandBlue`, completo segnalato dal solo colore `gold` | tessere sulla superficie di comando (`brandDark`), completo con la **spunta** |
| selettore: riga non selezionabile = opacità 0.4 e icona di divieto | riga spenta **con il motivo scritto**: «Blocco alto già completo · 5 su 5» |
| riga atleta: superficie e raggio propri, media `7.5` col punto | `PlayerRowCard` condiviso, dorso di categoria, `VoteBadge` con `7,5` |
| rosa: `Card` generica, avatar con la stessa icona per tutti | riga atleta, avatar con le iniziali tinte della categoria |
| tab `TITOLARI` / `PANCHINA` / `DISPONIBILI` | sentence case, e la sezione Formazione/Rosa passa alla **sottolineatura** (era una pastiglia, la forma dei filtri) |
| totale della formazione storica: terza superficie navy | `CommandSurface`, totale a 46 in Archivo, `71,5` all'italiana |

**Codice morto rimosso.** `LineupLockBadge` non era montato da nessuna parte: la
sua distinzione fra i tre motivi di blocco è stata **portata nella fascia di
stato**, dove si vede, e il widget cancellato invece di essere riverniciato.

**Accessibilità sopra il design.** Il design tronca il nome dell'atleta con
l'ellissi su una riga sola. Sopra il 130% di scala del testo l'ellissi
*cancella* il nome, e perdere contenuto quando si ingrandisce il testo è ciò che
l'accessibilità vieta: la riga concede una seconda riga. Registrato in
`docs/design-deviations.md`.

**Un'età non plausibile non si annuncia più.** Era `Non disponibile` dentro la
riga di contesto: l'unica parola lunga della riga, per un dato che l'utente non
può comunque fornire.

### 3 · Mercato — reference `ui_kits/app/MercatoScreen.jsx`

| Prima | Ora |
|---|---|
| barra di avanzamento a quattro tacche + riga «BUDGET RESIDUO 86 CR» | **superficie di comando** con anello di completamento rosa, crediti, barra di spesa e la riga che lega le due cose: «264 spesi su 350 · servono almeno 3 CR per gli slot mancanti» |
| l'avanzamento misurava a che PAGINA si era | **quattro quote di categoria** sempre a schermo: quanti atleti hai e quanti ne servono — il vincolo del regolamento |
| slot libero = bordo pieno su fondo attenuato (il linguaggio di una riga *disabilitata*) | **contorno tratteggiato** + sigla di categoria: uno slot vuoto non è disabilitato, è vuoto |
| riga acquistata = `ListTile` con la stessa icona di persona per tutti | riga atleta condivisa, dorso di categoria, avatar con le iniziali tinte |
| «Acquista»: contatori su `brandBlue`, completo segnalato dal solo colore `gold` | tessere sulla superficie di comando, spunta di completamento, e i **crediti** entrano fra i contatori invece di stare nell'AppBar come se fossero un'azione |
| riga non acquistabile = `Opacity(0.4)` e un'icona | riga spenta **con il motivo**: «Ti mancano 4 CR per prenderlo» oppure «1ª categoria già completa» — due situazioni diverse, due rimedi diversi |
| bottone «CONFERMA CATEGORIA 2» urlato, spento senza spiegazione | barra d'azione che porta lo stato: «Ti mancano 2 atleti di 2ª categoria» |
| SnackBar costruite a mano | `showAppSnack`, con `successInk` al posto di `selectedInk` per gli esiti |

**Difetto FUNZIONALE trovato e corretto (categoria 2, P0).** L'`InkWell` della
riga atleta era montato come overlay *sopra* il contenuto: intercettava ogni
tocco, compresi quelli destinati ai bottoni in coda. Nel Mercato il «Rimuovi dal
roster» aveva smesso di funzionare, e guardando lo schermo non si vedeva nulla
di strano — l'ha trovato il test del Mercato. Ora l'`InkWell` è il **genitore**
del contenuto, e c'è un test di regressione dedicato.

### 4 · Classifica — reference `ui_kits/app/ClassificaScreen.jsx`

| Prima | Ora |
|---|---|
| casella della posizione: cerchio 40×40 con bordo 2px, ordinale «12º», e il corpo che **scendeva a 12** oltre il centesimo posto | casella quadrata a raggio `sm` che **cresce col contenuto**: rimpicciolire un numero per farlo entrare è ciò che il design vieta |
| riga «sei tu»: fondo accento al 5%, bordo al 50%, distintivo «TU» — che spariva proprio nella riga ancorata, dove quella riga *è* l'utente | **la stessa riga su superficie navy**, come nel design |
| punteggio `78,5` scritto `toStringAsFixed(1)` col punto | all'italiana, in Archivo tabulare |
| due stati d'errore artigianali quasi identici | `ErrorState` condiviso |
| «Classifica non ancora disponibile»: icona 56 fuori scala, titolo in peso 900 | `EmptyState` condiviso |
| riga ancorata con ombra verso l'alto | fascia fissa con bordo superiore |
| «Top 50 —» come striscia di testo a 12px | `StatusBanner`, che dice anche *cosa succede alla tua posizione* |
| `ChoiceChip` grezze | `AppFilterChip`, con l'accento viola che distingue la classifica di giornata dalla generale |

**Migliori giocatori** (`/top-players`, la vista «Atleti» del design): riga
atleta condivisa, tre righe di metadati ridotte a una, e il valore della chip
passa alla **pastiglia del voto** quando è un voto — i conteggi (rose,
titolari) restano un chip a parte, perché non si leggono sulla scala dei voti.

### 5 · Profilo — reference `ui_kits/app/ProfiloScreen.jsx`

| Prima | Ora |
|---|---|
| avatar centrato, nome in 24, squadra scritta con `textDisabled` (il token del controllo *disabilitato*) | avatar a sinistra e identità accanto, in una riga sola |
| **nessuna metrica**, benché punteggio e rosa fossero già nello stream | due `MetricCard` con i dati già caricati |
| quindici `ListTile` sciolte, separate da `Divider(height: 32)` e intestazioni blu in peso 700 | **gruppi**: una card per sezione, divisore interno, `SectionHeader` |
| ogni voce alta due righe (titolo + sottotitolo) ⇒ trenta righe di pagina | riga alta una riga, il contesto a destra |
| «Versione» nel titolo **e** «Versione 1.2.3» nel sottotitolo | il valore non ripete la parola del titolo |
| «Logout» e «Elimina Account» come righe qualsiasi | righe `danger`: rosso, e **senza chevron** — non si sta andando da nessuna parte |

**Estrapolazione dichiarata.** Il design mostra tre metriche (posizione,
miglior giornata, media). Qui ne compaiono **due**: quelle che i dati già
caricati permettono di scrivere. Aggiungere le altre significherebbe
interrogare altre collezioni dal Profilo — una modifica di comportamento, non
di presentazione.

## IN PROGRESS

- **Pagella / voto breakdown** — prossima.

## BLOCKED

_(nessuna)_

## REFERENCE_MISSING

Schermate reali dell'app che il Claude Design approvato **non ricostruisce**
(dichiarato in `ui_kits/app/README.md`: «Non ricostruite (nessuna fonte visiva
nell'export o nel repo): registrazione, onboarding, dettaglio lega, centro
notifiche, regolamento, documento di tesseramento, account bloccato,
manutenzione»).

Per queste si **estrapola dal sistema** (token, componenti, schede guideline) e
lo si dichiara qui, schermata per schermata.

## Device validation

| | |
|---|---|
| Device | OnePlus Nord AC2003 · Android 12 (API 31) |
| Transport USB | `014c10de` — disponibile |
| Transport Wi-Fi | `192.168.0.17:38335` — disponibile (preferito) |
| Flavor | `beta` · `--dart-define=FYP_ENV=beta` · `com.mav.fyp.beta` |
| Progetto atteso | `fanta-youpong-beta` |

_Evidenze per schermata: sotto ogni voce DONE._

## Difetti rinviati

| # | Schermata | Difetto | Categoria | Severità | Dove si chiude |
|---|---|---|---|---|---|
| D-01 | Home | La scheda «Pagelle» che il design mostra come terza voce della pagina Squadra è un **punto d'ingresso nuovo**: la navigazione per giornata è stata rimossa di proposito da `team_page.dart:227-231`. Riaggiungerla è una decisione di prodotto, non di presentazione | 2 COMPORTAMENTO | P2 | serve decisione di prodotto |
| D-02 | Home | Etichetta della tab «Home» contro il titolo di pagina «Oggi»; il design chiama la destinazione *Oggi* con l'icona `bolt` | 1 DESIGN | P2 | schermata 10 (shell) |
| D-03 | Squadra | Il **selettore titolari** a schermo intero non è raggiungibile con una formazione già completa: verificato da test e revisione del codice, non fisicamente | 4 SOLO AMBIENTE | P2 | serve un account senza formazione salvata |
| D-04 | Classifica | Il design mostra una vista segmentata **Utenti / Atleti**. Nell'app sono **due rotte separate** (`/leaderboard` nella shell, `/top-players` fuori): unirle è una decisione di navigazione, non di presentazione | 2 COMPORTAMENTO | P2 | serve decisione di prodotto |

## Fixture beta

### F-01 · calendario visibile per la review della Home — **APERTA**

`fanta-youpong-beta` non ha alcuna `fantagiornate`, quindi la card della
prossima giornata mostrava lo stato vuoto «Calendario in arrivo» e la sua forma
reale non era verificabile sul device.

| | |
|---|---|
| Documento | `fantagiornate/redesign-review-2026-08-23` — **id nuovo, nessun documento esistente toccato** |
| Contract | `FantagiornataModel` (`numero`, `tipo`, `stato`, `aperturaAt`, `dataInizio`, `dataFine`) |
| Snapshot | `exists: false`, verificato prima della scrittura |
| Scrittura | create-only con precondizione Firestore `exists: false` — non può sovrascrivere nulla |
| Restore | cancellazione dallo snapshot + rilettura che verifica l'assenza |
| Strumento | adapter `tool/beta_fixtures/firebase_rest.js`, che **rifiuta ogni progetto diverso da `fanta-youpong-beta`** |

`config/market`, gli account fixture e i documenti condivisi **non sono
toccati**: il comando `scenario` del tool ufficiale riscriverebbe anche
`config/market`, il cui backup su disco è più vecchio dello stato attuale, e il
suo `restore` riporterebbe indietro un valore che non è mio.

**Ciclo applicato e restaurato una volta per ogni review che ne ha bisogno**,
non lasciata aperta fra una schermata e l'altra: `snapshot` → `apply` →
review → `restore` → `verify`. Esito dell'ultimo restore: `removed: 1`,
`exists = false`.

### F-02 · mercato aperto per la review della composizione rosa

A mercato chiuso la pagina Mercato mostra **solo** il listino in
consultazione: testata col budget, quote di categoria, slot liberi e barra di
conferma — cioè l'intera ricomposizione — non sono raggiungibili.

| | |
|---|---|
| Documento | `config/market` — **esistente e condiviso** |
| Snapshot | tutti e cinque i campi grezzi (wire), registrati prima della scrittura |
| Scrittura | PATCH del **solo** `isMercatoAperto`; gli altri quattro campi vengono riscritti identici a se stessi |
| Restore | riscrittura dei campi originali dallo snapshot + rilettura che verifica il valore del campo |
| Finestra | i minuti della review, poi restore immediato |

## Prossima schermata

Home / Oggi (in corso) → Squadra / Formazione.
