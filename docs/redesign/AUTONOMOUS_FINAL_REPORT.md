# Redesign autonomo — rapporto finale

> Sessione autonoma di redesign visivo dell'app giocatori FantaYouPong.
> Stato per schermata, evidenze, scostamenti e ciò che resta.

| | |
|---|---|
| Repo | `Fanta-YouPong/fyp` |
| Branch | `redesign/autonomous-full-redesign` |
| Base | `17173f2` |
| Commit | 6, nessun merge, nessun force push |
| Diff | 76 file, +6.878 / −4.215 |
| Device | OnePlus Nord AC2003 · Android 12 (API 31) |
| Flavor | `beta` · `--dart-define=FYP_ENV=beta` · `com.mav.fyp.beta` |
| Progetto Firebase | `fanta-youpong-beta` (letto da logcat a ogni avvio) |

---

## 1 · Che cosa è stato fatto, in una riga

L'app non è stata **riverniciata**: è stata **ricomposta**. Su ogni schermata è
cambiato *che cosa sta dove* — chi occupa la superficie di comando, dove sta il
totale, come si dice un divieto, cosa si legge per primo — e non solo di che
colore è.

---

## 2 · Fonti e autorità

L'ordine applicato, dal più forte:

1. **Regolamento di gioco** — `fyp_rules.dart`, `score_colors.dart`,
   `schieramento_window.dart`. Nessuna soglia, nessuna quota, nessuna finestra
   è stata toccata.
2. **Accessibilità e piattaforma** — target 48dp, contrasto AA, nessuno
   `scaleX`, nessun ritaglio finto, nessun testo rimpicciolito per farlo
   entrare.
3. **`design/current/`** — token e metriche di componente congelati, con i loro
   SHA-256. **Non modificato**, come da vincolo.
4. **Claude Design approvato, in SOLA LETTURA** — progetto
   `7b0ce218-afb1-4a91-a582-256644559b7a`. È la fonte della **composizione**
   delle schermate, che `design/current/` non contiene: `ui_kits/app/*.jsx` e
   `components/**`, letti via `DesignSync`. **Mai scritto.**
5. `docs/design-deviations.md`.
6. Codice Flutter reale.

`design/screenshots/*.png` **non** è stato usato come autorità geometrica né
tipografica: quei render sono stati prodotti senza Manrope e Archivo, con testo
sovrapposto e troncato, e il loro stesso README lo dichiara.

### Perché il kit e non gli screenshot

`design/current/` congela i token, non le schermate. Senza il kit, «ridisegnare
la composizione» sarebbe stato indovinare. Il kit dice, per ogni schermata,
quale blocco sta in cima, chi prende la superficie navy, cosa entra nella barra
in fondo — ed è esattamente ciò che è stato implementato.

---

## 3 · Stato per schermata

| # | Schermata | Stato | Verifica su device |
|---|---|---|---|
| 1 | Home / Oggi | **DONE** | sì, con un refinement |
| 2 | Squadra · Formazione / Rosa | **DONE** | sì, con un refinement |
| 3 | Mercato · composizione, listino, «Scegli» | **DONE** | sì (fixture F-02) |
| 4 | Classifica + Migliori giocatori | **DONE** | sì |
| 5 | Profilo | **DONE** | sì, con un refinement |
| 6 | Pagella / voto breakdown | **DONE** | sì |
| 7 | Ultima giornata | **DONE** | sì (verdetto + pagella storica) |
| 8 | Leghe private | **DONE** | **no** — vedi D-05 |
| 9 | Notifiche | **DONE** | sì |
| 10 | Navigation shell | **DONE** | sì |
| 11 | Dialog / bottom sheet / snackbar | **DONE** | parziale |
| 12 | Accesso, registrazione, password, calendario, onboarding | **DONE** | parziale |

Il dettaglio per schermata — che cosa c'era prima, che cosa c'è ora e perché —
è in [`AUTONOMOUS_PROGRESS.md`](AUTONOMOUS_PROGRESS.md).

