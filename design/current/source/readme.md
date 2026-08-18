# FantaYouPong — design system

Sistema di design del **FantaYouPong (FYP)**, il fantasy del **tennistavolo
italiano**: si costruisce una rosa di atleti veri con un budget in crediti, si
schiera una formazione entro la deadline della giornata, e i voti reali del
campionato diventano punti. È un prodotto **in italiano**, per un pubblico che
conosce il tennistavolo e vuole uno strumento operativo, non un gioco d'azzardo.

Questo sistema descrive il **redesign FYP 2.0** («Blu di gara»), non lo stato
storico dell'app.

## Prodotti

| Prodotto | Cos'è | Qui dentro |
|---|---|---|
| **App utente** (Flutter, iOS + Android, build web) | registrazione, mercato, formazione, pagelle, classifiche, leghe private | `ui_kits/app/` — 10 schermate click-through |
| **GestFYP** (backend + amministrazione) | Cloud Functions, security rules, strumenti admin, repo separato | **non fornito**: nessuna interfaccia admin ricostruita |

Un solo tema, chiaro. **La dark mode non esiste** ed è rimandata per decisione
di prodotto: non inventarla.

## Fonti usate

- **Codebase** montata in sola lettura: `fyp-main/` — app Flutter, 207 file in
  `lib/`. Repo di origine: `github.com/Fanta-YouPong/fyp` (privato).
