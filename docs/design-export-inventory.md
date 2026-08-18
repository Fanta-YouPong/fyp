# Inventario dell'export design FYP 2.0 → repo fyp

Ricognizione **a sola lettura**: nessun file di `lib/` è stato modificato.
Serve a decidere l'ordine di lavoro prima di scrivere codice.

- **Export**: progetto Claude Design `1e455d10-1a62-45bc-8618-24fe956fa250`
  («Audit della codebase», `type: PROJECT_TYPE_PROJECT`, 84 path).
- **Repo**: `fyp-main/fyp-main`, HEAD `2907674`, 261 commit.
  Il worktree di lavoro è `.claude/worktrees/fyp-design-system-review-04240e`,
  branch `claude/fyp-design-system-review-04240e`: `git diff main..HEAD` è vuoto
  e il tree è pulito, quindi i numeri qui sotto sono quelli di `main@2907674`.
  Non è l'archivio a 168 commit indietro.
- Data: 2026-08-17.

> **Attenzione ai commenti dell'export.** Le intestazioni dei suoi file token
> dichiarano scostamenti che non corrispondono al contenuto: `colors.css` dice
> «Tre soli scostamenti dal repo» e sono **nove**; `spacing.css` dice «identica
> ad AppSpacing: nessuna migrazione» ma cambia il padding di pagina. Le tabelle
> di questo documento sono ricavate confrontando i valori, non leggendo i
> commenti.
>
> **Regola operativa, valida per tutto il redesign: i valori si misurano, i
> commenti dell'export non si citano come diff.** Se una futura sessione deve
> sapere quanto si discosta un token, apre i due file e confronta i numeri.

---

## 1. Diff dei token

### 1.1 Colori — `tokens/colors.css` vs `app_colors.dart`

**Identici (nessun lavoro): 27 token.** Tutto il brand (`brandDark`,
`brandBlue`, `brandBlueDark`, `brandBlueSoft`), i neutri tranne il fondo
(`surface`, `surfaceDim`, `border`, `textPrimary`, `textSecondary`,
`textDisabled`), `warning`, `error`, le quattro tinte categoria e i quattro
`*Soft`, tutte le sei tinte della scala voti, `inkBonus`/`inkMalus`/`inkNeutro`,
`genderM`/`genderF`, `loaderBgCenter`/`loaderBgEdge`.

**Valori che cambiano: 9.**

| token repo | ora | export | export → |
|---|---|---|---|
| `background` | `0xFFF8FAFC` | `#EEF1F5` | `--fyp-background` — più freddo, stacca le card |
| `success` | `0xFF15803D` | `#0FA47A` | collideva con la fascia voti 8-10 |
| `successSoft` | `0xFFEAF6EF` | `#E3F6F0` | ricalibrato sul nuovo `success` |
| `warningSoft` | `0xFFFDF4E7` | `#FEF3E4` | — |
| `errorSoft` | `0xFFFDEDF1` | `#FDECEF` | — |
| `infoSoft` | `= brandBlueSoft` `#E8F1F8` | `#F7FAFD` | l'export scollega `infoSoft` da `brandBlueSoft` |
| `gold` (uso podio) | `0xFFB45309` | `#8A5A08` | vedi nota sul podio |
| `silver` (uso podio) | `0xFF64748B` | `#475569` | vedi nota sul podio |
| `AppLayout.pagePadding` | `16` | `18px` | vedi §1.2 |

**Nota sul podio (è un cambio strutturale, non di valore).** Oggi `gold`/
`silver`/`bronze` servono due scopi insieme: categoria atleta **e** podio
classifica. L'export li separa: `--fyp-cat-1` (`#B45309`) resta la categoria,
`--fyp-podium-gold-ink` (`#8A5A08`) è il podio. Adottarlo vuol dire sdoppiare
tre token, non ridipingerne tre. `bronze` è l'unico che coincide nei due usi
(`#92400E`).

**Token nuovi: 26.** L'export introduce un modello «coppia inchiostro + fondo
tenue» che il repo non ha.

| famiglia | nuovi |
|---|---|
| testo | `--fyp-text-tertiary` `#64748B` (label ed etichette, AA su bianco) |
| su brand | `--fyp-on-brand` `#FFF`, `-muted` `#B8CCE2`, `-faint` `#7FB2E5` |
| semantici `-ink` | `success-ink` `#0F7A5A`, `warning-ink` `#8A5A08`, `error-ink` `#BE123C`, `info-ink` `#0F4E82` |
| semantici extra | `success-bright` `#4ADE9E` (solo su brand-ink), `info-border` `#BBD3EA` |
| categorie `-ink` | `cat-1-ink` `#92400E`, `cat-2-ink` `#475569`, `cat-3-ink` `#7A4A12`, `cat-4-ink` `#334155` |
| voti `-soft` | `sv` `#F1F5F9`, `red` `#FDECEF`, `orange` `#FDECE2`, `amber` `#FDF3E3`, `green` `#E7F6EC`, `dark-green` `#E1EFE4` |
| voti `-ink` nuovi | `orange-ink` `#9A3412`, `amber-ink` `#8A5A08` |
| podio | `podium-gold-ink`, `podium-silver-ink` (i `-soft` coincidono con i `*Soft` esistenti) |

**Buco nell'export**: manca `--fyp-vote-dark-green-ink`. `VoteBadge.jsx`
ripiega esplicitamente su `--fyp-vote-green-ink` per la fascia ≥10. Da decidere
se è voluto o una dimenticanza.

**Token del repo che l'export NON copre.** Il primo è **già deciso** (§7.4);
gli altri restano orfani e servono decisioni:

| token repo | situazione |
|---|---|
| `gradientInfo/Warning/Error/Neutral/Locked` (5 liste) | **DECISO — non è più una domanda aperta, vedi §7.4.** L'export non ha gradienti di superficie: il suo modello è «bordo, non ombra» + 4 livelli d'ombra. I cinque si convertono in **superficie piatta + bordo**, perché l'informazione sta nella tinta e non nella sfumatura. Restano due dettagli da guardare quando si arriverà alla card, elencati in §7.4: `gradientLocked` (l'export non ha alcun viola) e `accentGiornata`, che è un accento di brand e non uno stato. **Conversione non ancora implementata.** |
| `accentGiornata` `#7C3AED` | l'accento viola delle classifiche di giornata non compare in nessun token export |
| `divider` | duplicato di `border`; l'export ha solo `--fyp-border` |
| `selected` / `selectedSoft` | alias di `success`/`successSoft` → si muovono con essi. Ma l'export in `PlayerRow.jsx` usa per lo stato `owned` due letterali fuori token: fondo `#F0FAF6` e bordo `#9FDCC6`. |
| `darkBg`, `electricBlue`, `rubberRed`, `metallicGold`, `glassBackground`, `glassBorder` | alias legacy: l'export non li menziona, coerente con «migrare, non aggiungere» |

Da notare: `--fyp-scrim` è `rgba(15,23,42,.45)` (slate-900 al 45%), mentre
`app_theme.dart` usa `Colors.black54` (nero al 54%). Piccolo scostamento, ma è
nel tema.

### 1.2 Spaziature — `tokens/spacing.css` vs `AppSpacing` / `AppLayout`

**Identici**: `xs 4`, `sm 8`, `md 12`, `lg 16`, `xl 24`, `2xl/xxl 32`;
`touch-min 48` = `minTouchTarget`; `content-max-medium 720`,
`content-max-expanded 1080`, `form-max 440`. La scala a base 4 non si tocca.

**Unico scostamento**: `--fyp-page-padding: 18px` vs `AppLayout.pagePadding = 16`.

> **Rischio da valutare prima di cambiarlo.** `AppLayout.pagePadding` ha solo
> **12 usi in 7 file** (leagues, home, profile, documento). Tutte le altre
> schermate prendono il padding orizzontale da `AppSpacing.lg` (16) direttamente.
> Portare il token a 18 produrrebbe quindi un disallineamento visibile 16-vs-18
> fra schermate migrate e non migrate, non un cambio uniforme. Le opzioni sono:
> (a) tenere 16 finché tutte le pagine non passano dal token, (b) fare prima il
> passaggio a `AppLayout.pagePadding` e poi cambiare il valore una volta sola.

### 1.3 Raggi — `tokens/radius.css` vs `AppRadius`

**Questo non è un cambio di valori: è una rinumerazione.** Solo `md` resta dov'è.

| | repo | export | |
|---|---|---|---|
| `xs` | — | **6** | badge, pastiglia voto (nuovo gradino) |
| `sm` | 8 | **9** | chip, quota |
| `md` | 12 | 12 | bottone, campo ✅ invariato |
| `lg` | 16 | **14** | card, riga giocatore |
| `xl` | 20 | **18** | card di comando |
| `sheet` | — | **22** | bottom sheet (oggi usa `xl` 20) |
| `full` | — | **999** | oggi `999` è un letterale in `app_filter_chip.dart` (3 volte) |

