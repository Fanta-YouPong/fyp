# App Store — audit, testi, screenshot, eventi, pagine, esperimenti

Scheda: **FantaYouPong**, bundle `com.fantayoupong.ios`, Apple ID `6751298249`.
App solo iPhone (`TARGETED_DEVICE_FAMILY = 1`): screenshot iPad non richiesti.
Nessuna icona alternativa nel binario.

## 1 · Audit della scheda attuale

| Campo | Attuale | Note |
|---|---|---|
| Nome | **non accessibile da qui** | il nome «FantaYouPong» è stato tenuto apposta (CLAUDE.md): si aggiunge un suffisso, non si cambia |
| Sottotitolo | non accessibile | |
| Keyword | non accessibile | visibili solo in App Store Connect |
| Testo promozionale | non accessibile | |
| Descrizione | non accessibile | probabilmente quella dell'app Adalo 1.4.1: da confrontare |
| Screenshot | non accessibili | se sono dell'app Adalo, mostrano un'app che non esiste più: **priorità** |
| Valutazioni | non accessibili | le valutazioni della 1.4.1 restano sulla scheda; con la 2.x si può scegliere di azzerarle (decisione D-05) |
| Categoria | non accessibile | consigliata **Sport** come primaria, dove stanno le app di fantasy sport; da confermare quella attuale |

Da fare in console (TASKS.md §3): incollare qui i valori attuali.

## 2 · Testi nuovi (candidati, non pubblicati)

File in `listing/app-store/`, tutti verificati da `check_listing.py`.

| Campo | Testo | Lunghezza | Cambia senza nuova versione? |
|---|---|---|---|
| Nome | `FantaYouPong: Tennistavolo` | 26/30 | **no** |
| Sottotitolo | `Il fantasy del ping pong` | 24/30 | **no** |
| Keyword | `fantatennistavolo,fanta,leghe,rosa,formazione,classifica,pagelle,voti,campionato,tornei,pronostici` | 98/100 byte | **no** |
| Testo promozionale | vedi `promotional_text.txt` | 148/170 | sì |
| Descrizione | vedi `description.txt` | 1662/4000 | **no** |
| Novità della versione | `docs/release/2.1.2-bozza.md` §3 | 433 | per versione |

Perché nome «: Tennistavolo» e sottotitolo «ping pong»: le due parole che
descrivono lo sport stanno in due campi indicizzati diversi, così Apple
combina «fantasy tennistavolo», «fantasy ping pong», «tennistavolo leghe»
senza ripetere nulla nelle keyword.

**Rischio da approvare:** cambiare il nome visibile sotto l'icona. Il nome
sotto l'icona sul telefono è `CFBundleDisplayName` del binario, non quello
dello store: non cambia.

## 3 · Piano screenshot

Formato richiesto: **6,9"** 1320×2868 (oppure 6,5" 1284×2778; Apple
ridimensiona per gli altri iPhone). Da 1 a 10 per lingua. Si caricano solo
con una nuova versione.

**Le catture si fanno sul telefono**, flavor beta, con dati reali della
stagione 2026/27 e un account di prova con rosa completa. L'harness dei test
non serve: senza i font del tema alcuni testi escono a blocchi, e uno
screenshot ricostruito non rappresenta l'app.

Sequenza (uguale su Play, così un esperimento vale per entrambi):

| # | Schermata | Didascalia | Perché in questa posizione |
|---|---|---|---|
| 1 | Pagella di una giornata (dettaglio voto) | Voti veri, partita per partita | è ciò che nessun'altra app ha |
| 2 | Mercato con budget e categorie | 25 atleti, 350 crediti | la prima cosa che si fa |
| 3 | Formazione (blocco alto e basso) | Schiera 11 titolari a ogni giornata | la meccanica settimanale |
| 4 | Classifica di giornata con la propria riga | La tua posizione, sempre in vista | |
| 5 | Lega privata, scontri diretti | Sfida i compagni nella tua lega | il motivo per tornare |
| 6 | Oggi con la prossima giornata | Ogni giornata sai cosa fare | |

Didascalie: frasi brevi, nessun numero di utenti, nessun premio. Si
incorniciano con:

```
python3 tool/store_growth/frame_screenshots.py <catture> <piano.tsv>
```

che produce `assets/screenshots/{apple-6.9,apple-6.5,play}/NN-*.png` alle
misure esatte (verificate dallo script). Privacy: nelle catture solo nomi di
atleti pubblici del ranking e un nome utente di prova, nessuna email.

## 4 · In-App Events

Requisiti Apple applicati: l'evento deve essere qualcosa che **accade
nell'app** in un periodo definito; nome ≤30, descrizione breve ≤50, lunga
≤120 caratteri; durata massima 31 giorni; visibile fino a 14 giorni prima
dell'inizio; immagine card 16:9 (1920×1080) e immagine dettaglio 9:16
(1080×1920), senza testo vicino ai bordi; si inviano in revisione senza
nuova versione; fino a 5 pubblicati insieme.

Deep link: l'app gestisce solo `/invito/<token>`; **nessun evento ha un deep
link**, si apre l'app sulla schermata iniziale. Aggiungerne uno è lavoro di
codice (DECISIONS.md D-09).

### E1 — Aggiornamento 2.1.2

