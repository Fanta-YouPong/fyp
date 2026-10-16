# Google Play — scheda, schede personalizzate, esperimenti

App: `com.mav.fyp` (prod). Il flavor `com.mav.fyp.beta` non ha scheda
pubblica da ottimizzare.

## 1 · Audit della scheda attuale

| Campo | Attuale | Note |
|---|---|---|
| Titolo | **non accessibile da qui** | |
| Descrizione breve | non accessibile | |
| Descrizione completa | non accessibile | |
| Icona 512×512 | non accessibile | deve coincidere con l'icona del binario |
| Feature graphic | non accessibile | nuova proposta pronta |
| Screenshot | non accessibili | |
| Categoria | non accessibile | consigliata **Sport** |
| Valutazioni e recensioni | non accessibili | |

Su Play ogni campo si cambia **in qualsiasi momento**, con revisione, senza
nuova versione.

## 2 · Scheda principale (candidata, non pubblicata)

File in `listing/google-play/`, verificati da `check_listing.py`.

| Campo | Testo | Lunghezza |
|---|---|---|
| Titolo | `FantaYouPong: Tennistavolo` | 26/30 |
| Descrizione breve | `Il fantasy del tennistavolo: rosa, formazione, voti veri e leghe con gli amici` | 78/80 |
| Descrizione completa | `full_description.txt` | 1818/4000 |
| Feature graphic | `assets/google-play/feature-graphic.png` | 1024×500 PNG RGB |
| Screenshot | stessa sequenza di APP_STORE.md §3, `assets/screenshots/play/` | 1080×1920 |
| Note di rilascio | `docs/release/2.1.2-bozza.md` §3 | 433/500 |

Su Play la descrizione completa è indicizzata: rispetto a quella Apple ha un
paragrafo in più che nomina per esteso il contesto (Serie A, campionati a
squadre, tornei nazionali). Policy Play rispettate: nessuna parola ripetuta
a elenco, nessuna classifica dichiarata («n. 1», «migliore»), nessun
riferimento a promozioni di prezzo, emoji assenti dal titolo.

## 3 · Schede personalizzate (custom store listings)

Play permette schede diverse per **Paese** o raggiungibili da **URL
dedicato** (parametro `listing`). Il Paese non serve (pubblico solo
italiano); servono le schede per URL, specchio delle CPP Apple:

| Scheda | Titolo | Descrizione breve | Uso |
|---|---|---|---|
| `cpp-leghe` | FantaYouPong: Tennistavolo | Leghe private con gli amici: inviti con un link e sfide a ogni giornata | link di invito condivisi fuori app |
| `cpp-societa` | FantaYouPong: Tennistavolo | Una lega privata per la tua società di tennistavolo, con scontri diretti | QR e email alle società |
| `cpp-agonisti` | FantaYouPong: Tennistavolo | Il fantasy con gli atleti che affronti: rosa, formazione e voti veri | social delle società |

Stessa priorità di Apple: Leghe, poi Società; Agonisti solo con un canale
misurabile.

## 4 · Esperimenti sulla scheda (store listing experiments)

Vincoli Play: si testa la scheda principale (grafiche e/o testi) o una
scheda personalizzata; fino a 3 varianti; si sceglie la quota di traffico e
la metrica (consigliata **acquisizioni trattenute**, cioè chi installa e
tiene l'app almeno un giorno, più vicina alla registrazione delle
installazioni grezze). Piano in [EXPERIMENTS.md](EXPERIMENTS.md).

## 5 · Promotional Content (LiveOps)

Le offerte e gli eventi in evidenza su Play sono disponibili solo alle app
che Google ritiene idonee; l'idoneità si vede in **Play Console › Grow ›
Promotional content**. **Non verificabile da qui** (TASKS.md §3).

Se è disponibile, i candidati sono gli stessi eventi E2 ed E3 di
APP_STORE.md §4 (tipo *Event*, con le stesse condizioni sul tipo `torneo`),
con le immagini 1920×1080 già pronte. Nessuna *Offer*: un'offerta
riguarderebbe un prezzo, ed è esclusa.

## 6 · Scheda doppia `com.youpong.fantayoupong` — da chiarire per prima

Una ricerca web del 16/10/2026 indicizza una scheda Play con package
`com.youpong.fantayoupong`, diverso dall'app attuale `com.mav.fyp`. Non è
stato possibile aprirla.

| Se è… | Effetto | Proposta (da approvare) |
|---|---|---|
| la vecchia app Adalo, ancora pubblicata | due schede «FantaYouPong» si dividono ricerche e recensioni; chi installa la vecchia non trova il gioco attuale | aggiornarne la descrizione con il rimando alla nuova app, poi **annullarne la pubblicazione** (reversibile, a differenza dell'eliminazione) |
| la vecchia app, già ritirata | nessuno: è solo una pagina in cache | niente |
| un'app di terzi | possibile problema di marchio | valutazione del titolare |

Su Play, a differenza di Apple, un'app non si aggiorna da un package
all'altro: gli utenti della vecchia scheda vanno spostati con un avviso.

## 7 · Misura

Play Console › Statistiche › **Acquisizione dalla scheda dello store**:
visitatori, acquirenti (installazioni dalla scheda), tasso di conversione,
divisi per fonte (ricerca, esplorazione, URL esterni). Le schede
personalizzate hanno numeri separati: è il modo di misurare i canali Leghe e
Società. Cruscotto in [METRICS.md](METRICS.md).
