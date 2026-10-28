# Giornate, stranieri e release store — Implementation Plan

> For agentic workers: implement approved tasks with focused regression tests; independent subsystems may be delegated according to dispatching-parallel-agents. No commits, deployment or publication without required authorization.

Goal: correggere l'importazione degli stranieri e l'identita degli atleti, aprire la formazione successiva solo dopo la fine della precedente, comunicare il mercoledi nel calendario e preparare la prossima release Android/iOS con le UX gia completate.

Spec: decisioni esplicite dell'utente in questa chat, approvate con «perfetto, procedi» il 28/10/2026.
Architecture: archivio FITeT versionato e separato dal listone acquistabile; risoluzione per identita e non per vicinanza degli orari; stessa finestra temporale nel server e nel client; calendario distingue conclusione sportiva e pubblicazione risultati.
Tech Stack: Flutter/Dart, Cloud Functions Node 22, Firebase esistente. Nessuna dipendenza nuova salvo necessita documentata.

## User decisions
- Le classifiche fornite devono alimentare le fasce equivalenti degli stranieri, dalla giornata 3; g01 e g02 restano invariate per decisione finale esplicita del titolare.
- Un solo individuo nell'archivio completo (FYP + esterno riconciliati) implica stessa persona per tutte le partite, anche a orari identici o vicini. Solo identita realmente distinte sono omonimi.
- Giornata terminata domenica 25/10/2026: risultati entro mercoledi 28/10/2026, messaggio nella scheda della giornata passata.
- Formazione successiva apribile solo dopo dataFine della precedente, anche se il calcolo non e pubblicato; mantenere aperturaAt e deadline della successiva e snapshot precedenti invariati.
- Prossima versione su App Store e Google Play, includendo il lavoro UX nel worktree fyp-ux-details.

## Tasks
- [x] A. Importazione/ranking e identita: funzioni pure e dataset generato dai quattro CSV del 27/09/2026; soglie per punti gia documentate e parita inclusive; collegare tutti i percorsi di ingest. Test: Stefanov/Dario, soglie/parita, sesso, nomi/DOB, duplicazione tra dataset, reale omonimo vs atleta unico con piu gare.
- [x] B. Finestra formazione: backend functions/lineup_window.js, app lib/core/models/schieramento_window.dart e relativi consumatori/snapshot se necessari. Test prima/durante/dopo dataFine, dataFine mancante, aperture/scadenze, salvataggi con giornata target, pipeline precedente ancora pending e conservazione snapshot.
- [x] C. Calendario: data italiana del primo mercoledi dopo la conclusione sportiva; mostrare avviso solo dopo fine e prima pubblicazione, indicare la successiva per formazione. Test widget/date incl. 25->28 ottobre e testo ingrandito.
- [x] D. Analisi read-only g02 completata. Decisione finale utente: NESSUN ricalcolo, nessuna pubblicazione o modifica dei punteggi g02. Sette identita confermate conservate esclusivamente in locale. Nuova equivalenza dal g03.
- [x] E. Integrazione UX e verifica: analyze/format/test Flutter, lint/unit/emulator backend; baseline app gia nota di 5 Home test falliti da diagnosticare se coinvolti dalle nuove regole.
- [ ] F. Release: numerazione verificata rispetto agli artefatti esistenti, changelog IT, Android build valida e procedura iOS Mac/CI, identita app/capability/firma preservate. Nessun upload o invio in revisione automatico.

## Review focus
- Una voce italiana presente in piu dataset non crea un falso omonimo; due DOB differenti non si fondono.
- Straniero noto senza equivalenza valida non degrada silenziosamente a external.
- Rinumerare italiani o usare il rank straniero come rank italiano e vietato.
- Formazione corrente mutabile non deve alterare snapshot/calcolo g02 dopo il termine.
- DataFine assente o calendario incoerente non devono aprire prematuramente la successiva.

## Workspace
App: C:/Users/gabri/FYP/worktrees/fyp-ux-details (UX precedenti preservate).
Backend: C:/Users/gabri/FYP/worktrees/gestfyp-giornate-release (branch feat/giornate-stranieri-release da b8b2120).

## Verifica finale

Implementazione e verifica complete; preparazione release documentata in docs/release-2.1.3/README.md. Build Android locale firmata, ancora dirty/non distribuibile; iOS richiede commit e Mac/CI. Il punto F resta parzialmente pendente per questi passaggi finali autorizzabili. Nessuna produzione modificata.