---

## 4 · I cambiamenti che si vedono

**La superficie di comando cambia inquilino.** Sulla Home il navy era occupato
dal countdown della *prossima* giornata: l'unica delle due cose che si può
comunque vedere altrove. Il design lo assegna al **verdetto** — «Giornata 3
calcolata · HAI FATTO · 57 · Vedi il verdetto» — e la prossima giornata scende
ad avviso contestuale. `HomeCommandArea` rende esplicita nel codice la regola
«un solo blocco navy per schermata».

**La formazione si guarda come una formazione.** Erano sedici righe a piena
larghezza con undici titolari indistinti: per sapere se il blocco alto fosse
completo bisognava contarli. Ora è una griglia divisa nei due blocchi del
regolamento, con la quota di ciascuno scritta, e la panchina è una catena di
subentro con gli slot liberi tratteggiati.

**Il Mercato dice quanto manca, non a che pagina sei.** La barra di
avanzamento misurava la *pagina*; ora l'anello misura la **rosa**, la cifra i
crediti, e la riga sotto lega le due cose: «316 spesi su 350 · servono almeno
26 CR per gli slot mancanti».

**Nessun divieto muto.** Le righe non selezionabili erano `Opacity(0.4)` più
un'icona — un rifiuto senza spiegazione, con il nome reso illeggibile insieme
al resto. Ora dicono il motivo con i numeri: «Blocco alto già completo · 5 su
5», «Ti mancano 4 CR per prenderlo».

**A finestra chiusa la pagina Squadra parla.** Non mostrava nulla: né il motivo
né il termine. `LineupLockBadge` esisteva esattamente per quello e **non era
montato da nessuna parte**.

**I numeri si scrivono all'italiana, ovunque.** `7.5` col punto convive male
accanto a una pastiglia che scrive `13,0`. Ora la virgola è dappertutto:
medie, punteggi, totali, delta.

---

## 5 · Difetti trovati e corretti fuori dal perimetro grafico

| Difetto | Categoria | Come è emerso |
|---|---|---|
| L'`InkWell` della riga atleta, montato come overlay **sopra** il contenuto, intercettava i tocchi dei bottoni in coda: nel Mercato il «Rimuovi dal roster» **aveva smesso di funzionare** | 2 COMPORTAMENTO · P0 | test del Mercato, non lo schermo |
| Il dorso di categoria come colonna di una `Row(stretch)` dava vincoli di altezza **infiniti** dentro una lista | 1 DESIGN · P0 | test della rosa |
| `LineupLockBadge` mai montato ⇒ nessuna spiegazione a finestra chiusa | 1 DESIGN · P1 | audit |
| `team_summary_page.dart` (352 righe) senza alcun chiamante | — | audit |

Il primo è il più significativo: **l'ho introdotto io** ricomponendo la riga, e
sullo schermo non si vedeva nulla di strano. L'ha trovato la suite. C'è ora un
test di regressione dedicato.

---

## 6 · Scostamenti dichiarati

Nessuno è stato risolto in silenzio.

**Estrapolazioni** (il design non copre il caso):

- **Home senza verdetto.** Il design mostra *sempre* un verdetto. Senza alcun
  punteggio calcolato la superficie di comando resta alla prossima giornata,
  invece di lasciare la Home senza comando proprio all'inizio della stagione.
- **Profilo, due metriche invece di tre.** Il design ne mostra tre (posizione,
  miglior giornata, media). Compaiono le due che i dati **già caricati**
  permettono di scrivere: la terza richiederebbe di interrogare la classifica
  dal Profilo, cioè una modifica di comportamento.
- **Delta di posizione assente.** Il design affianca alla posizione una
  pastiglia `▲4 POSIZIONI` e la riga `128 → 124`. La posizione precedente non
  è nel modello: la pastiglia **non compare**, invece di mostrare uno zero —
  che significherebbe «invariato».