- **Redesign FYP 2.0**: progetto Claude Design
  `1e455d10-1a62-45bc-8618-24fe956fa250` («Audit della codebase», 84 path).
  **Non allegato**: non ho letto i suoi sorgenti. Ne conosco i valori attraverso
  `fyp-main/docs/design-export-inventory.md`, che li misura token per token, e
  attraverso i 48 mockup PNG in `fyp-main/design/screenshots/` (numerati come le
  41 schermate dell'export: `01.png` = Oggi, `22.png` = composizione rosa…).
  Nove di quei mockup sono copiati in `reference/` come confronto visivo.
- **Documenti di progetto letti**: `docs/ui-ux-redesign/design-system.md`,
  `design-direction.md`, `final-report.md`, `docs/design-export-inventory.md`,
  `docs/handoff-design-system.md`, `README.md`.
- **Codice letto**: `lib/core/theme/{app_colors,app_theme,app_tokens,score_colors}.dart`,
  `lib/core/widgets/*` (vote_badge, status_banner, counters_header, metric_card,
  section_header), `lib/features/team/widgets/player_row.dart`.
- **Font e immagini**: presi dal repo (`assets/fonts/`, `assets/logo.png`,
  `assets/animations/fyp_loader/`), copiati in `assets/`.

> **Dove repo ed export divergono, qui vince l'export**: è il redesign, ed è
> quello che il prodotto sta diventando. La colonna «oggi nel repo» resta
> annotata sotto, in *Scostamenti dal codice attuale*, perché chi implementa
> deve sapere quale numero cambierà.

## Indice

| File | Cosa |
|---|---|
| `styles.css` | punto d'ingresso: solo `@import` |
| `tokens/colors.css` | colore: brand, neutri, semantici, categorie, podio, scala voti |
| `tokens/typography.css` | 6 slot di testo + 5 slot numerici + etichetta tecnica + gradini icona |
| `tokens/spacing.css` | scala base 4, padding di pagina, breakpoint, larghezze |
| `tokens/radius.css` | raggi e spessori di tratto |
| `tokens/components.css` | metriche dei componenti: geometrie che non sono token globali |
| `tokens/elevation.css` | 4 livelli d'ombra + opacità |
| `tokens/motion.css` | 4 durate, 3 curve, `prefers-reduced-motion` |
| `tokens/fonts.css` | `@font-face` di Manrope e Archivo |
| `tokens/base.css` | reset minimo e default tipografici |
| `components/core/` | `Button`, `CategoryBadge`, `DeltaChip`, `VoteBadge` |
| `components/feedback/` | `Banner` |
| `components/domain/` | `PlayerRow`, `RankRow`, `SlotTile`, `BudgetRing`, `ScoreLedger`, `PlayerAvatar` |
| `guidelines/*.card.html` | 22 schede di fondamenta (Colors, Type, Spacing, Brand) |
| `ui_kits/app/` | ricostruzione click-through dell'app — vedi il suo `README.md` |
| `templates/app-screen/` | punto di partenza per progetti che consumano il sistema: cornice del telefono + lista atleti già composta |
| `assets/` | logo, livelli del loader, font `.ttf` con licenze OFL |
| `reference/` | mockup dell'export, per confronto visivo — **non autoritativi per la tipografia**, vedi il loro `README.md` |
| `SKILL.md` | intestazione Agent Skill per l'uso fuori da qui |

---

## CONTENT FUNDAMENTALS

**Lingua: italiano, sempre.** Nessuna stringa in inglese rivolta all'utente,
nemmeno «loading» o «ok». I termini di dominio sono quelli del gioco:
*giornata*, *rosa*, *formazione*, *titolari*, *panchina*, *pagella*, *crediti*
(`CR`), *mercato*, *lega*, *blocco alto* / *blocco basso*, *categoria* (1ª…4ª),
*S.V.*

**Dai del tu, senza mai dire «io».** «Hai fatto 78,5», «Ti mancano 3 atleti»,
«Scegli i titolari». Il prodotto non si presenta come una persona e non si scusa
in prima persona: descrive lo stato e propone l'azione.

**Sentence case ovunque.** Titoli, bottoni, etichette di campo. L'unica
eccezione è lo slot `label` (11px, tracking .1em), che è maiuscoletto per
funzione: `POSIZIONE`, `TOTALE GIORNATA`, `CREDITI`. Mai maiuscolo urlato dentro
una frase.

**Niente emoji. Mai.** Nemmeno nei messaggi di successo, nemmeno nel saluto
della home. Il tono è sportivo-editoriale, non chat.

**Numeri all'italiana.** Virgola decimale (`8,4`, `78,5`, `412,5`), punto per le
migliaia (`1.204`). Un voto assente si scrive `S.V.` con i punti — non `SV`, non
`0`, non `-`.

**Ogni divieto porta il suo motivo, con i numeri.** È la regola di copy più
importante del prodotto:

- ✅ «Blocco alto già completo · 5 su 5» ✕ «Non disponibile»
- ✅ «Conferma rosa · mancano 3» ✕ un bottone grigio senza spiegazione
- ✅ «Scegline altri 2 dal blocco basso per continuare» ✕ «Selezione non valida»
- ✅ «Gli scontri diretti richiedono almeno 4 membri, in numero pari.» ✕ «Lega non pronta»

**L'accordo di numero si rispetta anche a 1.** Le stringhe con un conteggio
hanno sempre la variante singolare: «ne manca 1» / «ne mancano 2», «Conferma
rosa · manca 1» / «· mancano 3», «Scegline ancora 1» / «Scegline altri 2». Un
«ne mancano 1» sfregia una schermata altrimenti curata, ed è il difetto più
facile da lasciare in giro quando il numero arriva da una variabile.

**Gli stati si dichiarano, non si lasciano intuire.** «Bozza salvata»,
«Salvata alle 9:12 · nessuna modifica da salvare», «Giornata 6 calcolata · 2 ore
fa», «Formazione valida · si blocca tra 04:12». Se qualcosa è successo, la
schermata lo scrive con l'ora.

**Gli errori sono in italiano comprensibile e suggeriscono l'uscita.**
«Email o password non corretti. Controlla i dati, oppure reimposta la password.»
Mai `FirebaseAuthException`, mai `Exception: …` a video: nel codice passa tutto
da `friendlyError()`.

**I titoli sono corti e concreti**: `Oggi`, `Pagella`, `Classifica`, `Leghe`,
`La tua rosa`, `Scegli i titolari`, `Bentornato`. Il sottotitolo porta il
contesto temporale: «Giornata 6 · 78,5 punti», «La giornata 7 si chiude domenica
alle 14:45».

**Il verbo del bottone dice cosa succede**: `Entra`, `Scegli`, `Conferma rosa`,
`Vedi il verdetto`, `Modifica`, `Crea`, `Fine`. Mai `Invia`, mai `OK` da solo.

**Il puntino medio `·` è il separatore di casa.** Unisce fatti brevi sulla
stessa riga: «5 membri · membro», «3ª · 12 presenze a voto», «11 slot · 1
sostituzione · 1 voto politico». Le frecce `→` `▲` `▼` e la lineetta `−`
(meno tipografico, non il trattino) compaiono nei numeri: «128 → 124», «▼1 · a
−9,0».

---

## VISUAL FOUNDATIONS

### Il carattere del sistema

Sportivo-editoriale, sobrio, denso di dati. Fondo chiaro freddo, card bianche
separate da **bordi e non da ombre**, e **una sola superficie scura** — il navy
di brand — riservata a ciò che conta di più nella schermata. Ogni schermo ha al
massimo un blocco navy: se ne compaiono due, uno dei due non è importante.

### Colore

- **Due blu, due mestieri.** `--fyp-brand-ink` `#042E65` è l'inchiostro:
  titoli, numeri, superfici di enfasi, bottone primario. `--fyp-brand` `#0F64A6`
  è l'azione testuale: link, «Fine», «Password dimenticata?», focus. Il blu
  elettrico Tailwind `#1D4ED8` che si trova ancora nel codice è un drift, non il
  brand.
- **Fondo `#EEF1F5`**, freddo: serve a far staccare il bianco delle card.
- **Modello a tripletta.** Ogni famiglia semantica ha tinta (bordo/segno),
  `-soft` (superficie) e `-ink` (testo sopra il soft). Non si usa mai una tinta
  con opacità per ottenere il fondo: l'alpha calcolato non regge il contrasto AA
  su tutte le fasce.
- **La scala voti è regola di gioco**, non una scelta estetica: `S.V.` grigio,
  ≤4 rosso, 4-6 arancio, 6-8 ambra, 8-10 verde, ≥10 verde scuro. Le soglie
  vivono in un solo posto.
- **Il colore non è mai l'unico segnale.** Accanto alla tinta c'è sempre
  un'icona o una parola: la spunta nel contatore completo, la freccia nel delta,
  la cifra dentro la pastiglia.
- Contrasto AA garantito: `#0F64A6` su bianco ≈ 4,6:1 · bianco su `#0F64A6` ≈
  6,2:1 · `#042E65` su bianco ≈ 13:1.

### Tipografia

- **Manrope** per l'interfaccia (400/500/600/700/800), **Archivo** per i numeri
  (700/800, sempre `tnum`). Due famiglie, nessuna terza. IBM Plex Mono compare
  nell'export solo nelle didascalie dei documenti di design: **non è un font
  dell'app** e non è incluso qui.
- Sei slot di testo, cinque slot numerici — vedi le schede `Type`. I numeri sono
  un asse separato: stesso posto in pagina, famiglia diversa a seconda che il
  contenuto sia parola o cifra.
- **Cifre tabulari obbligatorie** su ogni numero. Senza, in una colonna di
  punteggi le cifre ballano fra le righe e la classifica sembra rotta.
- **Etichetta tecnica** (`--fyp-technical-*`): Manrope **700**, tracking
  `.08em`, maiuscoletto dove previsto. È il micro-testo di sistema — `UFF.`,
  `2 ORE FA`, `MIN 8`, `BUILD 214`, `CODICE: DEADLINE-EXCEEDED`. Nel vecchio
  export questi 22 elementi erano in IBM Plex Mono; il sistema ha due famiglie e
  non una terza, e il tracking largo fa il lavoro che faceva il monospazio:
  separa i caratteri e segnala «dato di sistema, non prosa». Il discrimine è il
  contenuto, non il contenitore: **informazione principalmente numerica →
  Archivo**, **micro-etichetta testuale tecnica → Manrope 700**.
- Titoli in peso 800 con tracking negativo (`-.03em` sul display): la
  compattezza è parte dell'identità.

### Superfici, bordi, ombre

- **Card**: bianca, bordo `1px #E2E8F0`, raggio `14`, ombra `0` per default.
  L'ombra `elevation-1` (`0 1px 2px rgba(15,23,42,.08)`) si usa solo sulle righe
  di lista, che devono staccarsi dal fondo. `elevation-2` per sheet e menu,
  `elevation-3` per i dialog.
- **Niente gradienti** su superfici. L'unica sfumatura del sistema è il
  radiale del loader di avvio (`#043373` → `#012452`) e l'arco conico
  dell'anello budget, che è un dato, non una decorazione.
- **Il dorso di categoria** — bordo sinistro 3px colorato sulla riga atleta — è
  il dispositivo visivo più riconoscibile del redesign. Va usato solo lì (riga
  atleta, slot di pagella, card di slot mancante), mai come accento decorativo
  su una card qualsiasi.
- Raggi globali: `6` chip e micro-etichetta · `9` chip e casella indice · `12`
  bottone e campo · `14` card e riga · `18` card di comando · `22` bottom sheet ·
  `999` pillole.
- **La pastiglia del voto non usa `xs`.** Il suo raggio dipende dal contesto —
  `pagella` 8 · `riga` 9 · `verdetto` 9 · `dettaglio` 10 — ed è una **metrica di
  componente**, non un gradino della scala globale: vive in
  `tokens/components.css` insieme a larghezza minima, altezza e corpo della
  cifra. Una geometria di componente non si piega sul gradino globale più
  vicino, e la scala globale non guadagna un gradino per un solo widget.
- **Trasparenza e blur**: quasi assenti. L'unico uso è il bianco al 10-16% sopra
  il navy (casella dell'indice della riga «sei tu», traccia dell'anello, tile
  del blocco alto). **Nessun vetro smerigliato, nessun backdrop-filter.**

### Immagini

Il prodotto non ha fotografia. Le uniche immagini sono il **logo** e i **livelli
del loader** (racchetta rossa, retro nero, taglio, pallina, linee d'impatto):
resa fotografica, luce fredda, nessun filtro, nessuna grana. Gli avatar sono
foto caricate dagli utenti, tonde, con ripiego sulle iniziali su fondo tenue
della categoria — l'errore di rete non si mostra mai.

### Movimento

Solo funzionale, e corto: `120ms` per la pressione, `200ms` per un cambio di
stato, `320ms` per l'ingresso di un pannello, `1600ms` per un numero che sale.
**Nessuno shimmer**: gli skeleton sono statici, blocchi grigi fermi.
`prefers-reduced-motion` azzera tutte le durate. Non esistono bounce, non
esistono transizioni di pagina animate.

### Stati interattivi

L'app è nata mobile e **non ha hover**: sul touch esistono press e stato
selezionato. Per il web questo sistema dichiara le regole mancanti, che sono
convenzioni del kit e non dell'export:

| Stato | Regola |
|---|---|
| hover | `filter: brightness(1.08)` sulle superfici piene, nessuno spostamento |
| press | `filter: brightness(.94)`, nessun ridimensionamento (niente «shrink») |
| focus | anello `2px` in `--fyp-brand`, offset `2px`, sempre visibile |
| selected | fondo `--fyp-owned-soft` + bordo `--fyp-owned-border` + spunta verde piena |
| disabled | fondo `--fyp-surface-dim`, testo `--fyp-text-disabled`, **etichetta che spiega** |
| bloccato (riga) | opacità `.55` sull'avatar, motivo scritto in `--fyp-warning-ink` |

### Layout

Colonna singola sotto i 600px con bottom navigation; da 600 a 1023 contenuto
centrato a 720px con NavigationRail; da 1024 rail estesa e contenuto a 1080px.
I form non superano mai 440px. Padding di pagina 18px. **Target touch minimo
48px**, senza eccezioni. Gli elementi fissi sono tre: barra di stato, testata
di pagina, e la barra d'azione in fondo (che porta sempre lo stato: «Salvata
alle 9:12», «mancano 3»).

---

## ICONOGRAPHY

**Un solo set: Material Symbols Rounded, peso 400, `FILL 0`.** L'app Flutter usa
sistematicamente le varianti `Icons.*_rounded` della SDK; sul web l'equivalente
esatto è la famiglia Material Symbols Rounded, caricata da Google Fonts:

```html
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Material+Symbols+Rounded:opsz,wght,FILL,GRAD@20..48,400,0..1,0">
<span class="material-symbols-rounded">groups</span>
```

- **Non è una sostituzione**: è lo stesso set che usano il codice e l'export.
  Nessun font di icone è bundlato nel repo, quindi la CDN è la via corretta per
  il web. (L'app mobile continua a usare `Icons` della SDK, che non richiede
  bundling.)
- **Riempimento solo per la tab attiva** (`FILL 1`). Ovunque altrove le icone
  sono di contorno.
- **Tre gradini**: `18` in linea nel testo, `21` in righe, chip e bottoni, `24`
  in tab bar e testate. Fuori scala restano `32` per gli stati vuoto/errore e
  `48` per le schermate a piena pagina (offline, scheda atleta): l'export non li
  copre e vengono dal repo.
- L'app usa **75 legature verificate**, tutte esistenti nella variante rounded.
  Le più frequenti: `bolt` (Oggi), `groups` (Squadra — **mai il pallone da
  calcio**), `leaderboard` (Classifica), `shield` (Leghe), `storefront`
  (Mercato), `emoji_events`, `swap_vert`, `gavel`, `savings`, `schedule`,
  `lock_clock`, `check_circle`, `block`, `hourglass_top`, `link`.
- **Niente emoji come icone. Niente caratteri unicode come icone. Nessun SVG
  disegnato a mano.** Se manca un simbolo, si sceglie la legatura più vicina e
  la si dichiara.
- L'icona da sola non basta quando l'azione non è universale: accanto va
  l'etichetta (o almeno un tooltip).

---

## Componenti

Dieci famiglie: **esattamente quelle che l'export definisce**. Nessuna
aggiunta di comodo (niente Toast, Avatar generico, Tabs, Tooltip…), perché un
componente che non esiste nella fonte è un componente che nessuno riconoscerà.

| Componente | Gruppo | A cosa serve |
|---|---|---|
| `Button` | core | azioni: primario navy, secondario a contorno, ghost, onBrand |
| `CategoryBadge` | core | sigla della categoria atleta (1ª…4ª) |
| `DeltaChip` | core | variazione di posizione, ▲/▼ + numero |
| `VoteBadge` | core | pastiglia del voto sulla scala ufficiale |
| `Banner` | feedback | avviso contestuale nei quattro toni, senza titolo |
| `PlayerRow` | domain | riga atleta con dorso di categoria e blocco motivato |
| `RankRow` | domain | riga di classifica, inclusa la riga «sei tu» |
| `SlotTile` | domain | contatore di slot per categoria |
| `BudgetRing` | domain | anello di completamento della rosa |
| `ScoreLedger` | domain | slot di pagella con la sua scomposizione |

### Aggiunte intenzionali

- **`PlayerAvatar`** (domain). L'export disegna l'avatar dentro `PlayerRow` e
  `RankRow` senza estrarlo, ma i due lo usano con diametri diversi (42/36/30) e
  il repo ha già `PlayerAvatarCircle` come widget condiviso. Estrarlo evita di
  duplicare il ripiego sulle iniziali in tre punti. Nessun altro componente è
  stato inventato.

---

## Scostamenti dal codice attuale

Il repo ha adottato il redesign solo in parte. Chi implementa deve sapere che
questi valori **cambieranno** rispetto a ciò che l'app mostra oggi:

| Token | Oggi in `app_colors.dart` | Qui (export) |
|---|---|---|
| fondo pagina | `#F8FAFC` | `#EEF1F5` |
| success / successSoft | `#15803D` / `#EAF6EF` | `#0FA47A` / `#E3F6F0` |
| warningSoft · errorSoft | `#FDF4E7` · `#FDEDF1` | `#FEF3E4` · `#FDECEF` |
| infoSoft | `= brandBlueSoft #E8F1F8` | `#F7FAFD` (scollegato dal brand) |
| podio oro / argento | `#B45309` / `#64748B` | `#8A5A08` / `#475569` (sdoppiati dalle categorie) |
| raggi `sm` / `lg` / `xl` | `8` / `16` / `20` | `9` / `14` / `18` |
| padding di pagina | `16` | `18` |
| font | font di sistema | Manrope + Archivo |

I 5 gradienti di stato (`gradientInfo`, `gradientWarning`, `gradientError`,
`gradientNeutral`, `gradientLocked`) **non hanno equivalente**: l'export li
sostituisce con superficie piatta + tono, e questo sistema non li porta.

## Buchi dichiarati

Cose che non ho potuto derivare da una fonte e che vanno decise:

1. **Le tre curve di easing.** L'inventario dell'export ne conta tre ma non ne
   pubblica i valori. `tokens/motion.css` dichiara
   `standard / enter / exit` in forma CSS: **sono una proposta**, non
   l'export.
2. **`--fyp-vote-dark-green-ink` non esiste nell'export**: la fascia ≥10 ripiega
   sull'inchiostro del verde, come fa `VoteBadge.jsx` dell'export. Ripiego
   deliberato, non dimenticanza mia.
3. ~~Larghezza minima della pastiglia voto~~ — **CHIUSO.** Non esiste una
   `minWidth` universale del `VoteBadge`: la larghezza minima è **contestuale**,
   e le quattro varianti sono misure esterne verificate sul design approvato —
   `pagella` 46 · `riga` 48 · `verdetto` 52 · `dettaglio` 62. Il caso dei quattro
   caratteri è risolto come lo risolve il design stesso: in `riga` la cifra di
   `S.V.` scende a 14 invece di allargare la scatola.
4. **Skeleton**: l'export non ha alcun componente di caricamento. Non l'ho
   inventato.
5. **Striscia globale** (sessione scaduta, sola lettura, regole disallineate):
   tre widget esistono nel repo, l'export non copre il pattern e `Banner`
   esplicitamente **non** è quel componente. Non ricostruita.
6. **Stati hover/press per il web**: dichiarati sopra come convenzione del kit;
   l'export è mobile e non li definisce.
7. **Nessuna sostituzione di font**: Manrope e Archivo sono i file `.ttf` reali
   del repo, con le loro licenze OFL in `assets/fonts/`.

## Ricostruito con licenza — da confermare

Queste scelte servivano a rendere il sistema utilizzabile e non sono
verificabili sulle fonti che ho avuto:

- lo stato `empty` (contorno tratteggiato) di `SlotTile`, dedotto dall'esistenza
  di `--fyp-stroke-dashed`;
- la geometria della riga «sei tu» in `RankRow`: ho tenuto i `34px` dell'export
  ma il raggio è `--fyp-radius-sm` (9), perché il `10` dell'export non è nessun
  token;
- i punti d'ingresso al mercato nel UI kit (vedi `ui_kits/app/README.md`).
