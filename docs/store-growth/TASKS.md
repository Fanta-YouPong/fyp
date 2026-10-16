# Task, ripresa tra sessioni e checklist

## 1 · Procedura di ripresa (ogni sessione)

Non esiste un'automazione che lavori su questa cartella: il lavoro avanza
solo quando una sessione la apre. Ogni sessione:

1. `git fetch` e parte da `main` aggiornato; legge README.md e questo file.
2. Legge DECISIONS.md: le decisioni prese dopo l'ultima sessione cambiano
   gli stati in ASSET_INVENTORY.md.
3. Legge §3 qui sotto: se il titolare ha incollato dati dalle console,
   completa l'audit in APP_STORE.md §1 / GOOGLE_PLAY.md §1 e la riga in
   METRICS.md §2.
4. Esegue `python3 tool/store_growth/check_listing.py` (deve dare solo OK)
   e, se le grafiche sono cambiate, `make_assets.py`.
5. Guarda CAMPAIGN_CALENDAR.md: cosa scade nei prossimi 14 giorni.
6. Lavora sul primo task aperto di §2, su un branch dedicato, con commit in
   Conventional Commits.
7. Chiude aggiornando §2, §4 e la riga «Ultima sessione».

**Mai** dalla sessione: pubblicare in console, cambiare prezzi, acquisti,
policy, disponibilità geografica o configurazioni di produzione.

Ultima sessione: **16/10/2026** — impianto della cartella, testi, grafiche,
piani.

## 2 · Backlog

| # | Task | Chi | Dipende da | Stato |
|---|---|---|---|---|
| T1 | Approvare i testi Apple per la 2.1.2 | titolare | — | aperto |
| T2 | Catture dal device (6 schermate, APP_STORE.md §3) | titolare o sessione con device | account di prova con rosa completa | aperto |
| T3 | Incorniciare le catture con `frame_screenshots.py` e rivederle | sessione | T2 | aperto |
| T4 | Caricare testi + screenshot nella versione 2.1.2 | titolare | T1, T3 | aperto |
| T5 | Verificare la scheda `com.youpong.fantayoupong` | titolare | accesso Play Console | aperto |
| T6 | Aggiornare la scheda Play principale + feature graphic | titolare | approvazione testi | aperto |
| T7 | Verificare in gestfyp che G6 e G9 siano di tipo `torneo` | sessione sul repo gestfyp (sola lettura) o titolare | — | aperto |
| T8 | Inviare E1 dopo l'uscita della 2.1.2 | titolare | T4, D-13 | aperto |
| T9 | Inviare E2 (visibile dal 22/11) ed E3 (dal 17/12) | titolare | T7 | aperto |
| T10 | CPP Leghe + scheda Play personalizzata Leghe | titolare | T3 | aperto |
| T11 | Prima rilevazione METRICS (base 02/10-15/10) | titolare | accesso console | aperto |
| T12 | Verificare idoneità Promotional Content Play | titolare | accesso console | aperto |
| T13 | Decidere su X1 col traffico misurato | titolare | T11, 2 settimane di scheda nuova | aperto |

## 3 · Dati da incollare dalle console

Il titolare incolla qui sotto (o in un commento sulla PR); la sessione
successiva li sposta nei documenti giusti.

```
App Store — nome / sottotitolo / keyword / categoria attuali:
App Store — n. valutazioni e media:
App Store — visualizzazioni pagina e download ultimi 30 giorni:
Play — titolo / descrizione breve attuali:
Play — visitatori e acquirenti ultimi 30 giorni:
Play — stato di com.youpong.fantayoupong:
Play — Promotional content disponibile? (sì/no):
gestfyp — tipo di G6 e G9:
Registrati e attivati della stagione 2026/27:
```

## 4 · Checklist finale

### Pronto (in repo, verificato)

- [x] Testi Apple: nome, sottotitolo, keyword, testo promozionale, descrizione — limiti e lessico verificati
- [x] Testi Play: titolo, descrizione breve, descrizione completa
- [x] Testi di 3 CPP Apple e 3 schede personalizzate Play
- [x] Testi di 3 In-App Events
- [x] Feature graphic Play 1024×500
- [x] Card e dettaglio dei 3 eventi (1920×1080, 1080×1920)
- [x] Script di controllo testi, generazione grafiche, cornice screenshot
- [x] Piano screenshot, piano esperimenti, calendario 90 giorni, cruscotto KPI

### Serve l'approvazione del titolare

- [ ] Testi Apple per la submission 2.1.2 (D-06)
- [ ] Testi e feature graphic Play
- [ ] Eventi E1, E2, E3 e relative grafiche (D-13)
- [ ] CPP e schede personalizzate
- [ ] Azzerare o no le valutazioni Apple (D-05)
- [ ] Budget (D-08), analytics (D-07)

### Servono ancora informazioni

- [ ] Contenuto attuale delle due schede (§3)
- [ ] Stato di `com.youpong.fantayoupong` (T5)
- [ ] Tipo `torneo` di G6 e G9 (T7) — senza, E2 ed E3 non partono
- [ ] Idoneità Promotional Content (T12)
- [ ] Traffico store e numeri di registrati/attivati (T11)
- [ ] Catture reali dal device (T2)
