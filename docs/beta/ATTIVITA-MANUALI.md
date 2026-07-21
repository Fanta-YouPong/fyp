# FantaYouPong — Attività manuali prima della beta

**Aggiornato:** 2026-07-21 · **Branch:** `beta/readiness-2026-07-20`

Questo documento elenca **solo ciò che devi fare tu**: azioni che richiedono le tue credenziali,
una decisione di prodotto, o l'accesso a console e servizi esterni. Tutto ciò che poteva essere
fatto da codice è già stato fatto ed è committato.

**Legenda urgenza**
🔴 blocca la distribuzione · 🟠 da fare prima dei tester · 🟡 consigliata · ⚪️ rimandabile

---

## 1. 🔴 Deployare le Firestore Rules in produzione

**Perché.** In collaudo la pagina **Classifica** non caricava: mostrava *"Controlla la connessione"*
mentre la rete era perfetta. La causa reale, dal log:

```
Query(classifiche/generale/entries order by rank) failed:
PERMISSION_DENIED, Missing or insufficient permissions.
```

La collezione `classifiche/{id}/entries` non era coperta da nessuna regola e cadeva nel `default
deny`. Ho corretto le rules in **entrambi** i repository e le ho **già deployate sulla beta**
(verificato: la classifica ora carica). **La produzione ha ancora lo stesso gap.**

**Cosa fare**

```bash
cd C:/Users/gabri/FYP2.0/gestfyp
git log --oneline -1          # deve mostrare 1421e64 (fix rules)
firebase deploy --only firestore:rules
```

**Come sai che è fatto:** apri la Classifica su un'app che punta a produzione e vedi i dati, non
l'errore.

> ⚠️ Il commit `1421e64` in gestfyp **non è stato pushato né deployato**: in produzione non tocco
> nulla di mia iniziativa.

---

## 2. 🔴 Aprire una giornata sul progetto beta

**Perché.** La 1ª giornata è in stato `DA APRIRE`, quindi **la Formazione non è collaudabile**: non
si possono schierare titolari e panchina, né verificare le validazioni, né — soprattutto — provare
che il salvataggio venga **rifiutato dopo la deadline**. È il cuore del gioco e resta senza prova.

**Cosa fare.** Da gestfyp (o dalla console) portare una fantagiornata in stato "formazioni aperte",
con una `deadline` vicina e controllabile, così da poter provare anche lo scadere del termine.

**Come sai che è fatto:** nella Home compare la card con la formazione da schierare, e la scheda
Formazione mostra il selettore invece di "Nessuna formazione inserita".

**Poi avvisami:** riprendo io il collaudo di Formazione, le dieci validazioni e la prova della
deadline.

---

## 3. 🔴 Provare il logout

**Perché.** Non l'ho eseguito di proposito: uscendo avrei perso la sessione senza poter rientrare
(non posso inserire credenziali), interrompendo ogni verifica successiva.

**Cosa fare.** Profilo → Logout, poi verificare che:

- si torni alla schermata di login;
- il tasto **indietro** di Android **non** riporti a schermate autenticate;
- rientrando, i dati (rosa, preferenze) siano ancora al loro posto.

**In alternativa:** dimmelo e lo provo io, a patto che tu sia pronto a rifare l'accesso subito dopo.

---

## 4. 🟠 Decidere sulle notifiche automatiche

**Perché.** Il client notifiche è **completo e verificato** (permesso, registrazione device, push in
foreground e background, tap con deep-link, centro notifiche, segna-tutte). Ma **nessuno le invia**:
i trigger (`onFantagiornataStato`, `onMarketConfig`, `promemoriaFormazione`) sono scritti in gestfyp
(commit `ae8b69a`, branch `feat/notifiche-backend`) e **non sono deployati**; inoltre puntano al
progetto di produzione.

**Le opzioni**

