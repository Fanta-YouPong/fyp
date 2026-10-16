# Strategia store — diagnosi e priorità

Stato al 16/10/2026. Fonti: codice di questo repo, ricerche web (le pagine
store e i siti federali non sono leggibili da questo ambiente, vedi §1).

## 1 · Cosa è verificato e cosa no

| Elemento | Stato | Fonte |
|---|---|---|
| Bundle iOS `com.fantayoupong.ios`, Apple ID `6751298249`, scheda nata con l'app Adalo | **verificato** | CLAUDE.md, `docs/RELEASE_IOS.md` |
| Package Android `com.mav.fyp` (prod) e `com.mav.fyp.beta` | **verificato** | `android/app/build.gradle.kts` |
| Una scheda Play `com.youpong.fantayoupong` indicizzata dai motori di ricerca | **visto da ricerca web, non aperto** | WebSearch del 16/10/2026 |
| Testi, screenshot, rating e recensioni attuali delle due schede | **non accessibile** | apps.apple.com e play.google.com bloccati dal proxy |
| Traffico store (impression, visite, conversione) | **non accessibile** | serve App Store Connect / Play Console |
| Numero di registrati e di account attivati | **non accessibile** | dati in gestfyp / Firebase |
| Analytics nell'app | **assente** | nessuna dipendenza analytics in `pubspec.yaml` |
| Deep link | **solo inviti**: `/invito/<token>` e `fyp://invite` | `docs/app-links-contract.md`, router |

Le conclusioni su testi e screenshot attuali sono quindi **da confermare
guardando le console**: il titolare li incolla in TASKS.md §3 e l'audit si
completa alla sessione successiva.

## 2 · Funzioni che i testi possono nominare (verificate nel codice)

- Mercato: rosa di 25 atleti, 350 crediti, 3/7/10/5 per categoria, fasce e
  prezzi (`lib/core/constants/fyp_rules.dart`).
- Formazione: 11 titolari = 5 blocco alto (1ª-2ª) + 6 blocco basso (3ª-4ª),
  5 cambi ordinati per blocco; blocco alla deadline (`schieramento_window.dart`).
- Pagelle con voto e scomposizione (vittorie, sconfitte, bonus, malus, Jolly).
- Classifica generale e di giornata, con la propria riga sempre visibile.
- Leghe private con invito via link, scontri diretti.
- Pronostici nelle giornate di tipo `torneo` (`lib/features/pronostici/`).
- Migliori giocatori, calendario, notifiche, scheda atleta, testo grande.