| Campo | Valore |
|---|---|
| Nome interno | `e1-aggiornamento-2-1-2` |
| Titolo pubblico | Oggi ti dice cosa fare |
| Breve | Prossima giornata, rosa e voti più chiari |
| Lunga | In testa la giornata da preparare con lo stato della formazione, scheda atleta compatta e classifica più chiara. |
| Tipo | Major Update |
| Pubblico | utenti esistenti e nuovi |
| Date | dal giorno di uscita della 2.1.2 per 14 giorni — **data non nota**, si fissa dopo l'approvazione Apple della versione |
| Asset | `assets/app-store/events/e1-*.png` |
| Obiettivo | riattivare chi ha l'app installata e non l'apre |
| Rischio | Apple accetta «Major Update» per novità rilevanti: la 2.1.2 migliora l'esistente e **potrebbe essere rifiutata**. È l'evento meno sicuro dei tre |

### E2 — Giornata 6, tornei nazionali di categoria

| Campo | Valore |
|---|---|
| Nome interno | `e2-torneo-categoria-g6` |
| Titolo pubblico | Giornata Tornei di categoria |
| Breve | Compila la scheda dei pronostici |
| Lunga | La 6ª giornata si gioca sui tornei nazionali di categoria: compila la scheda dei pronostici prima della scadenza. |
| Tipo | Competition |
| Pubblico | utenti esistenti (chi ha già un account attivo) |
| Date | inizio **22/11/2026** (giorno dopo la G5), fine alla **deadline della G6** (4/12/2026, ora dal calendario in Firestore) |
| Asset | `assets/app-store/events/e2-*.png` |
| Obiettivo | partecipazione alla giornata pronostici |
| **Condizione** | la G6 deve essere di tipo `torneo` in Firestore (pronostici attivi). Da verificare in gestfyp: se è una giornata normale, il testo è falso e l'evento non si invia |

### E3 — Giornata 9, torneo nazionale 4ª, 5ª e 6ª

| Campo | Valore |
|---|---|
| Nome interno | `e3-torneo-456-g9` |
| Titolo pubblico | Torneo nazionale 4ª, 5ª e 6ª |
| Breve | Pronostici sul torneo di categoria |
| Lunga | La 9ª giornata è dedicata al torneo nazionale di 4ª, 5ª e 6ª categoria: compila i pronostici entro la scadenza. |
| Tipo | Competition |
| Pubblico | utenti esistenti |
| Date | inizio **17/12/2026** (giorno dopo la G8), fine alla **deadline della G9** (3/1/2027) |
| Asset | `assets/app-store/events/e3-*.png` |
| Obiettivo | partecipazione durante le feste, quando l'attività cala |
| **Condizione** | come E2: G9 di tipo `torneo` |

Non proposti: un evento per ogni giornata di campionato (Apple li considera
ripetitivi e la G1-G2 è già in corso); un evento «iscrizioni aperte» (parla
di attivazione dell'account, vicino al tema pagamenti: escluso).

## 5 · Custom Product Pages

Ogni pagina ha un URL proprio, e serve solo se **qualcuno ci manda
traffico** con quel link. Non hanno effetto sulla ricerca organica.

| Pagina | Per chi | Da dove arriva il traffico | Screenshot (ordine) | Testo promo |
|---|---|---|---|---|
| `cpp-leghe` | invitati in una lega | link condivisi a mano fuori dall'app, messaggi ai gruppi di società | 5, 4, 1, 2, 3 | `listing/app-store/cpp-leghe/` |
| `cpp-societa` | tecnici e dirigenti | QR in palestra, email alle società | 5, 1, 4, 2 | `listing/app-store/cpp-societa/` |
| `cpp-agonisti` | atleti tesserati | post sui social delle società, gruppi di categoria | 1, 2, 3, 4 | `listing/app-store/cpp-agonisti/` |

Ordine di realizzazione: **Leghe** prima (il canale c'è già: gli inviti),
poi Società, poi Agonisti. La pagina Agonisti si giustifica solo se esiste un
canale social da cui misurare il traffico; altrimenti resta in bozza.

Attenzione: il link d'invito dell'app (`/invito/<token>`) apre l'app se è
installata e una pagina web se non lo è. Per mandare chi non ha l'app alla
CPP serve che quella pagina web punti all'URL della CPP: la pagina è in
gestfyp/sito, **non si tocca da qui** (DECISIONS.md D-10).

## 6 · Product Page Optimization

Esperimenti dettagliati in [EXPERIMENTS.md](EXPERIMENTS.md). Vincoli Apple:
fino a 3 varianti contro l'originale, durata fino a 90 giorni, una prova alla
volta, la variante si approva in revisione; **le icone alternative devono già
essere nel binario**, e oggi non ci sono, quindi niente test sull'icona senza
una nuova build.

## 7 · Come si carica (quando il titolare approva)

1. App Store Connect › App › versione 2.1.2 › incollare nome, sottotitolo,
   keyword, descrizione, novità dai `.txt`.
2. Caricare gli screenshot 6,9" da `assets/screenshots/apple-6.9/`.
3. Testo promozionale: si può cambiare anche dopo, senza versione.
4. Dopo l'approvazione della versione: eventi e CPP dalla sezione dedicata.
5. Aggiornare lo stato in ASSET_INVENTORY.md e una riga in DECISIONS.md.