**Conseguenza sull'ordine di lavoro.** `AppRadius.*` ha **56 usi in 24 file**
(di cui 9 nel solo `app_theme.dart`). Cambiare i valori sul posto non basta:
l'export vuole la pastiglia del voto su `xs` (6), non sul nuovo `sm` (9), e la
card su `lg` (14) mentre il bottone resta su `md` (12). Serve un passaggio di
**ri-puntamento delle call-site**, non una sostituzione di costanti. È il
motivo per cui i raggi vanno affrontati dopo i colori e con un commit dedicato.

**Nuovo: gli spessori di tratto** — nessun equivalente nel repo.
`--fyp-stroke-hairline: 1px`, `--fyp-stroke-dashed: 1.5px`,
`--fyp-stroke-spine: 3px`. Il **dorso** (`spine`, 3px, bordo sinistro colorato
per categoria sulla riga atleta) è un dispositivo visivo che oggi non esiste da
nessuna parte nel repo.

### 1.4 Elevazione e opacità — nessun equivalente nel repo

`app_tokens.dart` non ha token di elevazione. L'export ne porta 4 + scrim + 2 opacità:

| export | valore | corrispondenza repo |
|---|---|---|
| `elevation-0` | `none` | è il default di fatto: `cardTheme`, `appBarTheme`, `navigationBarTheme` sono tutti a `elevation: 0` |
| `elevation-1` | `0 1px 2px rgba(15,23,42,.08)` | il più vicino a `player_row.dart`, che usa `boxShadow(black .02, blur 5, offset 0,2)` — un'ombra che non corrisponde a **nessun** livello dell'export |
| `elevation-2` | `0 6px 20px rgba(15,23,42,.14)` | — |
| `elevation-3` | `0 16px 40px rgba(15,23,42,.22)` | — |
| `opacity-disabled` | `.65` | — |
| `opacity-ghost` | `.55` | ✅ combacia esatto con `Opacity(0.55)` di `player_tile.dart` |

Nota: `floatingActionButtonTheme` ha `elevation: 2` (unità Material, non
un'ombra CSS): non è confrontabile con la scala dell'export.

### 1.5 Movimento — nessun equivalente nel repo

4 durate (`feedback 120ms`, `standard 200ms`, `enter 320ms`, `count 1600ms`),
3 easing, e un blocco `prefers-reduced-motion` che azzera tutte le durate.

Nel repo non c'è **nessun** token di movimento e `skeletons.dart` dichiara
esplicitamente «nessuna animazione decorativa». Quindi il movimento è
interamente lavoro nuovo. Da decidere: l'equivalente Flutter di
`prefers-reduced-motion` è `MediaQuery.disableAnimations`, e va letto dal
contesto — non è esprimibile come costante in `app_tokens.dart`.

---

## 2. La scala dimensionale — cosa l'export **non** specifica

Domanda posta: icone, avatar, indice, skeleton. `app_tokens.dart` non li copre.
Risposta verificata su tutti e 7 i file di `tokens/` (`styles.css` è solo 7
`@import`, non contiene valori propri) e su tutte le guideline card.

**L'export ships esattamente due token dimensionali oltre spacing e radius**:
`--fyp-touch-min: 48px` e i tre `--fyp-stroke-*`. Nient'altro.

### 2.1 Icone — **specificate, ma non come token**

Tre gradini, **18 / 21 / 24 px**, in `guidelines/brand-iconografia.card.html`
(«Material Symbols Rounded 400 — filled solo per la tab attiva»). Non esiste
alcun `--fyp-icon-*` in `tokens/`. Nei componenti le icone compaiono a 24.

La scala copre solo la fascia bassa. Il repo usa oggi: 16 (chip filtro, le tre
strisce globali), 20 (chevron di `metric_card`, snackbar), 22 (`status_banner`,
icona di `metric_card`), 32 (`empty_state`, `error_state`), 48
(`connection_gate`), 52 (`player_detail_sheet`). **Per 32, 48 e 52 l'export non
dice nulla**: gli stati vuoto/errore e la schermata offline non hanno un
riferimento dimensionale.

### 2.2 Avatar — **NON specificata, e l'export contraddice sé stesso**

Nessun token. Quattro diametri diversi nei sorgenti, che non convergono:

| dove | Ø |
|---|---|
| `components/domain/PlayerRow.jsx` | **42** |
| `components/domain/RankRow.jsx`, riga «isMe» | **36** |
| `components/domain/RankRow.jsx`, riga normale | **30** |
| `guidelines/spacing-in-uso.card.html` (che illustra la riga atleta) | **34** |

Repo: `PlayerAvatarCircle` ha `radius = 20` → Ø40; `player_detail_sheet` usa
`CircleAvatar(radius: 48)` → Ø96; `player_row.dart` usa un `CircleAvatar` senza
radius → Ø40 di default.

**Non è deducibile.** La card che documenta la riga atleta (34) e il componente
che la implementa (42) danno due numeri diversi per lo stesso elemento. Serve
una decisione tua, non un'inferenza mia.

### 2.3 Indice (numero d'ordine / posizione) — **NON specificata**, tre geometrie

Solo in `RankRow.jsx`, e tutte e tre diverse:

| variante | riquadro | raggio | cifra |
|---|---|---|---|
| podio (1-3) | 28×28 | 9 | 14 |
| riga normale | width 28, nessuna altezza, nessun fondo | — | 13 |
| riga «isMe» | minWidth 34 × 34 | **10** | 16 |

Il `10` della variante «isMe» **non è nessun raggio dell'export** (xs 6, sm 9,
md 12): è un letterale fuori scala.

Repo: `player_tile.dart` usa un cerchio 26×26 con cifra 13;
`player_row.dart` usa `SizedBox(width: 24)` con la cifra scritta come `3º`
(ordinale maschile) — l'export scrive il numero nudo.

### 2.4 Skeleton — **NON specificata, e il componente non esiste**

`list_files` sull'export non contiene alcuno Skeleton, Placeholder o Shimmer.
I 10 componenti dell'export sono: `Button`, `CategoryBadge`, `DeltaChip`,
`VoteBadge`, `BudgetRing`, `PlayerRow`, `RankRow`, `ScoreLedger`, `SlotTile`,
`Banner`. La schermata **36 · CARICAMENTO** esiste nel documento Schermate ma
non ha né componente né token.

Quindi per `skeletons.dart` l'export non fornisce **né valori né struttura**.
Le sue misure attuali (avatar 40, barre 140×14 e 90×11, trailing 48×28, raggio
`md`) restano senza riferimento.

C'è anche un effetto collaterale da mettere in conto: `SkeletonPlayerTile` è
documentato come «stessa struttura di PlayerTile», ma `PlayerTile` è in
eliminazione (§4) e la riga nuova ha geometria diversa (dorso 3px, raggio
`lg` 14, avatar 42). Lo skeleton va riallineato a mano, **su misure che nessuno
ha ancora deciso**.

### 2.5 Riassunto

| scala | export la specifica? | dove |
|---|---|---|
| icone | **sì**, 18/21/24 | guideline card, non token. Nulla per 32/48/52 |
| target touch | **sì**, 48 | `--fyp-touch-min`, già = `minTouchTarget` |
| tratti | **sì**, 1 / 1.5 / 3 | nuovo nel repo |
| avatar | **no** | 4 valori in conflitto: 30/34/36/42 |
| indice | **no** | 3 geometrie, con un raggio fuori scala |
| skeleton | **no** | componente assente |

### 2.6 Scala proposta — si DECIDE, non si estrae

Nessuna delle due fonti è autoritativa: l'export non ha token dimensionali e si
contraddice, il repo ha solo letterali. Ma la contraddizione dell'export è
**informativa**: valori diversi corrispondono a **contesti** diversi. Sotto la
scala proposta, con la motivazione di ciascun gradino. **Da approvare prima di
implementarla** — qui non è implementata.

#### Avatar — tre gradini, uno per contesto

I 42 / 36 / 30 dell'export non sono un'incoerenza: sono la riga atleta, la riga
classifica in evidenza e la riga compatta. Il **34 della guideline card è un
outlier di illustrazione e va scartato** (quella card serve a mostrare gli
spazi, non a definire l'avatar).

| token proposto | Ø | `radius` per `PlayerAvatarCircle` | contesto |
|---|---|---|---|
| `AppSizes.avatarLg` | **42** | 21 | riga atleta (mercato, rosa, formazione, pagella) |
| `AppSizes.avatarMd` | **36** | 18 | riga classifica in evidenza («sei tu»), card di comando |
| `AppSizes.avatarSm` | **30** | 15 | riga compatta: classifica scorrevole, elenchi densi |
| `AppSizes.avatarXl` | **96** | 48 | scheda atleta a piena pagina — **valore attuale conservato**, l'export non copre questo contesto |

`PlayerAvatarCircle` prende un `radius`, non un diametro: i gradini vanno
esposti come diametri e divisi per due al sito di chiamata, oppure il widget
passa a un parametro `size`. Preferibile la seconda: elimina la conversione
mentale a ogni uso.

#### Icone — la scala si estende, non si sostituisce

I 18 / 21 / 24 dell'export coprono le icone **inline** (dentro righe, chip,
bottoni). Il repo usa anche 32 / 48 / 52, contesti che l'export non descrive:
quelli restano e diventano gradini ufficiali. I valori intermedi attuali si
consolidano sui gradini vicini.

