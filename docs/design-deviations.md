# Scostamenti dal design — intenzionali e registrati

Questo documento **non supera il Design System**: spiega perché
un'implementazione approvata può differire dalla revision adottata in
[`design/current/`](../design/current/). La gerarchia sta in
[`design/README.md`](../design/README.md).

Prima di risolvere una contraddizione fra codice e design, si guarda qui.

---

## A. Scostamenti di piattaforma — attivi

Differenze fra il web, su cui il Design System è espresso, e Flutter, su cui
l'app è scritta. **Nessuna di queste è debito**: sono traduzioni corrette dello
stesso intento in una piattaforma diversa.

| Comportamento nel design | Comportamento in Flutter | Motivo | Debito? |
|---|---|---|---|
| `conic-gradient` per l'arco dell'anello budget | `CustomPainter` (o `CircularProgressIndicator`) che disegna l'arco | Flutter non ha il gradiente conico del CSS. L'arco è **un dato**, non una decorazione: conta il valore mostrato, non la tecnica | **NO** |
| `:hover` con `filter: brightness()` | Nessun equivalente obbligatorio; su touch esistono press e stato selezionato | L'app è nata mobile e non ha hover. Le regole hover del DS sono convenzioni del kit web, dichiarate tali nel suo readme | **NO** |
| Scrollbar del browser | Comportamento nativo della piattaforma | Non si ridisegna una scrollbar di sistema: su mobile non esiste, su desktop appartiene all'OS | **NO** |
| Feedback d'interazione CSS (`filter: brightness(.94)` in press) | `InkWell` / ripple Material e nodi `Semantics` | Il ripple è il linguaggio di pressione della piattaforma e porta con sé l'accessibilità. Replicare il `brightness` perderebbe il feedback tattile atteso | **NO** |
| `box-sizing: content-box` del CSS | Bordo disegnato **dentro** il riquadro da `BoxDecoration` | Modelli di box diversi. Le costanti nel codice sono la dimensione **esterna visibile**; vedi §C | **NO** |
| Font caricati da `@font-face` / CDN | `.ttf` statici bundlati in `assets/fonts/` dichiarati in `pubspec.yaml` | Un'app mobile non può dipendere da una CDN. Attivazione prevista in Fase 3b | **NO** |

---

## A-bis. Scostamenti di prodotto decisi dopo l'adozione del design

Il Design System descrive i componenti, non decide quali destinazioni stiano
nella barra. Queste sono decisioni di prodotto prese **dopo** l'adozione della
revision congelata: si registrano qui perché chi confronta il codice con il
kit non le scambi per un errore d'implementazione.

### A-bis.1 · Le Leghe private nella barra, il Profilo fuori

**Cambiamento.** La quinta destinazione della barra era `Profilo`; ora è
`Leghe`. Il Profilo è una rotta di primo livello, aperta con `push`
dall'avatar in testata presente su tutte e cinque le schermate.

**Perché.** Le Leghe private erano raggiungibili da **un solo punto in tutta
l'app**: una voce dentro il Profilo. Una barra di navigazione porta i posti in
cui si torna, e una competizione con gli amici è esattamente questo; il
Profilo è impostazioni, documenti e dati anagrafici, che si aprono quando
servono. Gli ingressi al Profilo passano da uno a cinque, non a zero.

**Vincoli tenuti fermi.** Restano **cinque** destinazioni: nessuna sesta, come
già raccomandato in `docs/future-features/navigation.md`. Gli indici cablati
`0` (Oggi) e `1` (Squadra) non cambiano significato, perché lo scambio avviene
in posizione 4.

**Difesa contro la regressione.** `test/navigation_shell_contract_test.dart`
verifica che destinazioni e rami restino in numero uguale — un controllo che
prima non esisteva e che nessun test poteva sostituire, perché nessuno tocca
tutte le schede.

### A-bis.2 · Gli inviti alle leghe viaggiano come CODICE, non come link

**Cambiamento.** La sezione invito mostra, copia e condivide il **codice**
d'invito. Il messaggio condiviso non contiene alcun indirizzo del sito: solo
il codice e, quando noti, i link agli store per scaricare l'app. `MyLeaguesPage`
ha un campo per entrare scrivendo o incollando il codice.

