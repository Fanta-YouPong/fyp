# Audit responsive — fyp (baseline 457ca2c)

## Stato attuale

L'app è progettata SOLO per smartphone verticale. Uniche eccezioni:
`OnboardingPage` (maxWidth 480) e la griglia di `TeamSummaryPage`
(`SliverGridDelegateWithMaxCrossAxisExtent`). Nessun breakpoint condiviso.

## Rilievi per classe di viewport

### Smartphone piccolo (~320–360 dp)

- Home: Row Posizione+Punteggio regge; saluto 28px + emoji va a capo presto.
- Formazione: 3 chip progresso + 3 tab OK; footer Salva 56px OK.
- Mercato: header contatori + budget + warning budget possono sommarsi a ~180dp
  fissi sopra la lista → poca lista visibile.
- Auth: card 24px padding dentro 24px page padding: margini stretti ma ok.

### Smartphone standard/grande (390–430 dp)

- Esperienza di riferimento attuale: nessun problema strutturale.

### Tablet (~768–1024 dp)

- Bottom navigation con 5 voci stirate su tutta la larghezza: target enormi,
  aspetto non intenzionale.
- Liste full-width: righe giocatore lunghissime (nome a sinistra, azione a destra
  separati da 600+ dp di vuoto) — leggibilità pessima.
- Dialog di conferma Material si comportano bene (larghezza intrinseca).

### Desktop (≥1024 dp) e desktop largo (≥1440 dp)

- **La shell è un'app mobile allargata**: bottom bar in basso su schermo 1440px,
  contenuto full-width, nessuna max-width.
- Classifica: card a tutta larghezza illeggibili.
- Mercato wizard: PageView full-width con footer full-width; RangeSlider largo
  1300px inutilizzabile con precisione.
- UserDetailSheet: bottom sheet trascinabile full-width — pattern mobile su desktop.
- Auth: colonna singola centrata, accettabile ma povera.
- Nessun hover state intenzionale (default Material soltanto).

## Breakpoint semantici adottati dal redesign

Basati sul cambio di layout, non su device:

| Token | Soglia | Layout |
| --- | --- | --- |
| `compact` | < 600 dp | bottom navigation, colonna singola, sheet |
| `medium` | 600–1023 dp | NavigationRail, contenuto max ~720 dp, dialog al posto di sheet |
| `expanded` | ≥ 1024 dp | NavigationRail estesa/opzioni a 2 colonne dove sensato, contenuto max ~1080 dp |

Regole: ogni pagina passa da un wrapper di layout condiviso (page padding +
max width); i componenti non conoscono i breakpoint (solo i layout li usano);
nessun breakpoint locale ad-hoc nei widget.

## Problemi puntuali da correggere

| Dove | Problema | Correzione |
| --- | --- | --- |
| Shell | bottom bar su ogni larghezza | NavigationBar (compact) / NavigationRail (medium+) |
| Tutte le liste | full-width senza limite | max content width via wrapper |
| UserDetailSheet | sheet su desktop | sheet (compact) / Dialog (medium+) |
| Market wizard | footer e slider full-width | contenuto vincolato al wrapper |
| Auth | colonna povera su desktop | card centrata con max width e brand |
| Home | colonna singola su desktop | griglia a 2 colonne per card su expanded |
| TeamSummary griglia | già adattiva | mantenuta, allineata ai token |