| token proposto | px | contesto | assorbe dal repo |
|---|---|---|---|
| `AppSizes.iconSm` | **18** | icona in linea nel testo, strisce globali | 16 (chip filtro, tre strisce) |
| `AppSizes.iconMd` | **21** | icona di riga, di chip, di bottone | 20 (chevron, snackbar), 22 (`status_banner`, `metric_card`) |
| `AppSizes.iconLg` | **24** | tab bar, azioni in AppBar, spunta «già in rosa» | — |
| `AppSizes.iconState` | **32** | icona degli stati vuoto/errore dentro il cerchio | 32 (`empty_state`, `error_state`) ✅ già coerente |
| `AppSizes.iconHero` | **48** | icona di schermata a piena pagina | 48 (`connection_gate`), 52 (`player_detail_sheet` → scende a 48) |

Il consolidamento 16→18 e 20/22→21 è la parte che **cambia la resa** e va
guardata a schermo: sono +2px su icone piccole, visibili nelle strisce globali.

#### Indice — UNA geometria, non tre

Le tre geometrie dell'export per lo stesso elemento (podio 28×28 r9 f14; riga
normale w28 senza fondo f13; «sei tu» 34×34 **r10** f16) sono una vera
incoerenza, e il raggio 10 non è nessun token. Proposta: **una sola geometria,
in cui cambia solo il riempimento.**

| proprietà | valore | motivazione |
|---|---|---|
| altezza | **28** fissa | — |
| larghezza | **minWidth 28**, padding orizzontale 4 | è il punto vero: a `minWidth` fisso, il passaggio dalla posizione 99 alla 100 **allargherebbe** la casella e farebbe sobbalzare la colonna dei nomi in tutta la classifica. Con `minWidth` + padding la terza cifra entra senza spostare nulla |
| raggio | **`AppRadius.sm`** (9) | usa il token e **uccide il 10 fuori scala** |
| cifra | **14**, peso 800, Archivo tabulare | le cifre tabulari sono ciò che tiene allineata la colonna: senza `tabularFigures` un «1» stretto disallinea le righe |
| riempimento podio 1-3 | `podium*Soft` + `podium*Ink` | — |
| riempimento riga normale | trasparente + `textSecondary` | — |
| riempimento «sei tu» | bianco al 14% + `on-brand` | stessa scatola, solo fondo e inchiostro diversi: **è così che le tre geometrie diventano una** |

Effetto collaterale voluto: si perde il `34` della riga «sei tu». Quella riga è
già più grande per padding e tipografia proprie; ingrandire anche l'indice era
ridondanza, non gerarchia.

#### Skeleton — derivato da `PlayerRow`, non da `PlayerTile`

`skeletons.dart` documenta «stessa struttura di PlayerTile», che si elimina. Le
misure vanno riderivate dal componente che lo skeleton **imita davvero**, cioè
la riga atleta dell'export.

| elemento | ora | proposto | da dove |
|---|---|---|---|
| avatar | 40 | **42** | `avatarLg` |
| raggio contenitore | `md` (12) | **`lg`** (14) | raggio card/riga dell'export |
| padding | `all(12)` | **11 verticale / 13 orizzontale** | `PlayerRow.jsx` |
| dorso sinistro | assente | **3px in `border`** | `stroke-spine`. Neutro, non colorato: **in caricamento la categoria non è ancora nota**, e inventarne una sarebbe un dato falso per un istante |
| barra nome | 140×14 | **140×14** invariata | l'altezza 14 corrisponde già alla riga del nome (14,5px) |
| barra sottotitolo | 90×11 | **90×11** invariata | — |
| blocco a destra | 48×28 | **46×34** | pastiglia voto `md` dell'export (`minWidth 46`, `height 34`) |

Il dorso neutro è la modifica che conta: dà alla riga fantasma la stessa
sagoma di quella caricata, che è tutto il lavoro di uno skeleton.

#### Dove vivono questi token

Sono scale dimensionali ⇒ `app_tokens.dart`, in una nuova classe
`AppSizes` accanto ad `AppSpacing`/`AppRadius`/`AppLayout`. Sono `double`, quindi
**non** richiedono l'import di material nel file (a differenza degli stili
numerici di §3.3, che invece lo richiedono).

---

## 3. Tipografia e font

### 3.1 pubspec.yaml non dichiara `fonts:` — confermato

`pubspec.yaml` (righe 58-66) ha solo `uses-material-design: true` e `assets:`.
Nessuna sezione `fonts:`. E `app_theme.dart` non imposta alcun `fontFamily`:
**l'app oggi usa il font di sistema** (Roboto su Android, SF su iOS). Non c'è
tipografia di marca da sostituire — c'è da introdurla.

### 3.2 I font dell'export e le licenze

| famiglia | ruolo | su Google Fonts | licenza | decisione |
|---|---|---|---|---|
| **Manrope** | interfaccia (`--font-ui`) | sì | OFL 1.1 | **si introduce** |
| **Archivo** | numeri (`--font-num`, sempre tabulari) | sì | OFL 1.1 | **si introduce** |
| **IBM Plex Mono** | `--font-mono` | sì | OFL 1.1 | **SCARTATO** — vedi sotto |
| **Material Symbols Rounded** | icone | sì | Apache 2.0 | **SCARTATO, nessun font nuovo** — vedi §3.4 |

**Font da bundlare: due.** Manrope e Archivo come `.ttf` in `assets/fonts/`,
dichiarati in `pubspec.yaml`. La CDN dell'export (`@import` da
fonts.googleapis.com) va bene per i documenti di design ma non per un'app
mobile: serve il bundle.

```yaml
flutter:
  uses-material-design: true
  fonts:
    - family: Manrope
      fonts:
        - asset: assets/fonts/Manrope-Regular.ttf   # w400
        - asset: assets/fonts/Manrope-Medium.ttf    # w500
        - asset: assets/fonts/Manrope-SemiBold.ttf  # w600
        - asset: assets/fonts/Manrope-Bold.ttf      # w700
        - asset: assets/fonts/Manrope-ExtraBold.ttf # w800
    - family: Archivo
      fonts:
        - asset: assets/fonts/Archivo-Bold.ttf      # w700
        - asset: assets/fonts/Archivo-ExtraBold.ttf # w800
```

I pesi elencati sono quelli che l'export usa davvero: Manrope 400/500/600/700/800
(`fonts.css` li chiede tutti), Archivo praticamente solo 800 — tutti gli slot
numerici sono a peso 800, quindi il 700 è cautelativo e si può togliere se non
serve. Ogni peso è un file: bundlarne cinque quando ne servono tre è peso morto
nell'APK.

**Verifica il file `LICENSE` incluso nello zip scaricato** invece di fidarti di
questa tabella: è la licenza spedita col file che conta, non quella che
ricordo io.

**IBM Plex Mono — scartato.** Nei componenti letti (`Button`, `VoteBadge`,
`CategoryBadge`, `PlayerRow`, `RankRow`) `--font-mono` non compare mai. Compare
solo nella *cornice di documentazione* delle guideline card e dei documenti
`.dc.html` (classi `.hex`, `.scr`, `.fnum`, `.cap`): è il font con cui l'export
scrive le proprie didascalie, non un font dell'app.

### 3.3 Icone — nessun font nuovo, verificato

**Nessun bundle di Material Symbols Rounded.** Flutter spedisce già le varianti
arrotondate in `Icons`: sostituire un suffisso è meccanico, bundlare un font
variabile e mappare i codepoint è un progetto.

Verifica eseguita: ho estratto **tutte** le legature icona dall'export (il
documento Schermate completo, più le guideline e i componenti) e ho controllato
ciascuna contro `icons.dart` della SDK installata
(`C:/Users/gabri/Flutter/flutter/packages/flutter/lib/src/material/icons.dart`,
29.454 righe).

**Risultato: 75 icone su 75 hanno la variante `_rounded`. Nessuna manca.**

Quindi non c'è **nessuna** icona per cui valutare un'alternativa: la lista che
avevi chiesto è vuota. Elenco completo verificato:

`add` · `add_a_photo` · `add_circle` · `add_photo_alternate` · `arrow_back` ·
`arrow_downward` · `arrow_forward` · `arrow_upward` · `battery_full` · `block` ·
`bolt` · `bookmark_border` · `build` · `calendar_month` · `check` ·
`check_circle` · `chevron_right` · `close` · `cloud_off` · `construction` ·
`content_copy` · `delete` · `delete_forever` · `description` ·
`drag_indicator` · `edit` · `edit_note` · `emoji_events` · `error` ·
`expand_more` · `gavel` · `group` · `group_add` · `groups` · `help` ·
`hourglass_top` · `info` · `ios_share` · `leaderboard` · `link` · `link_off` ·
`lock` · `lock_clock` · `logout` · `mark_email_read` · `menu_book` ·
`more_horiz` · `more_vert` · `notifications` · `notifications_active` ·
`person_add` · `person_off` · `photo_camera` · `privacy_tip` · `refresh` ·
`remove_circle` · `rule` · `savings` · `schedule` · `search` · `shield` ·
`signal_cellular_alt` · `signal_cellular_off` · `storefront` · `swap_horiz` ·
`swap_vert` · `sync_problem` · `trending_flat` · `tune` · `verified` ·
`visibility` · `visibility_off` · `warning` · `wifi` · `wifi_off`

Tre note pratiche:
- `signal_cellular_alt`, `battery_full` e `wifi` a 15px compaiono **solo nella
  finta barra di stato** dei mockup: sono cornice del bozzetto, non icone
  dell'app. Le icone reali sono 72.