**Perché.** Un link d'invito porta con sé un dominio, cioè un pezzo
d'infrastruttura che l'invito non richiede: se non è associato all'app si apre
il browser, se cambia gli inviti vecchi muoiono, e nel frattempo dentro l'app
compare un indirizzo che con le leghe non c'entra. Un codice si legge, si
detta e si incolla senza dipendere da nulla.

**Limite dichiarato.** Il codice odierno è il token opaco emesso da
`createLeagueInvite`: 32 caratteri, quindi **incollabile ma non comodo da
digitare**. Renderlo corto e dettabile è lavoro di backend, e va rilasciato
**insieme** al cambio delle costanti in `lib/core/services/invite_link.dart`
(vedi il commento su `kInviteCodeLunghezzaMin`): cambiarne una sola delle due
rompe in silenzio la cattura degli inviti pendenti.

### A-bis.3 · Segnalazione e blocco locale (requisito degli store)

**Aggiunta.** Un foglio di segnalazione a motivi chiusi su utenti e leghe, un
elenco locale di utenti nascosti, e il contatto di supporto raggiungibile
anche da un account bloccato.

**Perché non è nel Design System.** Il kit non copre la moderazione. I
componenti usati sono tutti già suoi (foglio modale, dialogo di conferma,
`StatusBanner`, `EmptyState`, `SettingsRow`): non è stato introdotto alcun
pattern nuovo.

**Limite dichiarato, e scritto anche nella UI.** Il blocco è
**per-dispositivo**: nasconde nome e immagine a chi blocca, non rimuove nulla
per gli altri e non impedisce all'altra persona di vedere il profilo. Una
segnalazione persistita lato server richiederebbe una collezione e una regola,
che vivono in **gestfyp**.

**Perché si maschera invece di far sparire.** Le posizioni in classifica sono
dense ranking calcolato dal server: togliere una riga farebbe leggere «1, 2, 4»
come una squalifica, e rinumerare sarebbe raccontare una classifica che non
esiste. Il punteggio è un fatto di gioco; il nome è la parte scelta da una
persona, e quindi la sola che si può abusare.

---

### A-bis.4 · La schermata d'avvio è una posa ferma, non l'animazione

**Cambiamento.** L'avvio è coperto da `FypStartupScreen`: il gradiente del
loader più la resa statica già approvata (`fyp_loader_fallback.png`).
`FypLoaderAnimation` resta nel repository, con i suoi test, ma non è più
cablata all'avvio.

**Perché.** Non è una scelta estetica, è una conseguenza. Il pacchetto di
design dichiara che la coreografia **non ha pose stabili intermedie**
(`docs/loader/README_IMPLEMENTATION.md`, «Final hold … stable frame» è la sola
posa ferma), e da lì discendeva l'obbligo di lasciarla finire prima di uscire:
`exitSceneMs = mainMs`. Il costo misurato sui valori del repo è
`T = 875 + 0,375·R` per un bootstrap concluso entro 560 ms — circa 875 ms di
scena contro i 288–458 ms di lavoro reale misurati su device. «Uscire appena
l'app è pronta» e «mostrare la scena intera» non possono valere insieme: la
prima è stata scelta.

**Cosa si guadagna, oltre al tempo.** Il logo compariva a 900 ms e diventava
pieno a 1300: su un avvio veloce non si vedeva **mai**. Nella posa ferma è a
schermo dal primo istante, a ogni avvio. La tinta è la stessa dello splash
nativo (`#012452`), quindi il passaggio dal processo nativo a Flutter non
produce alcun salto.

**Regolamento e accessibilità.** Nessun impatto: il percorso a movimento
ridotto mostrava già esattamente questa immagine, e ora è il percorso unico —
sparisce anche il suo minimo di 300 ms.

