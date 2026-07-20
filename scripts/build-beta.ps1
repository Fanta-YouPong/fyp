<#
.SYNOPSIS
    Costruisce la beta Android incidendo una targa di commit che non può mentire.

.DESCRIPTION
    Esiste per un difetto scoperto il 20/07/2026: gli APK beta contenevano
    codice Dart del 19 luglio, qualunque cosa venisse compilata.

    La compilazione Dart funzionava — produceva un `app.so` fresco in
    `.dart_tool/flutter_build/<hash>/` — ma la up-to-date check di Gradle
    considerava aggiornati i task di merge/strip delle librerie native e non
    ricopiava mai quel file: nell'APK finiva un `libapp.so` fermo al 19 luglio.
    L'artefatto era nuovo (zip di oggi, firma valida, versionCode giusto) con
    dentro codice vecchio. Nessun controllo su firma, package o versione lo
    rilevava, perché tutti quei metadati erano effettivamente aggiornati.

    Il sintomo è stato un "0.0 PT" in home, corretto a HEAD da 00d87ce ma
    ancora presente nel payload impacchettato, e uno GIT_SHA che dichiarava
    3a84e11 — hash pre-riscrittura del 19 luglio. Lo SHA non era "derivato"
    dal binario: era vecchio esattamente quanto il resto del payload, ed è
    stato l'unico indizio visibile del problema.

    Da qui le due misure, che rispondono a due bugie diverse:

    1. `flutter clean` prima di ogni release. Empiricamente non costa nulla
       (149s puliti contro 157s "incrementali"): quella cache non faceva
       risparmiare tempo, produceva solo artefatti sbagliati.

    2. Lettura e uso di GIT_SHA in un'operazione sola, e rifiuto di costruire
       su albero sporco. La procedura manuale li teneva in due comandi separati
       (`$sha = git rev-parse ...` e poi `flutter build ... GIT_SHA=$sha`),
       quindi una shell riusata poteva incidere una targa altrui. Non è stata
       la causa di questo incidente, ma è una seconda strada verso lo stesso
       esito: un binario che dichiara un commit che non contiene.

    Una targa che mente è peggio di nessuna targa. Senza, sai di non sapere;
    con una falsa, credi di sapere e cerchi nel posto sbagliato — qui è
    costato un'indagine su un difetto che nel codice non esisteva più.

    Stesso spirito fail-closed di `lib/core/constants/environment.dart`: là si
    è scelto di derivare l'ambiente dal `packageName` invece che da un secondo
    define, perché un define è omissibile. GIT_SHA era rimasto omissibile.

.PARAMETER SkipClean
    Salta `flutter clean`. Solo per iterazioni locali rapide: reintroduce il
    rischio di impacchettare un `libapp.so` stantio. Mai per un artefatto
    destinato ai tester.

.PARAMETER Bundle
    Costruisce anche l'App Bundle (.aab) oltre all'APK, con la stessa targa.

.PARAMETER AllowDirty
    Consente la build con modifiche non committate. La targa viene marcata
    `<sha>-dirty` per dichiarare che il binario NON corrisponde al commit.
    Un artefatto così non va distribuito ai tester: serve solo a provare in
    locale una modifica prima di committarla.

.EXAMPLE
    .\scripts\build-beta.ps1
    .\scripts\build-beta.ps1 -Bundle
#>
[CmdletBinding()]
param(
    [switch]$Bundle,
    [switch]$AllowDirty,
    [switch]$SkipClean
)

$ErrorActionPreference = 'Stop'

# La radice del repo, non la directory da cui l'utente ha lanciato lo script:
# `git status` e `flutter build` devono guardare lo stesso albero, altrimenti
# si ricrea per un'altra via la divergenza che questo script esiste per chiudere.
$RepoRoot = Split-Path -Parent $PSScriptRoot

# `flutter build` non prende un percorso di progetto: usa la directory corrente.
# Se non ci spostiamo, lanciarlo da altrove costruirebbe un ALTRO progetto con
# la targa di questo.
Push-Location $RepoRoot
try {
    # --- Firma: fail-closed prima di compilare -----------------------------
    # Senza key.properties la release fallisce comunque, ma dopo minuti di
    # compilazione. Meglio dirlo subito.
    if (-not (Test-Path 'android/key.properties')) {
        throw @'
android/key.properties assente: la build release non è firmabile.
Non esiste fallback alla chiave di debug — produrrebbe un artefatto
non distribuibile. Vedi TESTING.md, sezione "Build Android".
'@
    }

    # --- Stato dell'albero -------------------------------------------------
    $dirty = git -C $RepoRoot status --porcelain
    $isDirty = -not [string]::IsNullOrWhiteSpace($dirty)

    if ($isDirty -and -not $AllowDirty) {
        throw @"
Working tree sporco: la targa direbbe un commit che il binario non contiene.

$dirty
Committa le modifiche, oppure ripeti con -AllowDirty per una build
locale marcata '-dirty' (NON distribuibile ai tester).
"@
    }

    # --- La targa ----------------------------------------------------------
    # Letta qui e usata sotto senza passare da nessun'altra parte: è l'unico
    # punto in cui questo valore esiste.
    $sha = (git -C $RepoRoot rev-parse --short HEAD).Trim()
    if ($isDirty) { $sha = "$sha-dirty" }

    Write-Host ''
    Write-Host "  commit  : $sha"          -ForegroundColor Cyan
    Write-Host "  flavor  : beta  ->  com.mav.fyp.beta  ->  fanta-youpong-beta"
    Write-Host "  artefatti: build/app/outputs/flutter-apk/"
    if ($isDirty) {
        Write-Host '  ATTENZIONE: albero sporco, artefatto non distribuibile.' -ForegroundColor Yellow
    }
    Write-Host ''

    # --- Build -------------------------------------------------------------
    # `--flavor beta` e `--dart-define=FYP_ENV=beta` vanno sempre insieme: era
    # il difetto BLK-02. Qui non sono più a carico di chi digita il comando.
    $defines = @(
        '--dart-define=FYP_ENV=beta'
        "--dart-define=GIT_SHA=$sha"
    )

    # Senza questo, Gradle riusa un libapp.so gia' presente e l'APK esce nuovo
    # ma con dentro codice Dart vecchio. Vedi .DESCRIPTION: non e' un'ipotesi,
    # e' il difetto che ha reso necessario questo script.
    if (-not $SkipClean) {
        Write-Host 'Pulizia (impedisce di impacchettare un libapp.so stantio)...' -ForegroundColor Green
        flutter clean | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "flutter clean fallito (exit $LASTEXITCODE)." }
    }
    else {
        Write-Host '  -SkipClean: possibile payload Dart stantio. Non distribuire.' -ForegroundColor Yellow
    }

    Write-Host 'APK release...' -ForegroundColor Green
    flutter build apk --release --flavor beta @defines
    if ($LASTEXITCODE -ne 0) { throw "flutter build apk fallito (exit $LASTEXITCODE)." }

    if ($Bundle) {
        Write-Host 'App Bundle release...' -ForegroundColor Green
        flutter build appbundle --release --flavor beta @defines
        if ($LASTEXITCODE -ne 0) { throw "flutter build appbundle fallito (exit $LASTEXITCODE)." }
    }

    Write-Host ''
    Write-Host "Fatto. Targa incisa: $sha" -ForegroundColor Green
    Write-Host 'Verifica la firma prima di distribuire (TESTING.md).'
    Write-Host ''
}
finally {
    Pop-Location
}