**Accessibilità sopra il design** (nuovo, da aggiungere a
`docs/design-deviations.md` §B):

> Il design tronca il nome dell'atleta con l'ellissi su una riga sola. Sopra il
> **130% di scala del testo** l'ellissi *cancella* il nome, e perdere contenuto
> quando si ingrandisce il testo è ciò che l'accessibilità vieta: la riga
> concede una seconda riga. Nella griglia della formazione il nome sta su due
> righe sempre, perché «STOYANOV NIAGOL IVAN» su una riga sola diventa
> «STOYANO…», cioè sparisce il cognome.

**Decisioni di prodotto lasciate aperte** (non prese qui):

- la scheda **Pagelle** come terza voce della pagina Squadra — la navigazione
  per giornata era stata **rimossa di proposito** (`team_page.dart:227-231`);
- la vista segmentata **Utenti / Atleti** della Classifica — nell'app sono due
  rotte separate, una dentro la shell e una fuori;
- `LastMatchdayPage`, non raggiungibile **già sul commit di base**, unica a
  offrire lo storico delle giornate: riverniciata, non cancellata.

---

## 7 · Fixture beta — aperte, usate, restaurate

Il vincolo era: snapshot → mutazione minima → review → restore → **verifica**.
Entrambe sono chiuse. **F-01 è stata aperta due volte** — una per la Home, una
per le schermate che dipendono dal calendario (Squadra, Mercato) — e restaurata
dopo ciascuna; F-02 è stata aperta e chiusa nel giro della sola review del
Mercato.

Stato finale, riletto anche dal `status` del tool ufficiale delle fixture:

```
market: effective=false flag=false chiusura=2026-08-15T21:59:00.000Z
target: state=missing deadline=missing
history: state=missing
```

cioè **esattamente lo stato precedente alla sessione**.

### F-01 · una fantagiornata, per vedere la card della prossima giornata

`fanta-youpong-beta` non aveva alcuna `fantagiornate`: la card mostrava lo
stato vuoto «Calendario in arrivo» e la sua forma reale non era verificabile.

- documento `fantagiornate/redesign-review-2026-08-23` — **id nuovo**, nessun
  documento esistente toccato;
- scrittura **create-only** con precondizione Firestore `exists: false`: non
  poteva sovrascrivere nulla;
- restore: cancellazione dallo snapshot + rilettura. Esito, entrambe le volte:
  `removed: 1`, `exists = false`. **Verificato.**

### F-02 · mercato aperto, per vedere la composizione rosa

A mercato chiuso la pagina Mercato mostra **solo** il listino: testata col
budget, quote di categoria, slot liberi e barra di conferma — l'intera
ricomposizione — non erano raggiungibili.

- documento `config/market`, **esistente e condiviso**;
- snapshot di tutti e cinque i campi **grezzi (wire)** prima della scrittura;
- mutati **due** campi (`isMercatoAperto`, `chiusuraAt`): con la sola bandiera
  la schermata sarebbe rimasta quella di prima, perché il mercato è aperto solo
  se il flag è vero **e** la scadenza non è passata;
- scrittura passando dai campi wire e non dai valori decodificati: un
  `timestampValue` riscritto come stringa sarebbe una corruzione silenziosa del
  tipo;
- restore: riscrittura dei campi originali + rilettura **campo per campo**.
  Esito: `restored: 1`, `isMercatoAperto = false`,
  `chiusuraAt = 2026-08-15T21:59:00.000Z`. **Identico allo snapshot.**

**Il comando `scenario` del tool ufficiale non è stato usato**: riscriverebbe
anche `config/market`, il cui backup su disco è più vecchio dello stato
attuale, e il suo `restore` riporterebbe indietro un valore che non è di questa
sessione.

**Nessuna scrittura sul progetto di produzione.** L'adapter usato rifiuta per
costruzione ogni progetto diverso da `fanta-youpong-beta`.