**Aggiornamento del 18/09/2026 (#117): un pavimento, deciso dal titolare.**
Tolto ogni minimo, su iPhone con rete veloce l'avvio si chiudeva in poche
centinaia di millisecondi e la schermata si percepiva come uno sfarfallio.
Il titolare ha chiesto che resti leggibile per **almeno 2,5 secondi**:
`FypLoaderSpec.durataMinimaSchermataAvvio`, applicata dal `FypBootstrapGate`.
Non contraddice quanto sopra, lo completa: ciò che era stato tolto era una
scena da far finire — un minimo *derivato* da una coreografia, diverso a ogni
cambio di regia e invisibile nel codice. Questo è un minimo **dichiarato**,
parte al mount insieme al bootstrap e quindi non si somma a un avvio lento.

**Eccezione `AppColors` registrata.** `FypStartupScreen` riferisce
`AppColors.loaderBgCenter` e `loaderBgEdge`. Sono i due colori dello splash, e
non stanno nel `ColorScheme` per un motivo che non è pigrizia: sono
**replicati nelle risorse native** — `fyp_splash_bg` su Android, la
`LaunchScreen` su iOS, il `body` di `web/index.html` — e il loro compito è
combaciare con quelle, non partecipare al tema dell'app. Prenderli da
`Theme.of(context)` significherebbe che una modifica al tema può scollare il
primo frame di Flutter dallo splash nativo senza che nessuno se ne accorga.
L'eccezione **non aumenta il debito**: i due riferimenti erano già in
`FypLoaderAnimation`, che l'avvio non usa più, e il conteggio fuori dal tema è
sceso da 589 a 587.

**Aggiornamento del 10/10/2026: niente quadrato, e un segno di attività.**
Il titolare ha segnalato la schermata d'avvio «bloccata o strana». Due cause,
due correzioni:
- `fyp_loader_fallback.png` era un RGB opaco con il proprio fondo dipinto,
  più scuro del gradiente della schermata ai suoi bordi: si vedeva un
  quadrato. L'immagine ora ha un canale alfa che sfuma i bordi (fascia del
  7% del lato, angoli più morbidi): la luce della scena si fonde nel
  gradiente. Contenuto invariato.
- 2,5 secondi di posa ferma senza alcun movimento sembravano un'app
  bloccata. Sotto la scena c'è un `CircularProgressIndicator` sottile,
  nel bianco del tema (`colorScheme.onPrimary`, 75%), e lo stesso spazio
  sopra tiene la scena al centro esatto, dove la lascia lo splash nativo.
  Con le animazioni ridotte l'indicatore non c'è.

---

### A-bis.5 · Gli scheletri di caricamento, e dove NON si mettono

**Contesto.** Fra i «punti ancora aperti» questo documento registra: «Skeleton:
il Design System non ha un componente di caricamento». Il componente però
esiste già nel repo (`lib/core/widgets/skeletons.dart`, fermo e senza
luccichio) ed era già usato dalle Leghe e dal centro notifiche. Restava aperto
**dove** applicarlo, non come.

**Decisione.** Lo scheletro sostituisce lo spinner a tutta pagina dove la forma
del contenuto è nota in anticipo — Home, Squadra, Classifica, elenco del
foglietto di scelta atleta — e **solo** per le parti che dipendono davvero
dalla lettura. Testata, ricerca, filtri, contatori e struttura restano a
schermo: non dipendono da alcun fetch, e toglierli per rimetterli un istante
dopo sposta il contenuto sotto il dito di chi sta già scorrendo.

**Dove NON si mette.** I pulsanti che salvano e la sentinella di paginazione
dei Top Players restano spinner: sono attese brevi in un punto piccolo, che è
esattamente ciò che uno spinner descrive bene.

**Fermo, non animato.** Coerente con la scelta già argomentata in
`skeletons.dart`: la struttura stabile comunica già «sta arrivando contenuto
qui», e un luccichio costerebbe un'animazione continua su una schermata che per
definizione è di passaggio. Se il DS live dirà altro, va ri-congelato secondo
la procedura di `CLAUDE.md`, non consumato in silenzio.

### A-bis.6 · La fascia si vede: pastiglia colorata e spiegazione interattiva

**Contesto.** Fino alla 2.0.2 la fascia ufficiale («2.3») era un dato tecnico
del listino, mai mostrato: il filtro per fascia era stato tolto dal mercato e
tre test presidiavano che l'etichetta non comparisse. Il Design System non ha
un componente per la fascia.

