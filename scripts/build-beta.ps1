<#
.SYNOPSIS
    Costruisce la beta Android incidendo una targa di commit che non può mentire.

.DESCRIPTION
    La procedura manuale calcolava lo SHA in un comando e costruiva in un altro:

        $sha = git rev-parse --short HEAD
        flutter build apk ... --dart-define=GIT_SHA=$sha

    Fra i due passi non esisteva alcun legame. Bastava riusare una shell in cui
    `$sha` era stato impostato giorni prima — o incollare il secondo comando
    senza il primo — perché l'APK dichiarasse un commit che non conteneva.
    È successo davvero: una build post-migrazione dichiarava `3a84e11`, hash
    pre-riscrittura del 19 luglio. Il risultato è stato mezz'ora di indagine su
    un difetto ("0.0 PT") che nel codice a HEAD non esisteva più: la targa
    falsa indicava un commit dove quel difetto c'era ancora.

    Una targa che mente è peggio di nessuna targa. Senza, sai di non sapere;
    con una falsa, credi di sapere e cerchi nel posto sbagliato.

    Qui lettura e uso dello SHA sono un'operazione sola, quindi non possono
    divergere, e la build si rifiuta di partire su un albero sporco: con
    modifiche non committate la targa direbbe "commit X" mentre il binario
    è X + le modifiche, che è la stessa bugia per un'altra strada.

    Stesso spirito fail-closed di `lib/core/constants/environment.dart`: là si
    è scelto di derivare l'ambiente dal `packageName` invece che da un secondo
    define, perché un define è omissibile. GIT_SHA era rimasto omissibile.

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
    [switch]$AllowDirty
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
