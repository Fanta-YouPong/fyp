# Decisione di theming e debito del design system

**Data:** 2026-08-17
**Stato:** decisione presa, esecuzione rimandata
**Baseline misurata su:** tronco `fyp-main\fyp-main`, `main` = `1f6d521`
**Documento correlato:** [legacy-design-system-inventory.md](legacy-design-system-inventory.md)

Questo documento registra decisioni e debito. **Non è stato eseguito nulla di quanto descritto
qui:** nessun file di produzione è stato modificato.

---

## 1. Decisione: si resta su `static const`, il codemod è rimandato

**Il design prodotto in Claude Design non ha variante dark.** Non è quindi prevista alcuna
ri-tematizzazione a runtime.

Di conseguenza: **il codemod dei 673 usi di `AppColors` è RIMANDATO, non annullato.** Si resta
sui token come `static const`. `ThemeExtension` non va introdotto in questa fase.

### Motivazione

L'inventario (§6.2) ha stabilito che il dark mode non è ottenibile con un secondo `ThemeData`,
perché i widget riferiscono costanti compilate invece di leggere dal contesto. Correggere questo
significa sostituire **673 punti di accesso in 60 file**.

Quella sostituzione ha senso solo se serve a qualcosa. Senza una seconda variante di tema da
supportare, produrrebbe un diff enorme su tutta la UI, a rischio di regressioni visive, per
ottenere una capacità che nessun requisito chiede. **Il costo è certo, il beneficio no.**

Va detto con chiarezza qual è il prezzo di questa scelta: si accetta che la codebase resti
**strutturalmente incapace** di cambiare tema. Non è un rinvio a costo zero — è un rinvio il cui
costo cresce insieme al numero di riferimenti, che è già passato da 246 in 37 file (18/07) a 673
in 60 file (oggi). **Più tardi si fa, più costa.**

### Le condizioni che RIAPRONO la decisione

Perché sia una scelta e non una dimenticanza, va riaperta se si verifica una di queste:

1. **Tema scuro**, richiesto dal prodotto o atteso dagli utenti come standard di piattaforma.
2. **Leghe private con colori personalizzati.** Questa è la più probabile e la meno ovvia: il
   branch `feature/private-leagues-media-links` (in arrivo col merge #3) introduce già il
   caricamento dello stemma di lega. Il passo successivo naturale — colori di lega — richiede
   colori risolti a runtime, che `static const` non può dare.
3. **Modalità alto contrasto** per accessibilità, o adesione a un requisito WCAG che imponga
   temi alternativi.
4. Soglia pratica: se i riferimenti `AppColors` superano **~900 in ~80 file**, il codemod va
   rivalutato comunque, perché il costo di rimandarlo ancora supera quello di farlo.

### Baseline datata, da rimisurare

Misure al **2026-08-17** su `main` = `1f6d521`. Da ricontrollare quando si riapre la decisione:

| Pattern | Occorrenze | File |
|---|---:|---:|
| `AppColors.` | **673** | **60** |
| `Theme.of(context)` | 47 | 24 |
| `textTheme` | 45 | 20 |
| `colorScheme` | 16 | 5 |
| `AppSpacing.` | 139 | 29 |
| `ThemeExtension` | **0** | **0** |

Comando per rimisurare:

```bash
git grep -c "AppColors\." main -- lib | awk -F: '{s+=$NF} END {print s}'
```

---

## 2. ⚠️ Correzione da applicare a `lib/core/theme/app_theme.dart`

Il docstring attuale contiene **due affermazioni false**, e sono pericolose perché descrivono
un'architettura che il codice non ha. Chi le legge pianifica sulla base di una promessa
inesistente.

Testo attuale (righe 6–11):

```dart
/// Tema chiaro dell'app: UNICA fonte di verità per colori, tipografia e stile
/// dei componenti Material. I widget leggono da qui (Theme.of/context) e non
/// definiscono valori propri.
///
/// La dark mode futura si otterrà con un secondo ThemeData che ridefinisce
/// ColorScheme e superfici, senza toccare le schermate.
```

Perché è falso:

1. «I widget leggono da qui e non definiscono valori propri» → i widget riferiscono
   `AppColors.` **673 volte in 60 file**, contro 16 usi di `colorScheme` in 5 file. Rapporto
   42:1 a favore della costante compilata.
2. «La dark mode futura si otterrà con un secondo ThemeData … senza toccare le schermate» →
   impossibile: `AppColors` è `static const` e non risponde alla brightness. Un secondo
   `ThemeData` cambierebbe solo ciò che passa da `colorScheme`, cioè quasi nulla.

### Testo corretto proposto

```dart
/// Tema chiaro dell'app: configura i 24 sotto-temi Material (ColorScheme,
/// textTheme, e i temi di AppBar, Card, Chip, Dialog, input, bottoni,
/// navigazione, SnackBar, TabBar, BottomSheet...).
///
/// AMBITO REALE, da non confondere con l'intenzione: questo file è la fonte di
/// verità per la TIPOGRAFIA e per lo stile dei componenti Material, che le
/// schermate leggono via Theme.of(context).textTheme. NON lo è per il colore:
/// i widget riferiscono direttamente le costanti di AppColors (673 occorrenze
/// in 60 file al 2026-08-17), non ColorScheme.
///
/// Non esiste quindi una dark mode ottenibile aggiungendo un secondo ThemeData:
/// AppColors è `static const` e non può rispondere alla brightness. Servirebbe
/// prima spostare i token dentro il tema (ThemeExtension o extension su
/// BuildContext) e sostituire quei 673 riferimenti.
///
/// La scelta di NON farlo ora è deliberata e motivata in
/// docs/theming-decision.md, che elenca anche le condizioni che la riaprono.
```

**Non applicato.** Da committare separatamente, a sé stante, con:
`docs(theme): correct dark mode claim in app_theme`

---

## 3. Decisione: `PlayerRow` sopravvive, `PlayerTile` si elimina

**Vince il codice vivo.**

| Componente | Righe | Call-site in `lib/features` | File che lo importano | Ultimo sviluppo |
|---|---:|---:|---:|---|
| **`PlayerRow`** (`lib/features/team/widgets/`) | 171 | **14** | 6 | attivo (93 righe il 07/07 → 171 oggi) |
| `PlayerTile` (`lib/core/widgets/`) | 153 | **0** | 0 | fermo al 18/07 |

`PlayerTile` è codice morto: i suoi unici riferimenti nel tronco sono la propria dichiarazione e
un **commento** in `skeletons.dart`. Le schermate hanno continuato a usare `PlayerRow` perché la
cancellazione fatta sul branch legacy non è mai stata propagata sulla linea di `main`
(inventario §9.2).

### 3.1 Spostamento previsto

```
lib/features/team/widgets/player_row.dart  →  lib/core/widgets/player_row.dart
```

Motivo: **un componente usato da 6 feature non può vivere nella cartella di una.** Oggi
`lib/features/market/`, `lib/features/team/` e altre importano un widget che sta sotto
`features/team/widgets/`, il che rende `team` una dipendenza implicita di chiunque mostri una
riga giocatore.

Da sistemare nello stesso passaggio: gli import diventano relativi al core
(`../models/player_model.dart` invece di `../../../core/models/player_model.dart`), e i 4 file
che lo importano vanno aggiornati.

### 3.2 Eliminazione prevista

- `lib/core/widgets/player_tile.dart` — **solo dopo** aver portato `disabledReason` in `PlayerRow`
  (§4.1 punto 1). Quella è **l'unica** precondizione bloccante: è l'ordine che conta, prima si
  salva la funzionalità, poi si cancella il file. **Non** attende invece la tokenizzazione né lo
  spostamento nel core, che sono lavoro del redesign — vedi §4.2.
- `SkeletonPlayerTile` in `lib/core/widgets/skeletons.dart` — va **riallineato**, non
  necessariamente eliminato: vedi §5.
- `test/widgets/player_tile_test.dart` (attualmente untracked, mai committato) — si scarta:
  copre codice che stiamo eliminando. Le due derive che ha rilevato sono salvate in
  [golden-test-plan.md](golden-test-plan.md).

---

## 4. ⚠️ Verifica richiesta: confronto delle API pubbliche

Eseguita in sola lettura su `main` = `1f6d521`. **Risultato: `PlayerRow` NON è meno composabile.**
L'ipotesi che cablasse le varianti internamente è smentita.

| Parametro | `PlayerTile` | `PlayerRow` | Note |
|---|---|---|---|
| `player` | ✅ req | ✅ req | identico |
| slot widget a destra | `trailing: List<Widget>` | **`actions: List<Widget>`** | **equivalente**, nome diverso |
| `orderIndex: int?` | ✅ | ✅ | identico |
| `selected: bool` | ✅ | ✅ | identico, stesso linguaggio verde |
| `onTap: VoidCallback?` | ✅ | ✅ | identico |
| media voto | `showAverage: bool` | `showMedia: bool` | equivalente, nome diverso |
| **`disabledReason: String?`** | ✅ | ❌ **ASSENTE** | vedi §4.1 |
| **`showPrice: bool`** | ✅ | ❌ **ASSENTE** | vedi §4.1 |
| **`onLongPress: VoidCallback?`** | ❌ assente | ✅ | **PlayerRow ha in più** |

Lo slot `actions` è realmente usato: **8+ call-site** lo passano in `team_page.dart`,
`lineup_selector_page.dart` e altri. La composabilità del design system è già in uso.

### 4.1 PRECONDIZIONI ALLA PROMOZIONE — sequenza vincolante

**Questa è una sequenza, non una lista di desideri.** `PlayerTile` non si cancella e `PlayerRow`
non si sposta in `lib/core/widgets/` finché i punti 🔴 non sono fatti. È la parte buona del design
system, e sparisce insieme al file se non viene salvata prima.

---

#### 1. 🔴 `disabledReason: String?` — è una decisione di prodotto, non un parametro

**Va portato in `PlayerRow` PRIMA di cancellare `PlayerTile`.**

Non è un parametro opzionale in più: è **il meccanismo del "tap disabilitato con motivo
leggibile"**. Il docstring di `PlayerTile` lo formula come regola di prodotto — la riga appare
attenuata e **spiega** perché non è selezionabile, «mai un divieto muto».

⚠️ **Collegamento da non perdere:** questo meccanismo è **una delle opzioni ancora aperte per gli
utenti senza formazione in classifica.** Il problema di prodotto — cosa mostrare a un utente che
non ha schierato — non è chiuso, e «riga presente ma disabilitata, con il motivo scritto» è una
delle risposte possibili. Se il meccanismo sparisce insieme a `player_tile.dart`, fra due
settimane verrà riprogettato da zero **senza che nessuno sappia che esisteva già**, funzionante e
scritto.

`PlayerRow` oggi non ha nulla di equivalente: una riga non selezionabile può solo essere assente,
inerte, o disabilitata senza motivo visibile. Contratto da replicare identico:
`disabledReason != null` ⇒ riga attenuata **+** `onTap` inerte **+** motivo leggibile.

Prima di implementarlo: **verificare come i 14 call-site gestiscono oggi il caso "non
selezionabile"**. Se alcuni lo fanno a modo proprio, quella logica va accentrata qui invece di
essere duplicata una quindicesima volta.

#### 2. 🔴 Tokenizzare `PlayerRow` — **DURANTE il redesign, non prima**

**Un componente che va in `lib/core/widgets/` deve rispettare il design system.** Ma il momento in
cui farlo non è adesso, e questo **non blocca la cancellazione di `PlayerTile`**.

Stato attuale:

| | `AppSpacing.` | `AppRadius.` | numeri magici | `Colors.white` |
|---|---:|---:|---:|---:|
| `PlayerTile` (che si elimina) | 6 | 3 | 4 | 0 |
| **`PlayerRow` (che si promuove)** | **2** | **1** | **8** | **1** |

Da sostituire: `borderRadius: circular(16)`, `EdgeInsets.all(12)`, `margin: bottom: 8`,
`width: 24` per l'indice d'ordine, e `Colors.white` → `AppColors.surface`.

##### ⚠️ Perché va rimandato al redesign, e non anticipato

Parte di quei numeri **non è esprimibile con i token esistenti**: `app_tokens.dart` copre spacing,
radius, breakpoint e layout, ma **non** dimensioni di icone, avatar, indici e skeleton. Il
`width: 24` dell'indice e il raggio dell'avatar non hanno oggi un token in cui finire.

La tentazione naturale sarebbe crearli subito partendo dai valori attuali. **Non va fatto.**
Scrivere `AppIconSize.sm = 24` perché oggi il codice dice `24` **canonizza un numero magico invece
di eliminarlo**: gli si dà un nome ufficiale, lo si diffonde negli altri widget, e quando il
design nuovo dirà un valore diverso — cosa probabile — si dovrà disfare una scala già propagata.
Il risultato sarebbe peggiore del punto di partenza, perché un numero magico con un nome
autorevole è più difficile da cambiare di un numero magico anonimo.

**Le scale dimensionali mancanti vanno estratte dall'export di Claude Design, non dedotte dal
codice attuale.** Quindi questo punto si chiude **durante** il redesign, quando esistono i valori
veri da cui derivarle.

Conseguenza sull'ordine: la tokenizzazione **esce dalla catena di sblocco**. `PlayerRow` verrà
spostato e riverniciato nel redesign; `PlayerTile` può essere cancellato molto prima.

#### 3. 🟡 `showPrice: bool` — serve al Mercato

`PlayerRow` costruisce il sottotitolo con categoria e sesso, ma non ha lo slot per il prezzo in
crediti. `PlayerTile` sì. Senza questo, il Mercato non può usare il componente promosso per
mostrare il prezzo, che è l'informazione centrale di quella schermata.

#### 4. 🟡 `_MediaChip` privato → `VoteBadge`

`_MediaChip`, privato dentro `player_row.dart`, reimplementa `VoteBadge`: stessa `scoreColor()`,
stesso `'S.V.'` per `null`. Quando `PlayerRow` va nel core, deve comporre `VoteBadge` invece di
duplicarlo.

Nota utile: **questo dà a `VoteBadge` il suo primo call-site reale**, e conferma la scelta di
`VoteBadge` come primo golden in [golden-test-plan.md](golden-test-plan.md) §2 — oggi è coperto
per la deriva dimostrata della label, dopo questo punto lo sarà anche perché effettivamente usato.

---

#### 5. 🟢 Il docstring dell'unificazione

Il commento di `PlayerTile` («Riga giocatore UNIFICATA per squadra, formazione, mercato e
classifica») descrive l'intento giusto e va trasferito su `PlayerRow`, aggiornato al fatto che
l'unificazione avviene ora là. Costa nulla e spiega al prossimo lettore perché quel componente
sta nel core.

### 4.2 Ordine di sblocco — le due 🔴 NON sono simultanee

Le due condizioni rosse hanno **natura diversa** e quindi **tempi diversi**. Confonderle
bloccherebbe la cancellazione di `PlayerTile` per settimane senza motivo.

| | Natura | Quando | Blocca la cancellazione di `PlayerTile`? |
|---|---|---|---|
| 1. `disabledReason` | **funzionalità** — indipendente da qualunque valore visivo | **subito** | ✅ **SÌ** |
| 2. tokenizzazione | **valori** — dipende da una scala che non esiste ancora | **durante il redesign** | ❌ **NO** |

`disabledReason` è codice che si porta e basta: nessun colore, nessuna dimensione, nessuna
dipendenza dal design nuovo. La tokenizzazione dipende invece da valori che oggi non abbiamo, e
anticiparla significherebbe canonizzare i numeri magici attuali (vedi punto 2).

```
ADESSO
  1. disabledReason ──> 7. eliminare PlayerTile   ← sbloccato subito
                        (+ scartare il suo test)

QUANDO SERVE, indipendente
  3. showPrice                  ← al primo bisogno del Mercato
  4. _MediaChip -> VoteBadge    ← pulizia, quando si tocca player_row

DURANTE IL REDESIGN
  export Claude Design ──> 5b. scala dimensionale nuova (§7)
                                      │
                                      └──> 2. tokenizzare PlayerRow ──> spostare in lib/core/widgets/
```

**Il solo bloccante assoluto è il punto 1.** Portato `disabledReason`, `PlayerTile` è codice morto
senza funzionalità residua e si può cancellare, senza attendere né la scala dimensionale né lo
spostamento nel core. Lo spostamento e la verniciatura di `PlayerRow` sono lavoro del redesign.

---

## 5. Difetto separato: `SkeletonPlayerTile` è disallineato

**Da non confondere con il bug di caricamento infinito del mercato. Sono due cose distinte.**

`SkeletonPlayerTile` (in `lib/core/widgets/skeletons.dart`) dichiara nel proprio commento di
avere «stessa struttura di PlayerTile». Ma le liste renderizzano `PlayerRow`, non `PlayerTile`.
Quindi **durante i caricamenti il placeholder mostra un layout diverso dal contenuto che
arriverà**: al termine del caricamento la riga "salta" cambiando forma.

Visibile soprattutto nel **Mercato**, dove le liste sono lunghe e il caricamento più lungo.

Ulteriore aggravante: `SkeletonPlayerTile` cabla dimensioni in pixel non tokenizzate
(40, 140, 14, 90, 11), quindi non seguirà `PlayerRow` nemmeno se `PlayerRow` viene tokenizzato.

**Correzione prevista:** riallineare lo skeleton alla struttura di `PlayerRow` (dopo lo
spostamento di §3.1) e tokenizzarne le dimensioni insieme a quelle di §6.

**Relazione col bug del mercato: nessuna.** Il caricamento infinito ha una causa diversa e già
diagnosticata — assenza di timeout su tre letture Firestore, vedi
[consolidation-report.md](consolidation-report.md) §7. Lo skeleton disallineato è un difetto
estetico che si nota *mentre* il caricamento avviene; non lo causa e non lo prolunga. Le due cose
non vanno mescolate né corrette nello stesso intervento.

---

## 6. Duplicazioni da consolidare

| # | Duplicazione | Direzione proposta |
|---|---|---|
| 1 | `read_only_banner.dart`, `regole_disallineate_banner.dart`, `sessione_scaduta_banner.dart` | → `StatusBanner(kind:)`. Esiste già il banner generico parametrico: i tre specifici sono precedenti o paralleli. |
| 2 | ~~`score_colors.dart` accanto ad `AppColors`~~ | ⚠️ **RITIRATA — vedi §6.1.** Non è una duplicazione. |
| 3 | `StatusBanner.kind` (`StatusKind`) e `SnackKind` | Un solo enum di variante semantica. Oggi due enum descrivono lo stesso concetto (success/error/info) per due canali diversi. |
| 4 | `PlayerRow` / `PlayerTile` | **Deciso: sopravvive `PlayerRow`.** Vedi §3 e §4. |
| 5 | **`_MediaChip` (privato in `player_row.dart`) e `VoteBadge`** | **Nuova, trovata durante la verifica §4.** Entrambi rendono la media voto, entrambi usano `scoreColor()`, entrambi mostrano `'S.V.'` per `null`. `_MediaChip` è una reimplementazione privata di `VoteBadge`. Quando `PlayerRow` va nel core, deve usare `VoteBadge`. |

Nota sulla #4: non è una "pulizia di un duplicato ritornato". L'inventario §9.2 ha accertato che
`player_row.dart` non è mai stato rimosso su questa linea: il 18 luglio due branch paralleli
decisero in modo opposto e vinse quello che teneva `PlayerRow`. **È una scelta architetturale
mai completata, non una regressione.**

### 6.1 ⚠️ Ritiro della duplicazione #2: `score_colors.dart` non è un duplicato

L'inventario (§3.2) la segnalava come «un secondo sistema di colore accanto ad `AppColors`, da
unificare». **Quella lettura era sbagliata e va ritirata**, perché contraddice una decisione già
presa e documentata in `CLAUDE.md`, che elenca `scoreColor()` fra le **fonti di verità** con
l'istruzione esplicita di **non toccarla durante i lavori grafici**:

> Scala colori punteggi: `scoreColor()` in `lib/core/theme/score_colors.dart` — UNICA mappatura
> voto→colore (null=SV grigio, ≤4 rosso, 4–6 arancio, 6–8 giallo, 8–10 verde, ≥10 verde scuro).

La distinzione che mi era sfuggita è corretta e va rispettata: `AppColors` contiene **token di
ruolo** (a cosa serve un colore: superficie, bordo, testo), mentre `scoreColor()` è una
**mappatura di dominio** (quale colore esprime un voto secondo le regole di gioco). Sono due
livelli diversi, non due implementazioni della stessa cosa. Ed è coerente: i token
`voteRed`/`voteOrange`/`voteYellow`/`voteGreen`/`voteDarkGreen`/`voteGrey` **esistono già in
`AppColors`** e sono ciò che `scoreColor()` restituisce. La funzione legge già dai token.

**Nessun intervento su `score_colors.dart`.** Resta invece valida la #5: `_MediaChip` reimplementa
`VoteBadge`, e sono entrambi *consumatori* di `scoreColor()` — è lì la duplicazione, non nella
scala colori.

### 6.2 Precisazione sui 673 usi: quasi nessuno è un alias legacy

`app_colors.dart` dichiara in fondo una sezione di **alias legacy (palette Tailwind)** che
`CLAUDE.md` indica come da migrare verso i token semantici. Misurato:

| Alias legacy | Usi | File |
|---|---:|---:|
| `AppColors.electricBlue` | 2 | 2 |
| `AppColors.rubberRed` | 1 | 1 |
| `AppColors.metallicGold` | 2 | 1 |
| **Totale** | **5** | **4** |

**5 usi su 673.** La migrazione degli alias legacy è quindi un lavoro quasi finito e sostanzialmente
indipendente da questa decisione. Il commento nel codice stima «~25 file senza revisione»: per
questi tre alias non è più vero, e la stima va aggiornata quando si tocca quel file.

La conseguenza importante: **i 673 riferimenti non sono debito legacy, sono l'uso normale e
corrente dei token semantici.** Non si riducono migrando gli alias. È esattamente ciò che rende
il codemod di §1 costoso, e ciò che rende sensato rimandarlo finché non serve.

---

## 7. Tokenizzazione mancante in `app_tokens.dart`

`app_tokens.dart` copre spacing, radius, breakpoint e vincoli di layout. **Non copre:**

| Categoria | Dove è cablata oggi | Esempi |
|---|---|---|
| Dimensioni avatar | `player_avatar_circle.dart`, `player_row.dart` | `radius = 20` come default di parametro, `width: 24` per l'indice |
| Dimensioni icone | `metric_card.dart`, `status_banner.dart`, e altri | `size: 22` ricorrente |
| Dimensioni skeleton | `skeletons.dart` | `40`, `140`, `14`, `90`, `11` |

Proposta: aggiungere a `app_tokens.dart` scale semantiche per icone, avatar e skeleton, come
`abstract final class` con `static const` per coerenza con le quattro classi esistenti.

⚠️ **I valori NON vanno dedotti dal codice attuale.** Vedi §4.1 punto 2: scrivere
`AppIconSize.sm = 24` perché oggi il codice dice `24` canonizza un numero magico invece di
eliminarlo. Le scale si estraggono dall'export di Claude Design.

### 7.1 Nota per la Fase 5 del piano di design: l'estrazione token si divide in due

Quando si arriverà alla Fase 5, va tenuto presente che **non è un lavoro omogeneo**. Sono due
attività con difficoltà molto diverse, e trattarle come una sola porta a sottostimare la seconda.

#### 5a — Diff dei token esistenti

Riguarda **colore, spacing, radius, tipografia**: categorie che in `app_tokens.dart` e
`app_colors.dart` **esistono già**, con nomi semantici, struttura e consumatori.

Il lavoro è un **confronto**: per ogni token esistente, il valore dell'export coincide, differisce,
o non è previsto? L'esito è un diff di valori dentro una struttura stabile. Rischio contenuto,
perché i punti di consumo non cambiano: cambia ciò che i token contengono, non chi li usa né come
si chiamano. È anche misurabile in anticipo — la baseline di §1 dice quanti sono e dove stanno.

#### 5b — Estrazione di una scala NUOVA che oggi non esiste

Riguarda le **dimensioni**: icone, avatar, indici d'ordine, skeleton. Vedi la tabella qui sopra.

**Questa è la parte che oggi non ha nulla su cui appoggiarsi.** Non c'è una classe da aggiornare,
non ci sono nomi semantici da confrontare, non c'è una struttura in cui inserire i valori.

Differenze pratiche rispetto a 5a:

| | 5a — token esistenti | 5b — scala nuova |
|---|---|---|
| Struttura di partenza | ✅ esiste | ❌ da creare |
| Nomi semantici | ✅ già decisi | ❌ da decidere |
| Consumatori noti | ✅ misurati (§1) | 🟡 sweep parziale, vedi sotto |
| Esito | diff di valori | **estrazione incrementale**, non progettazione a priori |

#### Come si fa 5b — quattro punti, in ordine

**1. Lo sweep è parzialmente meccanico.** I letterali dimensionali stanno in posizioni sintattiche
riconoscibili — `size:`, `radius:`, `width:`, `height:` seguiti da un letterale numerico — quindi
la maggior parte della baseline si ottiene con un comando:

```bash
git grep -nE '(size|radius|width|height):[[:space:]]*[0-9]+(\.[0-9]+)?' \
  -- 'lib/core/widgets/' ':(glob)lib/features/**/widgets/**'
```

> Comando **scritto ma non eseguito** al 2026-08-17: il suo output non è verificato. Non intercetta
> i valori passati come default di parametro (`this.radius = 20`) né quelli dentro
> `EdgeInsets`/`BorderRadius`; per quelli servono pattern aggiuntivi. Resta il modo più economico
> di partire.

**2. Il censimento completo NON è un prerequisito, ed è controproducente.** Censire tutto
significherebbe inventariare widget che il redesign non toccherà e valori destinati comunque a
essere sostituiti: lavoro che invecchia prima di essere usato.

**3. La scala non si progetta, si ESTRAE.** Questo è il punto che rovescia l'impostazione: non si
decide a tavolino quante taglie servono e come si chiamano. Il primo widget riverniciato che ha
bisogno di una dimensione d'icona **crea `AppIconSize` con il valore preso dall'export di Claude
Design**; i widget successivi riusano una taglia esistente o ne aggiungono una nuova quando
l'export lo richiede.

Il vantaggio è strutturale: **a fine redesign la scala è completa per costruzione, e ogni voce ha
almeno un consumatore reale.** Che è precisamente ciò che manca oggi — `app_tokens.dart` non ha
scale dimensionali, e se le si inventasse in anticipo si otterrebbero voci senza consumatori,
scelte su valori vecchi.

**4. Lo sweep grep serve come RETE DI SICUREZZA a fine redesign, non come punto di partenza.**
Rilanciato a migrazione conclusa, elenca i letterali **sopravvissuti**: ciò che non è passato per la
scala. Ogni riga residua è o un widget dimenticato, o un valore che merita un token, o
un'eccezione da documentare. È in quel momento che il comando dà il suo valore, perché il
confronto è con una scala che a quel punto esiste.

Riassunto dell'inversione rispetto alla prima stesura di questa sezione: **non censimento →
progettazione → migrazione, ma migrazione → estrazione incrementale → sweep di verifica.**

Nota di stile, minore ma da sanare mentre si tocca quei file: `AppColors` usa `class` +
costruttore privato `AppColors._()` mentre i token usano `abstract final class`; e
`buildAppTheme()` è una funzione top-level mentre tutto il resto è classe. Due incoerenze
gratuite.

---

## 8. Ordine di esecuzione proposto

Nessuno di questi passi è stato eseguito. Diviso in due blocchi, perché §4.2 ha stabilito che la
tokenizzazione non è un prerequisito della cancellazione.

### Blocco A — indipendente dal redesign, si può fare adesso

| # | Passo | Rischio |
|---|---|---|
| A1 | Applicare la correzione del docstring di §2 (solo commenti) | 🟢 nullo |
| A2 | Verificare come i 14 call-site gestiscono il "non selezionabile" (§4.1 punto 1) | 🟢 nullo, sola lettura |
| A3 | Portare **`disabledReason`** in `PlayerRow` con lo stesso contratto | 🟡 medio, tocca 1 widget vivo con 14 call-site |
| A4 | **Eliminare `player_tile.dart`** e scartare il suo test untracked | 🟢 basso, è codice morto senza funzionalità residua |
| A5 | `showPrice` in `PlayerRow`, al primo bisogno del Mercato | 🟢 basso, additivo |
| A6 | `_MediaChip` → `VoteBadge` | 🟢 basso, dà a `VoteBadge` il primo call-site reale |

**A4 dipende solo da A3.** Non attende né la scala dimensionale né lo spostamento nel core.

### Blocco B — durante il redesign, dipende dall'export di Claude Design

| # | Passo | Rischio |
|---|---|---|
| B1 | Sweep grep iniziale come baseline indicativa (§7.1 punto 1) | 🟢 nullo, un comando |
| B2 | Riverniciare i widget uno a uno, **estraendo** le taglie dall'export man mano che servono (§7.1 punto 3) | 🟡 medio, è il redesign stesso |
| B3 | Tokenizzare `PlayerRow`: 8 numeri magici + `Colors.white`, usando le taglie estratte | 🟡 medio, cambi visivi attesi |
| B4 | Spostare `player_row.dart` in `lib/core/widgets/`, aggiornare i 4 import | 🟢 basso, meccanico |
| B5 | Riallineare `SkeletonPlayerTile` a `PlayerRow` (§5) | 🟢 basso |
| B6 | Golden di `PlayerRow`, sul componente spostato e riverniciato | 🟢 basso |
| B7 | **Rilanciare lo sweep** come rete di sicurezza: i letterali residui sono dimenticanze o eccezioni da documentare (§7.1 punto 4) | 🟢 nullo, sola lettura |
| B8 | Consolidare le duplicazioni #1 e #3 di §6 (banner, enum di variante) | 🟡 medio, tocca più feature |

Non c'è un passo "progettare la scala": **B2 la costruisce per accumulo**, e B7 verifica che non
sia rimasto fuori nulla.

La #2 di §6 **non è in nessuno dei due blocchi**: ritirata in §6.1, `score_colors.dart` non va
toccata.

Il codemod dei 673 `AppColors` **non è in nessuno dei due blocchi**: è rimandato per la decisione
di §1, e non rientra col redesign perché il design non ha variante dark.