| Scelta | Cosa comporta |
| ------ | ------------- |
| **A — Deployare i trigger sulla beta** | I tester ricevono davvero le notifiche. Richiede di adattare gestfyp al progetto beta. |
| **B — Rinviare** | Va scritto nelle istruzioni tester: *"le notifiche automatiche non sono attive in questa beta"*. Altrimenti verranno segnalate come bug. |

**Come sai che è fatto:** o arriva una push all'apertura del mercato, oppure la riga è nelle
istruzioni tester.

---

## 5. 🟠 Verificare la registrazione di un utente nuovo

**Perché.** Non posso creare account. Il flusso di registrazione (5 campi) non è mai stato percorso
in questo collaudo.

**Cosa fare.** Registrare un account di prova e verificare: validazioni dei campi, email di verifica
ricevuta, onboarding mostrato, `role='user'` sul documento utente.

---

## 6. 🟠 Chiarire due anomalie della Classifica

Emerse dopo la correzione delle rules, con dati reali sotto gli occhi.

**6a — Posizioni incoerenti.** La classifica mostrava: 1º **72.0 PT**, 2º **44.0 PT**, 4º **44.0 PT**.
Due squadre con **lo stesso punteggio** occupano posizioni diverse e **la 3ª non compare**. O manca
una entry nell'elenco, o il calcolo del `rank` nella fase publish non gestisce i pari merito come
dichiarato (il modello cita un ranking DENSE). Va guardato lato pipeline.

**6b — Utente loggato assente.** L'account di test (0 PT, appena creato) non compariva in classifica.
Va deciso se è corretto (nessuna giornata giocata) o se l'utente deve comparire comunque, come da
requisito *"utente loggato sempre visibile"*.

---

## 7. 🟡 Restringere la lettura dei dati utente

**Perché.** Oggi **qualunque utente autenticato può leggere il documento di qualunque altro utente,
email compresa**: `firestore.rules` ha `match /users/{userId} { allow read: if isSignedIn(); }`.
La scelta serviva alla classifica, ed è già annotata come da rifinire nel file stesso.

**Rischio.** Contenuto in una beta chiusa fra persone che si conoscono. Da risolvere prima di
qualunque apertura più ampia.

**Come si risolve.** Separare i campi pubblici (username, squadra, punteggio) in un documento
dedicato scritto dal backend, e restringere `users/{uid}` al proprietario e agli admin. Richiede una
migrazione e una modifica a classifica e dettaglio utente: **è una decisione di prodotto**, non
l'ho fatta di mia iniziativa.

---

## 8. 🟡 Abilitare App Check

**Perché.** Nei log compare `No AppCheckProvider installed`: le Cloud Functions callable
(`saveRoster`, `saveLineup`) accettano richieste **senza attestazione**. Chiunque abbia le
credenziali di un utente può chiamarle da fuori dall'app.

**Cosa fare.** Attivare App Check con Play Integrity sul progetto, registrare l'app, e imporre
l'attestazione sulle callable.

---

## 9. 🟠 Distribuzione: cosa manca

| # | Attività | Stato | Perché serve |
| - | -------- | ----- | ------------ |
| 9a | **Scegliere il canale** (APK diretto o Play Console test interno) | ❌ da fare | Senza, non c'è modo di consegnare l'app |
| 9b | **Mettere al sicuro il keystore** e verificarne il backup | ❌ da fare | Perderlo significa non poter più aggiornare l'app |
| 9c | **Privacy policy raggiungibile dall'app** | ❌ assente | Nel client non c'è alcun riferimento. Obbligatoria col Play Store, e comunque dovuta visto che raccogli email |
| 9d | **Aggiornare `beta-tester-guide.md`** | ⚠️ esiste, da integrare | La guida c'è già ed è buona. Va aggiunta la riga sulle notifiche automatiche (§4) e sui limiti noti di questo collaudo |
| 9e | **Aggiornare `beta-release-notes.md`** | ⚠️ **obsolete** | Dichiarano commit FYP `f111360` e GestFYP `fe6de15`, data 20/07: non corrispondono più alla build attuale (`eff4540`). Note di rilascio che citano un commit sbagliato sono peggio di nessuna nota |
| 9f | **Canale di feedback** | ❌ da fare | Altrimenti le segnalazioni si perdono |
| 9g | **Politica di `versionCode`** | ❌ da decidere | Ogni APK distribuito deve avere un numero diverso; ora è fermo a 2 |

