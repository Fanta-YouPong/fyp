# FYP Beta — guida per chi prova l'app

Grazie per dare una mano. Leggi questa pagina prima di installare: ci sono un paio di cose che è importante sapere in anticipo.

---

## Che cos'è questa beta

È una **beta tecnica interna**. Serve a verificare che l'app funzioni su telefoni veri, non a giocare davvero una stagione.

Non è una versione di prova del prodotto finito: è un cantiere aperto, e alcune parti sono deliberatamente finte.

**Solo Android.** Non esiste una versione iOS né web di questa beta. Se hai un iPhone, per ora non puoi partecipare — non è una svista, la beta è stata dichiarata Android-only.

---

## I punteggi sono finti

Questa è la cosa più importante da capire.

**I voti dei giocatori sono generati automaticamente, non vengono da partite reali.** Il backend produce voti pseudocasuali per far girare la macchina: calcolo, sostituzioni, classifica.

Di conseguenza:

- la classifica **non ha alcun valore**, nemmeno indicativo;
- il punteggio della tua squadra **non dice se hai scelto bene**;
- il regolamento definitivo **non è ancora applicato**: bonus, malus, spareggi e diverse regole di calcolo non sono implementati.

Se qualcosa nei punteggi ti sembra strano, probabilmente lo è — ma non è quello che stiamo testando. Segnala comunque se ti pare utile, senza aspettarti che i numeri abbiano senso sportivo.

---

## I tuoi dati possono essere cancellati

L'ambiente beta è **azzerabile in qualsiasi momento e senza preavviso**. Rosa, formazioni, punteggi e anche l'account possono sparire tra una sessione e l'altra: è normale e previsto.

Non affezionarti alla squadra che costruisci.

---

## Non inserire dati personali veri

**Non scrivere nulla di sensibile o reale** dentro l'app. In particolare:

- non usare la tua email principale: usa un indirizzo di prova;
- non usare una password che usi altrove;
- non mettere il tuo nome e cognome reali in username o nome squadra;
- non caricare come avatar una foto che non vuoi vedere in giro;
- niente numeri di telefono, indirizzi o qualunque altro dato personale in nessun campo di testo.

Questa beta **non ha ancora informativa privacy, termini di servizio né una procedura di conservazione dei dati approvata**. Finché non ci sono, tratta l'app come un ambiente pubblico e non fidato.

---

## Come segnalare un problema

Più la segnalazione è precisa, meno tempo si perde a indovinare.

Per ogni problema, riporta:

1. **Cosa stavi facendo**, passo per passo, in modo che si possa ripetere.
2. **Cosa ti aspettavi** e **cosa è successo davvero**.
3. **Quando** è successo (ora circa).
4. **Se si ripete** o è capitato una volta sola.
5. **Screenshot o video**, se aiutano — controlla che non contengano dati personali.

E soprattutto i tre dati che identificano la build:

### Versione, commit e ambiente

Apri **Profilo → Versione**. Trovi due righe, tipo:

```
v0.1.0 (build 2) · ambiente beta
progetto fanta-youpong-beta · commit 53be20a
```

**Copia entrambe le righe in ogni segnalazione.** Senza di queste non si sa quale versione stavi usando e la segnalazione diventa quasi inutile.

Se alla voce *progetto* leggi qualcosa di **diverso** da `fanta-youpong-beta`, **fermati subito**, non registrarti e segnalalo immediatamente: significa che l'app sta parlando con l'ambiente sbagliato.

---

## Cosa è utile provare

- installare e aprire l'app, registrarsi, completare l'onboarding;
- navigare tra tutte le sezioni, anche avanti e indietro più volte;
- costruire una rosa, salvarla come bozza, uscire e rientrare;
- modificare la rosa e annullare la modifica;
- schierare la formazione, cambiarla, salvarla di nuovo;
- chiudere l'app di forza e riaprirla, verificare che i dati siano ancora lì;
- mettere il telefono in modalità aereo mentre salvi, poi riattivare la rete.

Se qualcosa si blocca, si chiude da solo o mostra un messaggio incomprensibile: è esattamente ciò che serve sapere.

---

## Cosa NON fare

- non usare l'app per dati veri di alcun tipo;
- non condividere l'APK fuori dal gruppo di test;
- non aspettarti che i punteggi abbiano senso.

Grazie — le segnalazioni fatte bene sono la parte più preziosa di questa fase.