**Non nominabili** (non esistono nell'app): grafica condivisibile del
punteggio, chat, live score, premi, qualsiasi integrazione federale ufficiale.

## 3 · Diagnosi

1. **Il nome non porta ricerche.** «FantaYouPong» lo cerca solo chi lo
   conosce già. La parola che descrive il prodotto, *tennistavolo*, oggi non è
   nel nome (da confermare in console). Su Apple nome, sottotitolo e keyword
   sono l'unico input della ricerca: vale più di ogni altra modifica.
2. **Il pubblico è piccolo e già raggiungibile fuori dallo store.** Gli
   agonisti tesserati in Italia sono una comunità chiusa: la maggior parte
   delle installazioni arriverà da passaparola, società e leghe, non dalla
   ricerca. Lo store deve **convertire** chi arriva con un link, più che
   farsi trovare.
3. **La conversione si gioca nei primi tre screenshot.** Senza traffico
   misurabile non si può ottimizzare per tentativi: servono screenshot che
   dicano in tre schermate cosa si fa (rosa → formazione → voto).
4. **Il traffico è basso per gli A/B test.** Con conversione del 30% servono
   circa 336 visitatori per braccio per vedere +10 punti (EXPERIMENTS.md §1).
   Gli esperimenti vanno pochi, grandi e lunghi.
5. **Possibile scheda Play doppia.** Se `com.youpong.fantayoupong` è la
   vecchia app ed è ancora pubblicata, divide recensioni e ricerche con
   `com.mav.fyp` e confonde chi cerca. Da verificare con priorità (GOOGLE_PLAY.md §6).
6. **Il registrato non è un utente pagante.** Per giocare serve un account
   attivato: il funnel store → installazione → registrazione → attivazione ha
   un passaggio fuori dagli store, e va misurato separatamente (METRICS.md).
7. **Nessuna misura in-app.** Senza analytics non si sa dove si perde chi ha
   installato. Non si propone di aggiungerle qui (nuova dipendenza, policy
   privacy, gestfyp): è una decisione del titolare (DECISIONS.md D-07).

## 4 · Top 10 interventi per impatto/sforzo

Impatto e sforzo su scala 1-3 (3 = alto). Ordinati per rapporto e urgenza.

| # | Intervento | Store | Impatto | Sforzo | Richiede | Dove |
|---|---|---|---|---|---|---|
| 1 | Nome, sottotitolo e keyword nuovi **nella submission della 2.1.2** | Apple | 3 | 1 | approvazione testi | APP_STORE.md §2 |
| 2 | Titolo e descrizione breve nuovi | Play | 3 | 1 | approvazione testi | GOOGLE_PLAY.md §2 |
| 3 | Chiarire la scheda Play `com.youpong.fantayoupong` | Play | 3 | 1 | accesso console | GOOGLE_PLAY.md §6 |
| 4 | Sei screenshot reali con didascalia, stessa sequenza sui due store | entrambi | 3 | 2 | catture dal device | APP_STORE.md §3 |
| 5 | Descrizione lunga riscritta (Apple + Play) | entrambi | 2 | 1 | approvazione testi | listing/ |
| 6 | Testo promozionale Apple per la stagione (cambia senza versione) | Apple | 2 | 1 | approvazione | APP_STORE.md §2 |
| 7 | Feature graphic Play | Play | 2 | 1 | approvazione | assets/google-play/ |
| 8 | Custom Product Page «Leghe» + scheda Play personalizzata, link negli inviti fuori app | entrambi | 2 | 2 | screenshot leghe | APP_STORE.md §5 |
| 9 | In-App Events sulle giornate torneo G6 e G9 | Apple | 2 | 2 | conferma tipo `torneo` | APP_STORE.md §4 |
| 10 | Primo esperimento: screenshot 1 «voto» vs «rosa» | entrambi | 2 | 2 | traffico sufficiente | EXPERIMENTS.md |

**Perché adesso:** la 2.1.2 sta per essere inviata ad Apple. Nome,
sottotitolo, keyword e screenshot su Apple cambiano **solo con una nuova
versione**: perdere questa submission vuol dire aspettare la prossima.

## 5 · ASO e concorrenza

### Parole chiave (italiano)

Nessun volume di ricerca è verificabile da qui (serve Apple Search Ads o la
console Play). La scelta segue l'intento di chi cerca, non i numeri:

| Parola | Intento | Dove sta |
|---|---|---|
| tennistavolo | lo sport, parola federale | nome Apple, titolo Play |
| ping pong | lo sport, parola comune | sottotitolo Apple, descrizioni |
| fantasy | il genere | sottotitolo, descrizioni |
| fantatennistavolo, fanta | il genere all'italiana | keyword Apple |
| leghe, rosa, formazione, classifica, pagelle, voti | meccaniche cercate da chi gioca ai fanta | keyword Apple, descrizioni |
| campionato, tornei, pronostici | contenuto della stagione | keyword Apple, descrizioni |

Regole applicate (verificate dallo script): su Apple niente parola ripetuta
tra nome, sottotitolo e keyword (Apple le combina da sé), virgole senza
spazi, 98/100 byte. Su Play niente elenchi di parole: ogni parola chiave sta
in una frase che descrive davvero una funzione. Niente nomi di concorrenti,
federazioni o atleti nelle keyword.

### Concorrenza

- **Fantasy sport in Italia**: dominato dalle app di fantacalcio. La parola
  «fanta» da sola è presidiata da loro e non si vince: va abbinata a
  *tennistavolo*, dove la concorrenza diretta è, per quanto visibile dalle
  ricerche web, nulla. Classifiche e app concorrenti precise sono **da
  verificare** nella ricerca dello store dal telefono.
- **App di tennistavolo**: risultati, ranking, allenamento. Non sono fantasy,
  ma intercettano la stessa ricerca «tennistavolo»: il sottotitolo deve dire
  subito che FantaYouPong è un gioco.
- Il vantaggio non copiabile è **la comunità**: atleti veri del ranking, voti
  calcolati sulle partite reali, leghe tra compagni di società.

## 6 · Budget

Fase 1 (90 giorni) a **costo zero**: tutto ciò che è in §4 si fa con le
console e il tempo del titolare. Spese possibili, da decidere (DECISIONS.md D-08):

| Voce | Quando ha senso | Nota |
|---|---|---|
| Apple Search Ads / Google Ads App | dopo il nuovo nome e i nuovi screenshot, mai prima | importo e tetto li decide il titolare; partire con un test breve sulle parole di §5 |
| Stampa locandine/QR per le società | se il canale società (CPP «Società») funziona | il QR porta alla CPP |

Nessuna cifra è proposta qui: senza la conversione store attuale ogni importo
sarebbe inventato.