---

## 10. 🟡 Manutenzione Firebase

| # | Attività | Nota |
| - | -------- | ---- |
| 10a | Verificare gli **indici Firestore** per classifica, notifiche e top players | Cercare `index required` nei log |
| 10b | Verificare **Cloud Scheduler** per `orchestratorTick` | Job attivo e fuso orario corretto |
| 10c | **Ripulire i dati di prova** | L'account `claudetest@test.it` ha una rosa confermata da 25 giocatori sul progetto beta. Sulla beta esiste la callable `resetBeta` |
| 10d | Revocare eventuali **service account** ancora attivi | La chiave usata per il test notifiche andava revocata: verifica che non sia più valida |

---

## 11. ⚪️ Rimandabili

| # | Attività | Nota |
| - | -------- | ---- |
| 11a | Aggiornare **Kotlin 2.1.0 / AGP** e i plugin che applicano KGP | Solo warning oggi; romperà con Flutter futuri |
| 11b | Rendere robusto `test/top_players_page_test.dart:740` | `tap()` su elemento fuori viewport: passa ma è fragile |
| 11c | Aggiungere **test automatici sulle Rules** | Con emulatore e `@firebase/rules-unit-testing` |
| 11d | **Profilare le prestazioni** con DevTools | Oggi ho misurato solo l'avvio a freddo: 488 ms |
| 11e | Migliorare lo **stato vuoto della Formazione** | Vedi sotto |

**Sullo stato vuoto della Formazione.** Dopo aver creato la rosa, il pulsante *"ACCETTA E VAI ALLA
FORMAZIONE"* porta a una schermata che dice solo *"Nessuna formazione inserita"*: nessuna
spiegazione, nessuna azione. La Home, per lo **stesso stato**, spiega tutto. Il comportamento è
**deliberato** (`lineup_summary_view.dart`: *"A finestra chiusa non espone messaggi o azioni"*),
quindi non l'ho cambiato. Se vuoi, la correzione è piccola: lo stato vuoto riceve già la `finestra`,
basta usarla per mostrare lo stesso messaggio della Home.

---

## 12. Riepilogo: l'ordine in cui le farei

1. **Deploy rules in produzione** (§1) — 2 minuti, sblocca la Classifica per tutti
2. **Aprire una giornata sulla beta** (§2) — poi avvisami e completo il collaudo della Formazione
3. **Provare il logout** (§3) — 1 minuto
4. **Decidere sulle notifiche** (§4) — determina cosa scrivere ai tester
5. **Registrazione utente nuovo** (§5)
6. **Distribuzione** (§9) — keystore, privacy policy, istruzioni
7. Il resto, con calma

Quando hai fatto 1–3 e mi avvisi, riprendo: Formazione completa, validazioni, deadline e logout.
A quel punto il giudizio può passare da `CONDITIONAL GO` a `GO`.

---

## Cosa NON devi fare

Queste sono già fatte e verificate — non rifarle:

- ✅ Rules `classifiche` **sulla beta**: deployate e riverificate
- ✅ Rules notifiche (`devices`, `notifications`) **sulla beta**: deployate
- ✅ Build, firma e installazione dell'APK: funzionanti e verificate
- ✅ Backend beta: `saveRoster`, `saveLineup`, `orchestratorTick` e le altre sono già deployate
- ✅ Client notifiche: completo e verificato end-to-end sul device