- l'asse `FILL 1` che l'export usa per la tab attiva non è replicabile con
  `Icons`, ma **non serve**: il repo distingue già la tab attiva con
  `navigationBarTheme` (`indicatorColor` + colore e peso dell'etichetta). Se si
  volesse anche il riempimento, Material offre coppie separate
  (`Icons.bolt_rounded` / `Icons.bolt`), non un asse variabile.
- il repo usa già sistematicamente le varianti `_rounded`: l'adozione è una
  sostituzione di nomi, non un cambio di sistema.

### 3.4 La scala tipografica non mappa 1:1 sul `TextTheme`

L'export ha **6 slot di testo** + **5 slot numerici**. Il `textTheme` del repo
ne ha **12**.

| export | valore | slot repo più vicino | ora | delta |
|---|---|---|---|---|
| `display` | 40 / 800 / -.03em / 1.05 | `displaySmall` | 32 / 800 / 1.15 | +8, nuovo tracking |
| `headline` | 22 / 800 / -.015em / 1.15 | `headlineMedium` | 24 / 800 / 1.2 | −2, nuovo tracking |
| `title` | 16 / 800 / 1.25 | `titleMedium` | 16 / 700 / 1.3 | peso +100 |
| `body` | 15 / 500 / 1.5 | `bodyLarge` | 16 / 400 / 1.45 | −1, peso +100 |
| `body-sm` | 13 / 500 / 1.45 | `bodySmall` | 13 / 400 / 1.4 | peso +100 |
| `label` | 11 / 700 / **.1em** | `labelSmall` | 12 / 600 / 0.2px | −1, peso +100, tracking da 0.2px a ~1.1px |

**Senza corrispettivo nell'export**: `headlineSmall`, `titleLarge`,
`titleSmall`, `bodyMedium`, `labelLarge`, `labelMedium` — sei slot Material
oggi in uso (`labelLarge` è il testo di tutti i bottoni, `titleSmall` il titolo
di `player_tile`, `bodyMedium` il corpo dei dialog). Adottare la scala
dell'export significa **decidere cosa diventano**, non riassegnare valori.

**I 5 slot numerici non hanno casa**: `num-score 46`, `num-price 26`,
`num-rank 19`, `num-vote 17`, `num-delta 11`, tutti a peso 800 e tutti in
Archivo. `TextTheme` di Material non ha un asse «numerico»: non può esprimere
«stesso slot, famiglia diversa a seconda del contenuto». Solo `num-vote 17`
combacia già con un valore esistente (il `fontSize: 17` inline di
`vote_badge.dart`).

> Vincolo da sciogliere: «i valori vanno in `app_colors.dart` e
> `app_tokens.dart`» ⇒ gli stili numerici finirebbero in `app_tokens.dart`. Ma
> `app_tokens.dart` è oggi **puro Dart** (`library;`, nessun import di
> material): contiene solo `double`. Metterci dei `TextStyle` richiede di
> importare material lì.

### 3.5 Annotazione di debito: la scala tipografica è nel posto sbagliato

Da registrare accanto al debito già documentato sugli usi diretti di
`AppColors`, **perché è lo stesso problema**: valori di design cablati come
letterali in un punto che non è un token.

- **`AppColors` come costanti statiche**: documentato in
  [`docs/theming-decision.md`](theming-decision.md) e
  [`docs/legacy-design-system-inventory.md`](legacy-design-system-inventory.md).
  Il codemod verso `ThemeExtension` è **RIMANDATO, non annullato** (nessuna
  variante dark da servire).
- **La scala tipografica come `TextStyle` letterali dentro `buildAppTheme()`**
  (`app_theme.dart` righe 43-124): stesso vizio. I 12 slot del `textTheme` sono
  valori di design che vivono nel cablaggio del tema invece che in un token, e
  nessuno può leggerli o riusarli senza passare da `Theme.of(context)`. È il
  motivo per cui i 5 slot **numerici** dell'export non hanno un posto dove
  stare (§3.4): non esiste un contenitore di tipografia, esiste solo il tema.

**Non si risolve ora.** Va annotato perché la prossima sessione che affronta il
dark mode o una seconda scala tipografica non lo riscopra da zero: la decisione
sul `ThemeExtension` riguarda **entrambi** — colori e tipografia — e prenderla
solo per i colori lascerebbe metà del problema in piedi.

> **Aggiornamento del conteggio.** I documenti citati riportano «673 usi di
> `AppColors.` in 60 file». Misurato oggi su `main@2907674`:
> **724 usi in 66 file** (`grep -c 'AppColors\.'` su `lib/`), di cui 82 nel solo
> `app_theme.dart`. Il debito è cresciuto di 51 usi e 6 file rispetto a quando
> è stato documentato. Non ho aggiornato i documenti storici: la cifra corretta
> per decidere è quella di oggi.

---

## 4. `player_tile.dart` vs `player_row.dart` — i due conteggi

Verificato con grep su `lib/`, come richiesto.

| | `PlayerTile` | `PlayerRow` |
|---|---|---|
| file | `lib/core/widgets/player_tile.dart` | **`lib/features/team/widgets/player_row.dart`** |
| dichiarazioni | 1 (riga 18) | 1 (riga 13) |
| **siti di costruzione** | **0** | **9** |
| file che lo importano | **0** | **4** |

**`PlayerTile`: 0 call-site.** Le uniche altre occorrenze di «PlayerTile» in
tutto `lib/` sono in `skeletons.dart`: un commento («stessa struttura di
PlayerTile») e la classe `SkeletonPlayerTile`, che è un nome, non un uso.
**Confermato: è eliminabile.**

**`PlayerRow`: 9 costruzioni in 4 file** — `team_page.dart` (righe 592, 627,
853, 887, 927), `lineup_selector_page.dart` (323),
`lineup_summary_view.dart` (52, 63), `swap_sheet.dart` (71).

> **Correzione a un dettaglio della consegna**: `player_row.dart` **non sta in
> `lib/core/widgets/`**, sta in `lib/features/team/widgets/`. Il componente riga
> reale vive quindi dentro una feature, non fra i condivisi — mentre il
> candidato all'eliminazione è quello che sta in `core`.

**Un fatto scomodo che vale la pena sapere prima di scegliere l'ordine.** Il
file da eliminare è architetturalmente **più vicino all'export** di quello da
tenere:

| capacità richiesta dall'export | `player_tile.dart` (0 usi) | `player_row.dart` (9 usi) |
|---|---|---|
| `reason` — attenuato **con il motivo leggibile** | ✅ `disabledReason` + testo in `warning` | ❌ **assente**: non può esprimere il divieto motivato |
| opacità dello stato bloccato | ✅ `0.55` = `--fyp-opacity-ghost` | ❌ assente |
| `VoteBadge` condiviso | ✅ lo usa | ❌ reimplementa `_MediaChip` in privato |
| avatar condiviso | ✅ `PlayerAvatarCircle` | ❌ `CircleAvatar` grezzo |
| tipografia dal tema | ✅ `textTheme.titleSmall` / `bodySmall` | ❌ `TextStyle` inline (15, 12) |
| token di spazio/raggio | ✅ `AppSpacing` / `AppRadius` | ❌ letterali 8, 12, 16, 24 |
| nessun `Colors.*` diretto | ✅ | ❌ `Colors.white`, `Colors.black.withValues` |

Non rimetto in discussione la decisione (`player_tile` si elimina,
`player_row` è il componente reale): la segnalo perché significa che il lavoro
su `player_row.dart` è una **riscrittura**, non una ritinteggiatura, e che il
requisito «mai un divieto muto» va **costruito da zero** lì dentro.

---

## 5. `lib/core/widgets/` — valori o struttura?

21 file, tutti letti. «Struttura» = cambia l'API pubblica o l'anatomia, quindi
tocca le call-site. «Valori» = stessa forma, numeri e colori diversi.

| # | widget | corrispettivo export | verdetto | perché |
|---|---|---|---|---|
| 1 | `vote_badge.dart` | `core/VoteBadge` | **STRUTTURA** | `compact: bool` → `size: sm/md/lg`; il modello colore passa da *una* tinta con alpha (.12 fondo, .4 bordo) a **triplette** tinta/`-soft`/`-ink`; il separatore decimale passa da `.` a `,` |
| 2 | `player_tile.dart` | `domain/PlayerRow` | **ELIMINARE** | 0 call-site (§4) |
| 3 | `status_banner.dart` | `feedback/Banner` | **STRUTTURA** | export: `tone` + `children` + `action: String` (una sola, sottolineata). Repo: `kind` + `title` + `message` + `action: Widget`. **L'export non ha il titolo.** 8 call-site in 7 file |
| 4 | `counters_header.dart` | `domain/BudgetRing` | **STRUTTURA** | metafora diversa: l'export sostituisce i contatori testuali con un **anello** (`filled`/`total`/`tone`/`size`) su superficie brand-ink. Non è la stessa cosa ridipinta |
| 5 | `player_detail_sheet.dart` | schermata 11 | **STRUTTURA** | l'export dedica una schermata all'atleta; il repo è una lista label/valore. Avatar Ø96 senza riferimento |
| 6 | `app_filter_chip.dart` | `core/CategoryBadge` (parziale) | **STRUTTURA parziale** | `CategoryBadge` è **solo la sigla** di categoria (`categoria`, `size`), non un filtro premibile. Il chip filtro non ha corrispettivo nell'export. Guadagno immediato: i tre `999` letterali → `AppRadius.full` |
| 7 | `player_avatar_circle.dart` | avatar dentro `PlayerRow` | **VALORI, ma il numero non c'è** | `radius: 20` → Ø40, contro i 4 valori export in conflitto (§2.2) |
| 8 | `skeletons.dart` | **nessuno** | **NESSUN RIFERIMENTO** | l'export non ha skeleton (§2.4); va riallineato a mano alla riga nuova |
| 9 | `read_only_banner.dart` | **nessuno** | **VALORI** | `Color(0xFFB45309)` letterale (= `warning`, scritto a mano) |
| 10 | `sessione_scaduta_banner.dart` | **nessuno** | **VALORI** | `Color(0xFFB91C1C)`: **un terzo rosso**, né `error` `#E11D48` né alcun token |
| 11 | `regole_disallineate_banner.dart` | **nessuno** | **VALORI** | `Color(0xFFB45309)` letterale |
| 12 | `empty_state.dart` | **nessuno** | **VALORI** | icona 32 in cerchio `surfaceDim`; dimensione senza riferimento |
| 13 | `error_state.dart` | **nessuno** | **VALORI** | idem su `errorSoft` |
| 14 | `metric_card.dart` | **nessuno** | **VALORI** | usa `displaySmall` (32): da decidere se diventa `display` 40 o `num-price` 26 |
| 15 | `section_header.dart` | **nessuno** | **VALORI** | pill del conteggio: raggio `sm` 8 → 9 |
| 16 | `app_snackbar.dart` | **nessuno** | **VALORI** | si muove con `success` (`#15803D` → `#0FA47A`) |
| 17 | `connection_gate.dart` | schermata 37 | **VALORI** | icona 48 senza riferimento; `TextStyle` inline (15/1.5, 13, 16) da portare al `textTheme` |
| 18 | `custom_text_field.dart` | **nessuno** | **VALORI via tema** | nessuno stile proprio: erede di `InputDecorationTheme` |
| 19 | `confirm_dialog.dart` | **nessuno** | **VALORI via tema** | `AlertDialog` puro, stile dal `dialogTheme` |
| 20 | `finestra_builder.dart` | — | **NON TOCCARE** | zero presentazione: solo stream e timer |
| 21 | `dismiss_keyboard.dart` | — | **NON TOCCARE** | zero presentazione |

**Le tre strisce globali (9, 10, 11) non hanno sostituto nell'export.** Sono
strutturalmente identiche fra loro (`Material` + `SafeArea` + padding 12/8 +
icona 16 + testo 12.5/w600) e chiedono di collassare in un solo componente —
ma il `Banner` dell'export **non è quel componente**: la sua documentazione
dice «sta nel flusso accanto a ciò che descrive — **mai in cima alla pagina**
come avviso generico», che è esattamente ciò che queste tre fanno. L'export non
copre il pattern «striscia globale».

### 5.1 Il dato che decide l'ordine: `VoteBadge` ha 0 call-site vive

`VoteBadge(` compare **2 volte** in tutto `lib/`: la dichiarazione, e un solo
uso — in `player_tile.dart`, il file in eliminazione. **Eliminando
`player_tile.dart`, `VoteBadge` resta orfano.**

Perché conta: la pastiglia del voto è oggi **reimplementata 6 volte**.

| # | dove | forma |
|---|---|---|
| 1 | `core/widgets/vote_badge.dart` | il componente condiviso — 0 usi |
| 2 | `features/team/widgets/player_row.dart` | `_MediaChip` privato |
| 3 | `features/top_players/top_players_page.dart` | `_badge(...)` locale |
| 4 | `features/market/team_summary_page.dart` | `_badge(...)` locale |
| 5 | `features/team/team_roster_section.dart` | inline |
| 6 | `features/scores/widgets/pagella_widgets.dart` | inline |

`scoreColor()` ha 17 usi in 12 file — la fonte di verità è rispettata, ma la
*resa* è duplicata. E già oggi la formattazione diverge: `pagella_widgets`
scrive `8` per un intero (`toStringAsFixed(v % 1 == 0 ? 0 : 1)`), tutti gli
altri `8.0`. L'export vuole `8,0` con la virgola.

**Conseguenza**: `vote_badge.dart` si può ristrutturare **liberamente e per
primo** — nessuna call-site da rompere — e poi adottare nei 5 punti duplicati.
È il commit con il miglior rapporto fra rischio e resa di tutto il redesign.

### 5.2 «S.V.» — già rispettato quasi ovunque

Tutti e 10 i punti che rendono un voto assente scrivono già `'S.V.'` con i
punti. **Un solo scostamento, ed è in un commento**: `vote_badge.dart:8` dice
`/// [value] null ⇒ "SV" (senza voto)`, mentre il codice alla riga 27 scrive
correttamente `'S.V.'`. Da correggere il commento.

---

### 5.3 Cosa ha trovato la ricostruzione di `VoteBadge` (2026-08-17)

Tre cose emerse implementando il primo widget, tutte da tenere presenti per i
successivi.

#### Un difetto di layout che c'era già, e che nessun test testuale vedeva

`Container` con `alignment` avvolge il figlio in un `Align`, **che si espande a
tutta la larghezza disponibile**. Dentro un `Row` non si notava, perché i figli
ricevono vincoli illimitati sull'asse principale; dentro un `Column` la
pastiglia diventava larga quanto lo schermo — **776 px misurati**. Il difetto
era presente anche nella versione precedente del widget: non si era mai visto
perché l'unico consumatore la metteva in un `Row`.

Correzione: niente `alignment` sul `Container`, la cifra si centra con
`textAlign`. **Da controllare in ogni widget che usa `Container` con
`alignment` e una `minWidth`** — la casella dell'indice di §2.6 ha esattamente
la stessa forma e quindi lo stesso rischio.

#### La `minWidth` dell'export non contiene la fascia ≥ 10

`VoteBadge.jsx` dichiara `minWidth: 46` per la taglia `md`. Ma la scala dei voti
prevede esplicitamente valori ≥ 10 («i bonus possono superare il 10»), e anche i
malus possono dare un negativo: l'etichetta più larga è di **quattro** caratteri
(`10,0`, `−2,0`, `S.V.`), non tre.

Misurato in test: `9,5` → **69 px**, `10,0` → **86 px**, `S.V.` → **86 px**.
Con Archivo la differenza sarebbe di pochi pixel invece di 17, ma **non zero**:
la pastiglia si allarga passando da 9,5 a 10,0, ed è lo stesso ballo che le
cifre tabulari servono a evitare.

Da notare: il valore **precedente** del repo era `minWidth: 52`, che quattro
caratteri li conteneva. L'export è quindi una regressione su questo punto.

> **DECISIONE APERTA.** Ho implementato il `46` dell'export come da istruzione
> («ristruttura secondo l'export: geometria»). Se vale invece il principio che i
> numeri non devono ballare, `md` va portato a ~52 e `sm`/`lg` rimisurati col
> font definitivo. Non l'ho deciso io perché è un conflitto fra due tue
> istruzioni, non un dettaglio tecnico.

#### Cosa i golden coprono, e cosa no

Il font di test rende **ogni glifo come un quadrato di 1em**: nelle immagini di
riferimento le cifre sono rettangoli pieni, non numeri leggibili.

| i golden verificano | i golden NON verificano |
|---|---|
| fondo tenue e bordo di ognuna delle sei fasce | la forma delle cifre |
| l'inchiostro scuro della cifra | le larghezze reali (metriche del font sbagliate) |
| altezze delle tre taglie (30/34/40) | che ci sia scritto «S.V.» e non «SV» |
| didascalia fuori dal riquadro | la virgola decimale |
| che la pastiglia non si stiri | |

La colonna di destra è coperta da asserzioni `find.text` nello stesso file, non
dalle immagini. **Le due cose sono complementari e servono entrambe.**

Quando Archivo entrerà nel bundle (Fase 3) i quattro riferimenti vanno
rigenerati: è atteso, non una regressione.

```bash
flutter test --update-goldens --tags golden
```

Il tag `golden` è dichiarato in `dart_test.yaml`, quindi la CI può escluderli
con `--exclude-tags golden` se il rendering divergesse fra macchine.

---

### 5.4 Evidenze definitive dopo il reference gate (2026-08-18)

Chiuse dal reference gate, che ha ricostruito le schermate dall'HTML del
progetto Claude Design invece che dai PNG. Sono i vincoli con cui e' stata
corretta la Fase 1.

| evidenza | conseguenza |
|---|---|
| **Gli screenshot legacy non sono affidabili per la tipografia.** Furono renderizzati senza Manrope/Archivo: i font di ripiego sono piu' larghi e il testo sfora (03c ha righe sovrapposte, 06 troncate). Geometria e colori restano invece attendibili. | `design/screenshots/` non si usa come reference tipografica. Il render corretto sta in `build/design_render/` (non versionato). |
| **`VoteBadge` usa raggi 8 / 9 / 10, non `AppRadius.xs`.** Il commento di `tokens/radius.css` («xs 6: badge, pastiglia voto») e' smentito da tutte e 26 le pastiglie. | `AppRadius.xs` **resta** (10 usi reali per i chip di etichetta: «▲4», «5 / 5», «PRE-SEASON»), ma il badge non lo usa. 8 e' `AppRadius.sm`; 9 e 10 restano letterali finche' la scala dei raggi non viene rivista (Fase 3a). |
| **Il CSS del reference e' `content-box`.** `min-width:44px` + 1px di bordo per lato = **46 px visibili**. In Flutter il bordo di una `BoxDecoration` e' disegnato dentro il riquadro. | Le costanti del widget sono la dimensione **esterna** (46/48/52/62), non quella CSS. Copiare i numeri del CSS produrrebbe pastiglie piu' piccole di quelle approvate. Verificato misurando il widget renderizzato, non le costanti. |
| **Il totale di giornata del calendario non e' un `VoteBadge`.** Ha geometria propria (52x32 CSS) e soprattutto una mappatura colore diversa: `78,5` e' reso con la fascia verde 8-10, mentre `scoreColor(78.5)` darebbe verde scuro. | Fuori dal componente. Instradarlo su `scoreColor()` sarebbe l'unico modo per renderlo sbagliato. |
| **`S.V.` dentro una pastiglia esiste in UNA sola istanza** (schermata 06, contesto riga: stessa geometria, corpo 14 invece di 16, cifre tabulari rimosse). Le altre 4 occorrenze di S.V. nel reference non sono pastiglie: due sono testo nudo, una e' inline in un sottotitolo, una e' l'etichetta di una barra d'istogramma. | La resa ridotta e' implementata **solo** per `variant == riga`. Non e' estesa per analogia alle altre varianti e non esiste un golden che la dichiari approvata altrove. |
| **IBM Plex Mono e' nel reference, dentro i mock**: 22 usi (indici slot della pagella, «2 ORE FA», «MIN 8», «BUILD 214», «CODICE: DEADLINE-EXCEEDED» e il badge **«UFF.»** della schermata 40). Una decisione precedente lo aveva scartato come «solo documentazione»: era sbagliata. | **Contraddizione aperta, rimandata alla Fase 3b.** Fuori dallo scope della Fase 1: `VoteBadge` usa Archivo. |

Nota sul voto d'ufficio: il modello ha **due campi distinti**, non uno.
`ScoreDetail.votoPolitico` e' di **slot** (nessun subentrante idoneo) ed e'
quello che il badge rappresenta; `GiornataScoreModel.ufficio` e' di **giornata**
(44 punti, nessuna formazione mai salvata) e non passa da questo widget. Nessuno
dei due si deduce dal numero.

---

## 6. Schermate: export ↔ `lib/features/`

L'export descrive **41 schermate** (44 pannelli con le varianti `02b`, `03b`,
`03c`) in 9 flussi.

### 6.1 Schermate dell'export senza corrispettivo in `lib/features/`

| # | schermata | situazione (verificata con grep) |
|---|---|---|
| **02b** | GRAFICA DA CONDIVIDERE | **assente.** `share_plus` esiste ma serve solo l'invito alle leghe (`invite_link.dart`, `pending_invite_coordinator.dart`). Nessuna generazione d'immagine del punteggio |
| **09** | RICERCA GLOBALE | **assente.** La ricerca esiste solo *dentro* le singole liste (`market_players_page`, `team_roster_section`, `top_players_page`). Nessuna ricerca trasversale |
| **15** | SCONTRO DIRETTO — CONCEPT | **non è una schermata viva.** Esiste `lib/future_features/head_to_head/` con contracts, domain, fakes e una demo card. L'export lo marca «CONCEPT», quindi i due sono allineati come *intenzione*, non come schermata |
| **24** | SEI IN GIOCO | **nessun corrispettivo chiaro.** Stato di successo dopo la conferma rosa; oggi `team_summary_page` conferma ma non c'è una schermata dedicata |
| **35** | PRE-SEASON | **assente.** Zero occorrenze di preseason/pre-season in `lib/` |

### 6.2 `lib/features/` senza corrispettivo nell'export

| area | situazione |
|---|---|
| `account_blocked/blocked_account_page.dart` | nessuna schermata export per l'account bloccato |
| `maintenance/maintenance_page.dart` | nessuna schermata export per la manutenzione |
| `market/market_regulation_page.dart` | il regolamento del mercato non compare (a meno che sia assorbito in **25 · MERCATO DI GENNAIO**) |
| `profile/documento_page.dart` | caricamento del documento/tesseramento: assente |
| `profile/widgets/cambia_password_dialog.dart` | assente (**16 · PROFILO** non lo mostra) |
| `leagues/widgets/league_logo_editor.dart` | editor/crop del logo lega: assente |
| `notifications/widgets/notifications_prompt_banner.dart` | richiesta del permesso notifiche: assente |
| `future_features/news/` | **l'export non ha nessuna schermata news/editoriale**, benché lo scaffold esista |
| `future_features/feature_management/` | rollout e feature gate: nessuna schermata export (atteso, è infrastruttura) |

### 6.3 Corrispondenze dirette (33 su 41)

Mappate per nome di file e contenuto; **non** verificate schermata per
schermata contro i mockup — quello va fatto al momento di migrare ciascuna.

`01`→`home_dashboard` + `pagelle_home_section`/`last_matchday_card` · `02`→`last_matchday_page` ·
`03`→`pagelle_squadra_view` + `pagella_widgets` · `03b`→`voto_breakdown_widgets` ·
`03c`→`pagelle_logic` (parziale) · `04`→`notification_center_page` ·
`05`→`team_page` + `lineup_summary_view` · `06`→`lineup_selector_page` ·
`07`→`lineup_selector_page`/`swap_sheet` · `08`→`team_roster_section` ·
`10`→`roster_filter` + filtri mercato · `11`→`player_detail_sheet` ·
`12`→`top_players_page` · `13`→`my_leagues_page` · `14`→`league_detail_page` ·
`16`→`profile_page` · `17`→`startup`/`bootstrap_gate` · `18`→`login_page` ·
`19`→`register_page` · `20`→`onboarding_page` · `21`→`forgot_password_page` ·
`22`→`market_page`/`market_players_page` · `23`→`team_summary_page` ·
`25`→`market_page` · `26`→`create_league_page` · `27`→`league_detail_page` + `invite_link` ·
`28`→`invite_confirmation_page` · `29`→`league_detail_page` · `30`→`leaderboard_page` ·
`31`→`user_detail_sheet` · `32`→`calendar_page` · `33`→`notifications_profile_section` ·
`34`→`profile_page` + `auth_service` · `36`→`skeletons` · `37`→`connection_gate` ·
`38`→`error_state` + `sessione_scaduta_banner` · `39`→`finestra_builder` + `lineup_lock_badge` ·
`40`→`formazione_giornata_view` · `41`→`read_only_banner`

---

## 7. Vincoli in conflitto — tutti risolti

Quattro punti dove i vincoli, applicati alla lettera, non erano
contemporaneamente soddisfacibili. **Tutti sciolti il 2026-08-17.** Resta da
approvare la sola scala dimensionale proposta in §2.6 (avatar, indice,
skeleton), che è una decisione di design, non un conflitto fra vincoli.

**7.1 `app_theme.dart` — RISOLTO (2026-08-17).**
«Non si tocca» significa: **non si riscrive l'IMPIANTO.** Non si cambia quali
sotto-temi Material esistono né come sono cablati, non si converte ad alcuna
`ThemeExtension`, non si spezza il file. I **valori** al suo interno cambiano:
i `TextStyle` del `textTheme` (righe 43-124), il `fontFamily`,
`scaffoldBackgroundColor`, i colori e i raggi dei sotto-temi.

Un redesign che cambia la tipografia **deve** modificare questo file: la scala
tipografica vive qui e da nessun'altra parte. La formulazione è stata riportata
in `CLAUDE.md` (sezione «Design system») perché non vada persa.

**7.2 Gli stili numerici stanno in `app_theme.dart` — RISOLTO (2026-08-17).**
I 5 slot numerici in Archivo vivono in `app_theme.dart`, accanto al `textTheme`,
nella classe `AppNumeric`.

**`app_tokens.dart` NON importa material.** La sua purezza — Dart puro,
testabile senza Flutter — è una proprietà da conservare. E la tipografia vive
già in `app_theme.dart`: un secondo luogo significherebbe raccoglierla da due
punti al futuro refactor tipografico (§3.5), cioè peggiorare esattamente il
debito che quel refactor deve chiudere.

> **VINCOLO TECNICO NON NEGOZIABILE.** Ogni stile numerico deve portare
> `fontFeatures: const [FontFeature.tabularFigures()]`.
>
> Senza cifre tabulari, in una colonna di punteggi le cifre hanno larghezze
> diverse (un `1` è più stretto di un `8`) e i numeri **ballano fra le righe**.
> È lo stesso problema del `minWidth` sull'indice (§2.6), spostato **dentro** il
> numero invece che accanto: là si stabilizza la scatola, qui la cifra.

Nota d'attuazione: gli stili sono `static const` in una classe, non variabili
locali di `buildAppTheme()`. Dentro la funzione sarebbero irraggiungibili dai
widget, che è il contrario di ciò che serve.

**7.3 I raggi si ri-puntano widget per widget — RISOLTO (2026-08-17).**
Rinumerare `AppRadius` sul posto (sm 8→9, lg 16→14, xl 20→18) sposterebbe **56
usi in 24 file** in blocco, ma l'export vuole destinazioni diverse per usi
diversi (pastiglia voto su `xs` 6, card su `lg` 14, bottone fermo su `md` 12):
serve **giudizio per sito**, che una passata globale non può avere.

**Decisione: nessuno sweep.** I nuovi gradini (`xs`, `sheet`, `full`) si
**aggiungono** in Fase 1 senza toccare i valori esistenti; ogni call-site si
ri-punta **durante il riverniciamento del widget che la contiene**, nello stesso
commit. `sm`, `lg` e `xl` cambiano valore **per ultimi**, quando non resta
nessuna call-site che dipenda dai vecchi numeri.

Conseguenza pratica: fino a quel momento `AppRadius.sm` vale ancora 8 e `lg`
ancora 16. Un widget riverniciato che deve stare a 9 punta esplicitamente al
gradino nuovo. Il vantaggio è che in ogni istante l'app è coerente con sé
stessa, e non c'è un commit in cui 24 file cambiano forma insieme.

**7.4 I gradienti — RISOLTO dalla verifica (2026-08-17), non da una preferenza.**

Prima di scegliere fra le opzioni ho verificato se l'export contiene una sua
versione della card di comando. **La contiene**, e ha già deciso.

Prove, dal documento Schermate:
- didascalia della schermata 01: «Stesso Home del flusso deadline, stato
  diverso: **la card di comando cambia contenuto, non posizione**. Il verdetto
  resta il primo tap.»
- `BudgetRing.d.ts`: «Vive su **superficie brand-ink** (la card di comando di
  Oggi)», con `tone: "warning" | "success" | "error"` — «warning finché
  incompleto, success quando valido, error a deadline vicina».

Quindi lo stato è portato da **contenuto + `tone` dell'anello** su una
superficie brand-ink **piatta**. Non da una sfumatura.

Controprova cercata sull'intero export: `gradient` compare **4 volte**, e
nessuna è una superficie di card.

| occorrenza | cos'è |
|---|---|
| `conic-gradient(#4ADE9E 0 100%)` — Ø78 | arco dell'anello `BudgetRing`, al 100% |
| `conic-gradient(#4ADE9E 0 88%, rgba(255,255,255,.16) …)` — Ø74 | idem, all'88% |
| `conic-gradient(#94A3B8 0 58%, #D3DAE3 58% 100%)` — Ø82 | idem, al 58% in tono neutro |
| `radial-gradient(circle at 50% 42%, #043373 0%, #012452 72%)` | **fondo del loader** — e sono esattamente `loaderBgCenter`/`loaderBgEdge`, già nel repo |

I tre `conic-gradient` sono il modo in cui il CSS **disegna un arco di
progresso**: è una visualizzazione di dato, non decorazione. In Flutter un
anello si disegna con un `CustomPainter` o un `CircularProgressIndicator`, senza
gradiente. Il quarto è il loader, che il repo ha già con gli stessi due
esadecimali.

**Esito: i 5 gradienti di stato si convertono in superficie piatta + bordo.**
L'informazione sta nella **tinta**, non nella sfumatura: stessa tinta piena più
bordo conserva il significato al 100% e adotta il «bordo, non ombra»
dell'export. La home è già blu pieno, e una card con gradiente su superficie
brand piena è rumore visivo.

Due cose restano da guardare quando si arriverà alla card:
- `gradientLocked` (viola `#7C3AED`→`#5B21B6`): l'export **non ha alcun viola**.
  Lo stato «bloccato» va ricondotto a un tono esistente, o il viola resta come
  eccezione dichiarata.
- **`accentGiornata` `#7C3AED` non è uno stato, è un accento di brand** (serve a
  distinguere la classifica di giornata dalla generale). Va valutato a parte dai
  gradienti: probabilmente si tiene.
- `#D3DAE3`, la traccia neutra dell'anello, **non è un token** di `colors.css`:
  è un letterale, come `#F0FAF6`/`#9FDCC6` dello stato `owned` (§1.1).

**Restano aperti: avatar, indice, skeleton** — proposti in §2.6 con valori
espliciti, **da approvare**. Non implementati.

---

## 8. Ordine di lavoro proposto

Ordinato per *rischio crescente* e per dipendenze reali, un widget o una
schermata per commit, `flutter analyze` dopo ciascuno.

**Fase 0 — decisioni (nessun codice).** I punti di §7.

**Fase 1 — token additivi, rischio quasi nullo.**
1. `app_colors.dart`: aggiungere i 26 token nuovi (`-ink`, `-soft`,
   `text-tertiary`, `on-brand`, sdoppiamento podio). **Solo aggiunte**: nessuna
   resa cambia, nessuna call-site si muove.
2. `app_tokens.dart`: aggiungere `AppRadius.xs`/`sheet`/`full`, gli spessori di
   tratto, elevazione e movimento. Sempre solo aggiunte.

**Fase 2 — i 9 valori che cambiano.** `background`, `success`, i quattro
`*Soft`, i due del podio. Da fare in un commit isolato e guardando le
schermate: è qui che la resa cambia davvero. `AppLayout.pagePadding` **no**, da
rinviare (§1.2).

**Fase 3 — `app_theme.dart`: valori, non impianto** (§7.1). `fontFamily` + le 6
mappe tipografiche + `scaffoldBackgroundColor`. Prima serve il bundling di
Manrope e Archivo in `pubspec.yaml` (§3.2), altrimenti il `fontFamily` punta a
un font che non c'è e Flutter ripiega in silenzio sul font di sistema.

È la fase con il raggio d'azione più ampio di tutte: `scaffoldBackgroundColor` e
`textTheme` valgono per **ogni** schermata, comprese le 8 che nessuno
riverniciarà (§9). Va guardata a schermo su almeno una pagina per area.

**Fase 4 — `vote_badge.dart`, il commit migliore che ci sia.** 0 call-site vive
(§5.1): ristrutturazione libera a `size: sm/md/lg` + triplette + virgola
decimale, e correzione del commento «SV» → «S.V.». Poi l'adozione nei 5 punti
duplicati, **un commit per punto**.

**Fase 5 — foglie a soli valori.** Le tre strisce globali (eliminando i
`Color(0x…)` letterali, incluso il terzo rosso `#B91C1C`), `app_snackbar`,
`section_header`, `metric_card`, `empty_state`, `error_state`,
`connection_gate`. Indipendenti fra loro: parallelizzabili.

**Fase 6 — NON esiste una fase dei raggi** (§7.3). Il ri-puntamento avviene
**dentro** il commit di ciascun widget, non con una passata globale. I valori di
`sm`/`lg`/`xl` cambiano solo alla fine, quando nessuna call-site dipende più dai
vecchi numeri.

**Fase 7 — strutturali, dalla meno esposta alla più esposta.**
`app_filter_chip` (+`CategoryBadge`) → `status_banner` (8 call-site) →
`counters_header`→`BudgetRing` → `player_detail_sheet`.

**Fase 8 — la riga atleta.** `player_row.dart` riscritto con dorso di
categoria, `reason` motivato, `VoteBadge` condiviso, avatar condiviso, token al
posto dei letterali. Poi eliminazione di `player_tile.dart` e riallineamento di
`skeletons.dart`. 9 call-site in 4 file: è il commit più rischioso, e va per
ultimo.

**Fase 9 — le schermate**, una per commit.

### 8.1 Ordine completo dei widget, per rapporto rischio/resa

Dalla tabella valori/struttura di §5. **Resa** = duplicazioni eliminate e
scostamenti dal design corretti. **Rischio** = call-site toccate × entità del
cambio d'API. Un widget per commit, `flutter analyze` dopo ciascuno, raggi
ri-puntati dentro lo stesso commit.

| ord. | widget | tipo | call-site | resa | rischio | perché qui |
|---|---|---|---|---|---|---|
| **1** | `vote_badge.dart` | STRUTT. | **0** | **altissima** | **nullo** | 0 call-site vive + elimina 5 duplicazioni della pastiglia. Ristrutturazione libera. **Il primo widget del redesign** |
| 2 | *adozione* di `VoteBadge` nei 5 duplicati | — | 5 siti | alta | basso | un commit per sito: `player_row._MediaChip`, `top_players._badge`, `team_summary._badge`, `team_roster_section`, `pagella_widgets` |
| 3 | `read_only_banner.dart` | VALORI | 0 (shell) | media | nullo | uccide un `Color(0x…)` letterale |
| 4 | `sessione_scaduta_banner.dart` | VALORI | 0 (shell) | media | nullo | uccide **il terzo rosso** `#B91C1C`, che non è un token di nessuno |
| 5 | `regole_disallineate_banner.dart` | VALORI | 0 (shell) | media | nullo | uccide un `Color(0x…)` letterale |
| 6 | `app_snackbar.dart` | VALORI | funzione | bassa | nullo | si muove col nuovo `success` |
| 7 | `section_header.dart` | VALORI | — | bassa | nullo | pill del conteggio su `sm` 9 |
| 8 | `empty_state.dart` | VALORI | — | bassa | nullo | icona su `iconState` 32 |
| 9 | `error_state.dart` | VALORI | — | bassa | nullo | idem |
| 10 | `metric_card.dart` | VALORI | — | media | basso | serve decidere se il numero è `display` 40 o `num-price` 26 |
| 11 | `connection_gate.dart` | VALORI | overlay | media | basso | 3 `TextStyle` inline → `textTheme`; icona → `iconHero` 48 |
| 12 | `custom_text_field.dart` | via tema | — | — | **nullo** | **niente da fare**: erede di `InputDecorationTheme`. Si aggiorna da sé in Fase 3 |
| 13 | `confirm_dialog.dart` | via tema | — | — | **nullo** | idem, dal `dialogTheme` |
| 14 | `player_avatar_circle.dart` | VALORI + API | 1 | media | basso | passa da `radius` a `size` (§2.6). **Va prima di `player_row`**, che lo consuma |
| 15 | `app_filter_chip.dart` | STRUTT. parz. | — | media | medio | uccide i tre `999` letterali → `AppRadius.full`; `CategoryBadge` copre solo la sigla, il filtro resta nostro |
| 16 | `status_banner.dart` | STRUTT. | **8** in 7 file | media | **medio-alto** | l'export non ha il titolo: ogni call-site va riletta per decidere dove finisce il `title` |
| 17 | `counters_header.dart` → `BudgetRing` | STRUTT. | 1 | alta | **alto** | metafora diversa (anello ≠ contatori testuali): serve una decisione di design prima del codice |
| 18 | `player_detail_sheet.dart` | STRUTT. | 1 | alta | **alto** | l'export gli dedica una schermata intera (11) |
| 19 | `player_row.dart` *(features/team)* | RISCRITTURA | **9** in 4 file | **altissima** | **il più alto** | dorso categoria, `reason` motivato **da costruire da zero**, avatar e `VoteBadge` condivisi, token al posto di 6 letterali e di `Colors.white` |
| 20 | `player_tile.dart` | ELIMINAZIONE | 0 | — | basso | **solo dopo il 19**: è la riserva di capacità (`disabledReason`, opacità .55) da cui copiare |
| 21 | `skeletons.dart` | riallineamento | 1 | media | basso | **solo dopo il 19**: si deriva dalla riga nuova (§2.6), non da `PlayerTile` |
| — | `finestra_builder.dart` | — | — | — | — | **non toccare**: zero presentazione |
| — | `dismiss_keyboard.dart` | — | — | — | — | **non toccare**: zero presentazione |

Due vincoli d'ordine non negoziabili, gli unici del piano:
- **14 prima di 19** — `player_row` consuma `PlayerAvatarCircle`;
- **19 prima di 20 e 21** — `player_tile` è la sorgente da cui `player_row`
  eredita `reason` e l'opacità, e `skeletons` non può imitare una riga che non
  esiste ancora.

Tutto il resto (3-13) è indipendente e parallelizzabile.

---

## 9. Le 9 aree senza design — politica di riverniciatura minima

Nove aree di `lib/features/` non hanno corrispettivo nell'export (§6.2). Il
rischio è reale: accanto alle schermate rifatte sembreranno vecchie.

**Politica proposta: riverniciatura minima.** Solo adozione dei token nuovi e
del `textTheme`; **nessuna ristrutturazione**, nessun cambio di layout, nessun
componente nuovo. Se un'area richiede più di questo, non è riverniciatura: è
design che manca, e va chiesto all'export.

Cosa comprende, e solo questo:
- `TextStyle` inline → `textTheme`;
- `Color(0x…)` e `Colors.*` → token di `AppColors`;
- spaziature e raggi letterali → `AppSpacing` / `AppRadius`;
- icone → gradini di `AppSizes` (§2.6) e suffisso `_rounded`.

### 9.1 Stima di impatto visivo

Misurata sui proxy: usi dei 9 token che cambiano, `TextStyle` inline,
`Color(0x…)`, `Colors.*`, `AppRadius`. **Nessuna delle 8 pagine usa i 9 token
che cambiano**: la loro deriva non verrà dai colori locali ma da fondo pagina e
tipografia, che sono **globali** e arrivano gratis con la Fase 3.

| area | righe | `TextStyle` | `Color(0x` | `Colors.` | `AppRadius` | impatto visivo atteso |
|---|---|---|---|---|---|---|
| `market_regulation_page.dart` | 156 | **5** | 0 | 1 | 0 | **alto** — pagina di sola lettura, densa di testo: è il posto dove una tipografia nuova si nota di più, e ha il maggior numero di stili inline che **non** la seguiranno |
| `notifications_prompt_banner.dart` | 229 | 2 | 0 | 0 | 0 | **alto** — sta in linea accanto a contenuto riverniciato, quindi il confronto è immediato e visibile |
| `blocked_account_page.dart` | 73 | 2 | **1** | 2 | 0 | **medio-alto** su una pagina intera, ma **rara**: la vede solo un utente bloccato |
| `maintenance_page.dart` | 54 | 1 | **1** | 1 | 0 | **medio-alto** a schermo pieno, **rara** allo stesso modo |
| `league_logo_editor.dart` | 209 | 1 | 0 | 3 | **2** | **medio** — i 2 `AppRadius` derivano quando `lg` passa a 14; i 3 `Colors.*` restano fuori dal sistema |
| `documento_page.dart` | 122 | 2 | 0 | 0 | 0 | **basso** — quasi tutto dal tema |
| `modifica_profilo_dialog.dart` | 159 | 1 | 0 | 0 | 0 | **basso** — dialog, erede di `dialogTheme` |
| `cambia_password_dialog.dart` | 148 | 1 | 0 | 0 | 0 | **basso** — idem |
| `future_features/` (news, rollout, gallery) | — | — | — | — | — | **nessuno per l'utente**: non è raggiungibile in produzione. Riverniciarlo ora è lavoro sprecato |

**Costo totale della riverniciatura minima**: ~15 `TextStyle` inline, 2
`Color(0x…)`, 7 `Colors.*`, 2 `AppRadius` su 1.150 righe in 8 file. È piccolo —
il rischio non è il costo, è **dimenticarsele**.

**Non decido quali fare.** L'ordine suggerito dall'impatto è:
`market_regulation_page` → `notifications_prompt_banner` →
`league_logo_editor` → le due pagine di stato → i tre dialog/form →
`future_features` (mai, finché non è raggiungibile).

---

## 10. Promemoria di verifica

- `flutter analyze` deve restare a **zero problemi** dopo ogni commit.
- `flutter test` deve restare verde (810 test al 2026-08-17).
- `dart format --output=none --set-exit-if-changed .` è il gate di formattazione.
- Su Android **ogni** run e build vuole `--flavor` **e** un
  `--dart-define=FYP_ENV` coerente col flavor. Senza `--flavor` Flutter stampa
  «Gradle build failed to produce an .apk» **anche a build riuscita**: è un
  errore di lookup, non di build. Prima di concludere che qualcosa è rotto,
  `ls build/app/outputs/flutter-apk/`.

```bash
flutter run --profile --flavor beta --dart-define=FYP_ENV=beta -d <device-id>
```
