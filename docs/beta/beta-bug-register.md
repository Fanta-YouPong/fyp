# Registro bug — beta tecnica interna

Aggiornato: 2026-07-20.

Regole: un record per bug, **nessun dato personale reale**, account indicati con alias, path Firestore redatti dove necessario.

---

## Difetti trovati e chiusi in questo ciclo

Tutti riprodotti prima del fix e coperti da almeno un test che falliva.

| BUG-ID | Severità | Titolo | Causa reale | Chiuso da |
|---|---|---|---|---|
| BUG-001 | Blocker | Build release beta non costruibile | Crashlytics Gradle 3.0.2 richiede google-services ≥4.4.1, presente 4.3.15 | `4a07376` |
| BUG-002 | Blocker | Release firmata in debug in silenzio | `buildTypes.release` ripiegava su `signingConfigs.debug` senza warning | `4a07376` |
| BUG-003 | Critical | Build beta poteva scrivere in produzione | Flavor Gradle e `FYP_ENV` selettori indipendenti; default `prod` | `3a84e11` |
| BUG-004 | Critical | Pannello admin poteva riscrivere le rose di produzione | `generateDummyRostersAndLineups()` iterava ogni utente reale via client SDK, nessuna guardia di progetto | `839ec4e` |
| BUG-005 | Critical | Squalifica retroattiva silenziosa | Bozza azzerava `rosterCompletato`; la ri-conferma rispostava `rosterCompletatoAt`, e `calcolo.js` cancellava lo score | `d11531a` |
| BUG-006 | Critical | Bypass completo dell'eleggibilità | `rosterCompletatoAt` scrivibile dal client: impostandolo all'epoch si restava idonei a ogni giornata | `ceda474` |
| BUG-007 | High | Perdita dati silenziosa su "Salva ed esci" | Navigazione prima dell'ack; errore emesso su bloc chiuso in rotta smontata | `0c09453` |
| BUG-008 | High | Rosa attiva invalidata da una bozza | `rosterCompletato: confirm` incondizionato | `d11531a` |
| BUG-009 | High | Formazione mostrata diversa da quella salvata | Draft modificabile durante la write; UI mostrava il draft locale | `7d6ba91` |
| BUG-010 | High | Deadline aggirabile lato server | Il server non aveva il fallback `dataInizio − 15min` del client: con `deadline` assente restava aperta per sempre | `ec793b0` |
| BUG-011 | High | Deadline disattivabile per tutta la lega senza audit | `config/ops` scrivibile da qualsiasi admin dal client | `ec793b0` |
| BUG-012 | High | Un profilo corrotto abbatteva la publish globale | `denseRank` faceva `.toLowerCase()` su `username` non validato | `085f7fd` |
| BUG-013 | High | Doppia esecuzione della stessa fase | Lease 4 min contro timeout 5 min e scheduler ogni 5 min | `246f84c` |
| BUG-014 | High | Worker scaduto sovrascriveva lo stato del successore | Completion e failure senza CAS su `executionId` | `246f84c` |
| BUG-015 | Medium | Formazioni altrui visibili prima della deadline | `lineups/current` leggibile da ogni autenticato | `fc5def7` |
| BUG-016 | Medium | Dati personali sopravvivevano alla cancellazione account | `classifiche/*/entries/{uid}` non rimosse | `20667b8` |
| BUG-017 | Medium | Lint backend rosso solo su Windows | `* text=auto` + `core.autocrlf=true` vs `linebreak-style: unix` | `e6d515d` |
| BUG-018 | Medium | Deploy predefinito verso produzione | `.firebaserc` con `"default": "fanta-youpong"`; `npm run deploy` senza `--project` | `839ec4e` |
| BUG-019 | Medium | Script potevano scrivere in produzione per errore | `FYP_PROJECT_ID \|\| "fanta-youpong"` (2 script) e project ID cablato (2 script) | `839ec4e` |
| BUG-020 | Low | Test nuovi non eseguiti | `functions/package.json` elencava i file a mano | `839ec4e` |
| BUG-021 | Low | Ambiente dichiarato inaffidabile nel Profilo | Mostrava il define `FYP_ENV`, non il projectId reale | `4a07376` |
| BUG-022 | Blocker | **Beta debug-signed gia' installata su un telefono reale** | Conferma su hardware di BUG-002: la build del 18/07 sul OnePlus Nord era firmata `CN=Android Debug`, quindi non distribuibile su Play e non aggiornabile da una build firmata. Android ha rifiutato l'upgrade per cambio di firma | `4a07376` (fix); rilevato su device 19/07 |

---

## Difetti noti NON chiusi

Documentati, non dimenticati. Nessuno è bloccante per una beta interna a dati fittizi.

| BUG-ID | Severità | Titolo | Perché resta aperto |
|---|---|---|---|
| BUG-101 | High | Publish non atomica né versionata (DAT-01) | 6 ondate di commit indipendenti: un fallimento intermedio lascia dati misti. Scope ampio; con ≤10 tester la finestra è trascurabile |
| BUG-102 | Medium | Mutazione admin e audit non atomici (SEC-04) | `writeAudit` avviene dopo il commit; un fallimento lascia mutazioni non auditate. Serve un outbox |
| BUG-103 | Medium | Callable admin eseguono le fasi senza lease | `eseguiRicalcoloIntegrale` non passa da `claimPhase`. Rischio reale solo con più admin concorrenti |
| BUG-104 | Medium | `resetBeta full` orfana gli avatar in Storage | Cancella gli account in blocco senza passare dal trigger. Riguarda il reset ambiente |
| BUG-105 | Medium | Scoring simulato, non conforme al regolamento | Voti pseudocasuali. Decisione esplicita: beta dichiarata tecnica |
| BUG-106 | Medium | Nessuno spareggio a parità di punti (REG-03) | Il rank dipende solo dal punteggio. Serve la decisione di prodotto |
| BUG-107 | Low | Verifica email non bloccante | Decisione esplicita per questa beta; da riaprire per utenti finali |
| BUG-108 | Low | N+1 in `publish` e `calcolo` | 2–3 letture seriali per utente. Irrilevante a 10 tester, non a 300 |

---

## Modello per nuove segnalazioni

```text
BUG-ID:
Titolo:
Severità: Blocker / Critical / High / Medium / Low / Cosmetic
Priorità: P0 / P1 / P2 / P3
Area:
Versione app:            [Profilo → Versione, prima riga]
Commit:                  [Profilo → Versione, seconda riga]
Project ID:              [deve essere fanta-youpong-beta]
Dispositivo:
Versione Android:
Account utilizzato:      [alias, MAI email reale]
Precondizioni:
Passaggi per riprodurre:
Risultato attuale:
Risultato atteso:
Frequenza:
Screenshot o video:      [senza dati personali]
Log:                     [redatti]
Documenti Firestore:     [path/ID redatti]
Possibile causa:
File probabilmente coinvolti:
Workaround:
Stato: Nuovo / Confermato / In lavorazione / In verifica / Chiuso / Won't fix
```