Durante la review del Mercato è stato aperto e poi **annullato** l'editor della
rosa reale (`Annulla modifiche`): nessuna scrittura è partita — il salvataggio
richiede un tocco esplicito su «Salva bozza» o «Conferma».

---

## 8 · Gate finale

| Controllo | Esito |
|---|---|
| `flutter analyze` | **No issues found** |
| `flutter test --exclude-tags golden` | **868 verdi** |
| golden esistenti, **senza** `--update-goldens` | **7 verdi** |
| `git diff --check` | pulito |
| Debito `AppColors` fuori da `lib/core/theme/` | **592** (baseline 637) |
| `git status` | pulito sui percorsi toccati |

### Il debito è sceso, non salito

Il vincolo di `CLAUDE.md` era: **637 non deve salire senza decisione
esplicita**. È **sceso a 592**, −45, perché ogni schermata ricomposta prende i
colori da `Theme.of(context)` e dai componenti condivisi invece che dai token
diretti. Dentro `lib/core/theme/` sale da 89 a 92: sono i token nuovi
(`errorInk`, `warningInk`, `infoInk`, `infoBorder`, `ringTrack`, `ownedSoft`,
`ownedBorder`, `successBright`, gli inchiostri di categoria), e quello è il
posto dove i colori vanno riferiti.

### I golden non sono stati aggiornati

Sono verdi **senza** rigenerazione. È la prova che la **scala voti non si è
mossa**: `VoteBadge`, `scoreColor()` e le soglie del regolamento sono
esattamente dov'erano.

---

## 9 · Componenti condivisi nati o riscritti

Nuovi in `lib/core/widgets/`: `CommandSurface` + `CommandLabel`, `DeltaChip`,
`PageHeader`, `NavRowCard`, `PlayerRowCard`, `RankRow`, `CategoryBadge`,
`SlotTile`, `BudgetRing`, `AppSegmented`, `DashedBorder`, `SettingsGroup` +
`SettingsRow`, `GlobalStrip`.

Riscritti sulla geometria del design: `StatusBanner`, `MetricCard`,
`SectionHeader`, `PlayerAvatarCircle`.

`GlobalStrip` merita una nota: il design system **dichiara di non coprire** il
pattern della striscia globale, e dice che il suo `Banner` non è quello. Il
componente non ne inventa uno nuovo — raccoglie le tre strisce che c'erano già,
ognuna col proprio esadecimale scritto a mano, in una forma sola agganciata ai
token.

---

## 10 · Che cosa resta

**Bloccante per una verifica completa:**

- **D-05** — `users/{uid}/leagues` risponde `PERMISSION_DENIED` sul progetto
  beta. La lista delle Leghe mostra lo stato d'errore e il suo contenuto non è
  verificabile fisicamente. Le regole vivono in **gestfyp**, fuori da questa
  repo: non toccate.

**Non verificati fisicamente** (verificati da test e revisione del codice):

- il **selettore titolari** a schermo intero, non raggiungibile con una
  formazione già completa;
- registrazione, recupero password, onboarding, manutenzione, account bloccato:
  richiedono stati d'account che questa sessione non poteva produrre senza
  uscire dall'account in uso.

**Decisioni di prodotto** — le tre del §6.

**Da registrare in `docs/design-deviations.md`** — l'override di accessibilità
del §6, che oggi è documentato qui e nei commenti del codice ma non ancora in
quel file.

---

## 11 · Come rileggere questo lavoro

- `docs/redesign/AUTONOMOUS_PROGRESS.md` — stato per schermata, tabelle
  prima/dopo, difetti rinviati, fixture.
- I **messaggi di commit** — sei, ognuno spiega *perché* una composizione è
  cambiata, non solo cosa.
- I **commenti nel codice** — ogni scelta non ovvia porta il motivo accanto,
  soprattutto dove il codice precedente aveva un motivo diverso.