**Decisione del titolare (10/10/2026).** La fascia si mostra, chiara e
colorata, in mercato, rosa e formazione, e il regolamento in app la spiega con
una grafica interattiva. Lo stesso giorno il sito ha pubblicato la tabella
delle fasce nel regolamento (fyp-site#44).

**Come.**
- `FasciaBadge` (`lib/core/widgets/fascia_badge.dart`): pastiglia piena nella
  tinta della **categoria** della fascia, testo bianco. Nessuna palette nuova:
  la mappatura vive in `fasciaColor()` (`lib/core/theme/fascia_colors.dart`),
  unica come `scoreColor()`, e i widget non leggono `AppColors` da sé — il
  conteggio congelato resta invariato.
- Nella riga atleta (`PlayerRowCard.fascia`) sta in testa alla riga di
  contesto e dice «Fascia 2.3» per intero: un «2.3» da solo accanto al voto si
  leggerebbe come un altro voto. Resta anche sulle righe bloccate, accanto al
  motivo.
- Nel riepilogo della formazione la griglia a tre colonne (`LineupCard`) non
  c'è più (audit UI del 15/10/2026, intervento 10): i titolari sono righe
  atleta come quelle della rosa, quindi la fascia è la stessa «Fascia 2.3»
  della riga.
- `FasceExplorer` apre il regolamento (`DocumentoPage`): sesso, rank (slider,
  più/meno, tocco sul segmento) e la scheda che spiega l'etichetta. I numeri
  vengono solo da `fasceUfficiali`.

- Nella scheda di dettaglio dell'atleta: pastiglia grande sotto il nome e
  riga «Fascia» per esteso (`fasciaPerEsteso()`), con il range di rank.

**Cosa NON cambia.** Niente filtro per fascia nel mercato: categoria, genere e
prezzo bastano.

---

## B. Regolamento e accessibilità che prevalgono sul design

Casi in cui una regola di gioco o un requisito di accessibilità **vince** sulla
resa visiva. Questi vanno rispettati anche quando il design mostra altro.

| Vincolo | Effetto sull'implementazione | Origine |
|---|---|---|
| **Target interattivo minimo 48dp** | Quando il riquadro visivo è più piccolo (pastiglia, chip, casella indice), l'area **toccabile** si estende a 48dp senza ingrandire il disegno | Accessibilità; il DS stesso dichiara `--fyp-touch-min: 48px` «senza eccezioni» |
| **Le soglie della scala voti** (`≤4` · `<6` · `<8` · `<10` · `≥10`) | Vivono **solo** in `score_colors.dart`. Nessun componente le riscrive, nemmeno per derivare un fondo | Regolamento di gioco |
| **Il voto d'ufficio non si deduce dal numero** | `votoPolitico` (slot) e `ufficio` (giornata) arrivano dal modello. Mai `value == 4` né `value == 44` | Regolamento: i valori possono cambiare, la semantica no |
| **`S.V.` con i punti**, mai `SV`, mai `0` | Un voto assente non è uno zero: lo zero vero è un voto negativo e resta rosso | Regolamento + copy di prodotto |
| **Il colore non è mai l'unico segnale** | Accanto alla tinta c'è sempre una cifra, un'icona o una parola | Accessibilità (daltonismo) |
| **Ogni divieto porta il suo motivo, con i numeri** | Un elemento non selezionabile è attenuato **e** spiega perché | Regola di prodotto; nel DS è la regola di copy dichiarata più importante |
| **La tinta di riuscita non scrive** | `success` **#0FA47A** resta la TINTA del DS e fa solo tratti e velature; ogni glifo e ogni fondo pieno con testo bianco sopra usa `successInk` **#0F7A5A** (`--fyp-success-ink`) | Accessibilità: misurato, #0FA47A dà **3.18:1** sul bianco e **2.83:1** su `successSoft`, sotto AA testo e — sul soft — sotto anche la soglia 3:1 del non testo. Con l'inchiostro si sale a 5.31:1 e 4.73:1, **meglio** del 5.02/4.52 del verde unico precedente |

**Perché il ruolo INK non è un'aggiunta al DS.** `tokens/colors.css` dichiara in
testa il modello a tre ruoli — «ogni famiglia semantica ha TINTA (bordo/segno),
`-soft` (superficie) e `-ink` (testo sopra il soft). Mai una sola tinta con
opacità diverse: l'alpha calcolato non regge il contrasto AA su tutte le fasce»
— e definisce `--fyp-success-ink` esplicitamente. Adottare solo la tinta
significherebbe implementare metà del token e romperne il contratto.
`selected` / `selectedSoft` / `selectedInk` restano alias del verde di riuscita.

---

## C. Contraddizioni legacy risolte — NON sono debito attivo

Registrate perché una sessione futura non riapra decisioni già chiuse
ritrovando il vecchio export. **Non c'è niente da fare su queste voci.**

| Contraddizione legacy | Risoluzione | Dove vive ora |
|---|---|---|
| `VoteBadge` con taglie `sm / md / lg` | Sostituite da varianti di **contesto**: `pagella · riga · verdetto · dettaglio`. Il corpo del numero non cresce col riquadro (46→17, 48→16), quindi una scala ordinata mentiva | `tokens/components.css`, `VoteBadge.d.ts` |
| `VoteBadge` con `radius 6` (`--fyp-radius-xs`) | Metriche di componente **8 / 9 / 9 / 10**. `--fyp-radius-xs` (6) resta valido: è il raggio dei chip di etichetta | `tokens/components.css`, `tokens/radius.css` |
| `VoteBadge` con `caption` | **Rimossa.** Zero didascalie nelle 26 pastiglie del design approvato | `VoteBadge.jsx` |
| Dimensioni CSS `content-box` copiate alla lettera | Normalizzate alla **dimensione esterna visibile**: 46×34 · 48×36 · 52×40 · 62×42 | `tokens/components.css`, `vote_badge.dart` |
| Screenshot legacy usati come reference tipografica | Marcati non autoritativi: renderizzati senza i font corretti, testo sovrapposto e troncato | `design/README.md`, `reference/README.md` del DS |
| IBM Plex Mono per 22 micro-etichette | Sostituito dal ruolo **technical label**: Manrope 700, tracking `.08em`, maiuscoletto dove previsto. Nessuna terza famiglia | `tokens/typography.css` |
| `_ds_manifest.json` come artefatto di identità | Escluso: resta stale dopo scritture API e dopo salvataggio UI. La revision è identificata dalle sorgenti e dai loro digest | `design/current/ADOPTION.json` |

---

## Punti ancora aperti, non risolti qui

Non sono scostamenti: sono decisioni che il Design System dichiara mancanti e
che vanno prese quando si arriverà a implementarle.

- **Totale di giornata** (`78,5`, `67,0`, il `44` d'ufficio): non è un
  `VoteBadge` e ha una mappatura colore **diversa** dalla scala del voto
  individuale — nel design `78,5` è verde dove `scoreColor` darebbe verde scuro.
  Le metriche esistono (`--fyp-day-total-*`), la regola di colore no.
- **Skeleton**: il Design System non ha un componente di caricamento. Il
  componente e la sua applicazione sono decisi in §A-bis.5; resta aperto solo
  se il DS vorrà definirne uno proprio.
- **Striscia globale** (sessione scaduta, sola lettura, regole disallineate):
  tre widget esistono nel repo, il DS non copre il pattern e il suo `Banner`
  esplicitamente non è quel componente.
- **`error` su `errorSoft` non passa AA per il testo — DEBITO APERTO.**
  Misurato: `error` **#E11D48** su `errorSoft` **#FDECEF** è **4.12:1**, sotto
  la soglia 4.5:1 del testo normale (passa il 3:1 del non testo). **Non è una
  regressione**: con il vecchio `errorSoft` #FDEDF1 era 4.15:1, quindi il
  difetto precede il redesign e il nuovo valore del DS non lo ha introdotto.
  Manca un `errorInk`, esattamente come mancava il `successInk` prima che la
  Fase 3a lo adottasse — e `colors.css` lo dichiara già,
  `--fyp-error-ink:#BE123C`. **Non lo si è inventato qui**: chiuderlo richiede
  di classificare i chiamanti di `error` fra testo e tratto, come si è fatto
  per `success`, e non è lavoro della fase tipografica.
