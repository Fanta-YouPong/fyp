# Note di rilascio — FYP Beta 0.1.0-beta (build 2)

**Data:** 2026-07-20 · **Tipo:** beta tecnica interna · **Piattaforma:** Android
**Commit:** FYP `53be20a` · GestFYP `a9b8b39`

---

## In breve

Questa build non aggiunge funzionalità: chiude difetti di integrità, sicurezza e release emersi dall'audit del 17 luglio. È la prima release **firmata correttamente** e costruibile in modalità release.

**I punteggi restano simulati.** Vedi `beta-tester-guide.md`.

---

## Sicurezza e isolamento degli ambienti

- **Una build beta non può più scrivere in produzione.** Flavor Gradle e `FYP_ENV` erano selettori indipendenti: `--flavor beta` senza il define produceva un'app marchiata "FYP Beta" che parlava con il progetto di produzione, e il Profilo confermava pure l'ambiente sbagliato. Ora la coerenza è verificata sul `packageName` reale del binario, prima che Firebase venga inizializzato.
- **Il pannello amministrativo non può più riscrivere dati reali.** Due operazioni scrivevano direttamente via client SDK senza alcuna guardia di progetto; una di queste riscriveva rosa e formazione di *ogni* utente. Ora sono rifiutate fuori dall'ambiente beta, e un banner permanente mostra il progetto attivo.
- **`config` non è più scrivibile dal client.** Da lì passava anche il flag che disattiva la deadline per tutta la lega, senza lasciare traccia negli audit.
- **Le formazioni degli altri non sono più visibili prima della deadline.** Il dettaglio in classifica continua a funzionare: legge lo snapshot congelato, non la formazione in corso.

## Integrità della rosa e della formazione

- **Salvare una bozza non invalida più la rosa confermata.** La modifica in corso vive in un campo separato: la rosa attiva resta valida finché non confermi.
- **Risolta una squalifica retroattiva silenziosa.** Ritoccare la rosa e riconfermarla spostava in avanti l'istante di idoneità; se cadeva dopo la deadline di una giornata già giocata, il punteggio veniva cancellato. L'istante ora si scrive una sola volta — e chi era già stato colpito conserva quello originale.
- **"Salva ed esci" attende davvero il server.** Prima navigava via subito: se il salvataggio falliva, l'errore non raggiungeva mai l'utente, che si ritrovava sulla Home convinto di aver salvato.
- **La formazione mostrata dopo il salvataggio è quella che il server ha davvero registrato.** Durante il salvataggio la formazione non è più modificabile.

## Deadline

- La finestra lato server usa ora la **stessa regola del client**. Con la deadline non impostata il server non aveva alcun fallback e accettava salvataggi per sempre: la protezione viveva solo nell'app.
- Su un progetto reale la deadline è applicata **sempre**, indipendentemente dalla configurazione.

## Automazione

- Il lease di esecuzione dura più del tempo massimo consentito a una fase, viene rinnovato durante l'esecuzione, e la chiusura avviene solo se chi scrive è ancora il legittimo proprietario. Prima due esecutori potevano lavorare sulla stessa fase, e uno scaduto poteva sovrascrivere lo stato dell'altro.

## Privacy

- **La cancellazione dell'account rimuove anche le voci nelle classifiche.** Nome, squadra e avatar di un account cancellato restavano pubblicamente visibili, potenzialmente per sempre.

## Robustezza

- Un profilo con dati malformati non abbatte più la pubblicazione di classifica e risultati per tutti.

## Release e build

- Build release beta di nuovo costruibile (conflitto Google Services / Crashlytics).
- **Niente più firma debug silenziosa:** senza keystore la build release fallisce con un messaggio esplicito, invece di produrre un artefatto non distribuibile.
- Profilo → Versione mostra ora **ambiente, project ID reale e commit**: senza questi, una segnalazione non è collegabile a una build.
- versionCode 1 → 2.

---

## Problemi noti

- **Punteggi simulati:** voti generati automaticamente, classifica senza valore sportivo, regolamento definitivo non applicato.
- **Nessuno spareggio:** a parità di punti la posizione è decisa solo dal punteggio.
- **Verifica email non obbligatoria** in questa beta.
- **Dati azzerabili** senza preavviso.
- **Nessuna informativa privacy né termini di servizio:** non inserire dati personali reali.
- La pubblicazione di classifica e risultati non è atomica: un'interruzione a metà può lasciare dati temporaneamente incoerenti.

---

## Prerequisito prima della distribuzione

Questa build **non è ancora stata provata su un telefono reale**. Gli smoke P0 su device sono un gate obbligatorio: finché non sono eseguiti, l'APK non va distribuito ai tester.
