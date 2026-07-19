# Runbook di rollback — beta tecnica interna

Scopo: tornare a uno stato noto e sicuro senza toccare produzione.

**Regola che non ha eccezioni:** ogni comando Firebase porta `--project fanta-youpong-beta`. Se un comando mostra un project ID diverso, **fermarsi immediatamente**.

---

## 0. Prima di qualunque intervento

```powershell
# Dove sono e cosa sto guardando
firebase projects:list
firebase use --project fanta-youpong-beta

# Stato dei due repository
git -C C:\Users\gabri\FYPUSer\fyp-main\fyp-main rev-parse HEAD
git -C C:\Users\gabri\FYP2.0\gestfyp rev-parse HEAD
```

Annotare i due SHA **prima** di modificare qualsiasi cosa: senza di essi il rollback è cieco.

---

## 1. Rollback dell'app sul device

L'APK beta si installa accanto alla produzione (`com.mav.fyp.beta`), quindi non c'è nulla da salvare lato prod.

```powershell
$adb = 'C:\Users\gabri\AppData\Local\Android\sdk\platform-tools\adb.exe'

# Disinstalla la build in prova
& $adb -s <seriale> uninstall com.mav.fyp.beta

# Reinstalla una build precedente
& $adb -s <seriale> install -r <percorso-apk-precedente>
```

Se l'installazione fallisce con `INSTALL_FAILED_UPDATE_INCOMPATIBLE`, le due build hanno firme diverse: disinstallare prima, poi installare. Non aggirare il problema con una build debug — vanificherebbe il gate sulla firma.

---

## 2. Rollback del codice

I branch di lavoro non toccano `main` né `consolidation/design-ready`.

```powershell
# Client: tornare alla base
git -C ...\fyp-main\fyp-main checkout consolidation/design-ready

# Backend: idem
git -C ...\gestfyp checkout consolidation/design-ready
```

I branch `claude/beta-readiness-2026-07-20` e `claude/backend-beta-readiness-2026-07-20` restano intatti: nessun commit va perso.

**Da non fare:** `git reset --hard` su branch condivisi, `push --force`, o eliminare worktree altrui. Il worktree del redesign UI/UX (`C:\Users\gabri\FYPUSer\fyp-claude-ui`) è fuori da questo perimetro.

---

## 3. Rollback dei dati beta

**Non ancora eseguito alcun write live.** Se in futuro si semina l'ambiente beta:

### 3.1 Snapshot PRIMA

Il sistema di fixture ha già backup e restore, e rifiuta per costruzione qualsiasi progetto diverso da `fanta-youpong-beta`:

```powershell
cd C:\Users\gabri\FYPUSer\fyp-main\fyp-main
node tool/beta_fixtures/cli.js status
node tool/beta_fixtures/cli.js seed --dry-run   # SEMPRE prima
node tool/beta_fixtures/cli.js seed
```

Il backup finisce in `tool/beta_fixtures/.state/backup.json` (gitignorato).

### 3.2 Restore

```powershell
node tool/beta_fixtures/cli.js restore
node tool/beta_fixtures/cli.js status    # verificare il risultato
```

Il restore rifiuta di cancellare un utente Auth il cui UID è cambiato: è una protezione, non un errore da aggirare.

### 3.3 Reset completo dell'ambiente beta

`resetBeta` è una callable protetta lato server da `assertBetaProject`, che pretende un project ID che finisca in `-beta` **e** che coincida con `config/ops.betaProjectId`.

**Limite noto:** `resetBeta` in modalità `full` cancella gli account in blocco e non passa dal trigger `cleanupUserData`, quindi **lascia orfani gli avatar in Storage**. Dopo un reset full, verificare `profile_images/` e ripulire a mano.

---

## 4. Rollback di Rules e Functions

**Nessun deploy è stato eseguito.** Lo stato live non è stato modificato.

Se in futuro si distribuisce:

```powershell
# SEMPRE mostrare il diff prima
firebase deploy --only firestore:rules --project fanta-youpong-beta --dry-run

# Rollback: ridistribuire la versione precedente da un commit noto
git checkout <sha-precedente> -- firestore.rules
firebase deploy --only firestore:rules --project fanta-youpong-beta
```

Per le Functions, la console Firebase conserva le versioni precedenti; in alternativa ridistribuire dal commit annotato al punto 0.

**Verifica dopo ogni deploy:** confrontare l'hash di `firestore.rules` con quello in `beta-release-manifest.json`. Se non coincide, il live non è ciò che si crede.

---

## 5. Interruzione d'emergenza

Se compare un project ID diverso da `fanta-youpong-beta` in un punto qualsiasi:

1. **Interrompere subito** il comando in corso.
2. Non tentare di "sistemare" con un'altra scrittura.
3. Annotare comando esatto, output e ora.
4. Verificare in sola lettura cosa è stato toccato prima di decidere.

Una scrittura sbagliata su produzione non si ripara con un'altra scrittura fatta di fretta.

---

## 6. Cosa NON è reversibile

- la cancellazione di un account Auth (il trigger elimina profilo, subcollection, entry di classifica e avatar);
- un `resetBeta full` senza snapshot precedente;
- un `firebase deploy` senza aver annotato il commit di partenza.

Per ognuna di queste, lo snapshot **prima** è l'unica forma di rollback.
