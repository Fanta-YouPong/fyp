# Test run — beta tecnica interna

**Build:** `0.1.0-beta` (versionCode 2) · **Commit FYP:** `53be20a` · **Commit GestFYP:** `a9b8b39`
**Project ID atteso:** `fanta-youpong-beta` · **Ambiente:** beta

---

## Parte A — Test automatici · ESEGUITI

| # | Comando | Directory | Atteso | Risultato | Esito |
|---|---|---|---|---|---|
| A1 | `flutter analyze` | fyp | 0 issue | 0 issue | **PASS** |
| A2 | `flutter test` | fyp | tutti verdi | 251/251 | **PASS** |
| A3 | `node --test tool/beta_fixtures/` | fyp | tutti verdi | 70/70 | **PASS** |
| A4 | `npm run lint` | gestfyp/functions | 0 errori | 0 errori | **PASS** |
| A5 | `npm test` | gestfyp/functions | tutti verdi | 147/147 | **PASS** |
| A6 | `npm run test:emulator` | gestfyp/functions | tutti verdi | 62/62 | **PASS** |
| A7 | `flutter build apk --release --flavor beta` | fyp | APK firmato | 56.6 MB | **PASS** |
| A8 | `flutter build appbundle --release --flavor beta` | fyp | AAB firmato | 57.3 MB | **PASS** |
| A9 | `apksigner verify --print-certs` | fyp | non debug | `CN=FantaYouPong` | **PASS** |
| A10 | Build release **senza** keystore | fyp | deve fallire | fallita con messaggio esplicito | **PASS** |

Totale: **530 test automatici, 0 fallimenti, 0 flaky.**

---

## Parte B — Smoke P0 su device · NON ESEGUITI

`adb devices -l` non ha restituito alcun dispositivo durante l'esecuzione. **Nessuno di questi casi può essere dichiarato superato per analisi statica o su emulatore.**

| ID | Titolo | Precondizioni | Risultato | Esito |
|---|---|---|---|---|
| SMK-01 | Installazione e bootstrap beta | APK firmato, device autorizzato | Da compilare | **Non eseguito** |
| SMK-02 | Registrazione minima | email di test nuova | Da compilare | **Non eseguito** |
| SMK-03 | Onboarding e Home | SMK-02 completato | Da compilare | **Non eseguito** |
| SMK-04 | Navigazione principale | autenticato | Da compilare | **Non eseguito** |
| SMK-05 | Mercato caricabile | mercato aperto, listino popolato | Da compilare | **Non eseguito** |
| SMK-06 | Completamento rosa 3/7/10/5 | budget compatibile | Da compilare | **Non eseguito** |
| SMK-07 | Formazione e salvataggio | rosa completa, finestra aperta | Da compilare | **Non eseguito** |
| SMK-08 | Classifica e dettaglio | almeno una giornata calcolata | Da compilare | **Non eseguito** |
| SMK-09 | Logout/login e persistenza | account con lineup | Da compilare | **Non eseguito** |
| SMK-10 | Offline e recupero | app aperta | Da compilare | **Non eseguito** |

### Casi di regressione mirati ai fix di questo ciclo

Da eseguire sullo stesso device, dopo gli smoke.

| ID | Verifica | Difetto coperto |
|---|---|---|
| REG-A | Profilo → Versione mostra `ambiente beta`, `progetto fanta-youpong-beta`, commit `53be20a` | BUG-003, BUG-021 |
| REG-B | Completa la rosa, riapri il Mercato, salva una bozza, **chiudi l'app di forza**, riapri: la rosa deve risultare ancora completata | BUG-005, BUG-008 |
| REG-C | Modifica la rosa e conferma di nuovo: l'idoneità non deve cambiare | BUG-005 |
| REG-D | Con rete disattivata usa "Salva ed esci": **non** deve uscire, deve mostrare l'errore | BUG-007 |
| REG-E | Durante il salvataggio della formazione prova a spostare un giocatore: deve essere ignorato | BUG-009 |
| REG-F | Il riepilogo dopo il salvataggio mostra la formazione realmente salvata | BUG-009 |
| REG-G | Da un secondo account, il dettaglio in classifica non deve mostrare la formazione corrente altrui pre-deadline | BUG-015 |

---

## Parte C — Scheda ambiente device

Da compilare al momento del collaudo.

```text
Modello:
Versione Android:
Risoluzione:
Seriale (parziale):
Modalità: release firmata
Build: 0.1.0-beta (versionCode 2)
Commit: 53be20a
Project ID confermato a schermo:
Data/ora:
Account alias usati:
```

---

## Parte D — Come completare il gate

Prerequisito: un Android fisico con cavo dati e debug USB attivo.

```powershell
$adb = 'C:\Users\gabri\AppData\Local\Android\sdk\platform-tools\adb.exe'
& $adb devices -l
```

Atteso: una riga con stato `device`. Se leggi `unauthorized`, sblocca lo schermo e accetta il popup RSA.

```powershell
& $adb install -r build\app\outputs\flutter-apk\app-beta-release.apk
```

**Prima di qualunque login o scrittura:** aprire l'app, andare in **Profilo → Versione** e verificare che il progetto sia `fanta-youpong-beta`. Se non lo è, fermarsi e non autenticarsi.

Poi eseguire SMK-01..10 e REG-A..G, compilando "Risultato" ed "Esito" per ciascuno.

---

## Esito complessivo

**Parte A: superata.** **Parte B: non eseguita.**

`BLK-08` resta **aperto**. Il verdetto sulla distribuzione è **NO-GO** finché la Parte B non è eseguita su hardware reale: nessuna quantità di test automatici la sostituisce.
