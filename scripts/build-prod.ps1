<#
.SYNOPSIS
    Costruisce la release di PRODUZIONE Android (com.mav.fyp, progetto
    fanta-youpong) con targa di commit, host degli App Links e firma
    fail-closed. È l'artefatto che va su Play Console.

.DESCRIPTION
    Involucro di build-release.ps1 con `-Flavor prod`: tutta la logica — e la
    storia dei difetti che l'ha resa necessaria — sta là. Questo file esiste
    perché il comando da digitare non contenga il flavor: `--flavor` e
    `--dart-define=FYP_ENV` devono coincidere e qui derivano da un solo punto.

    Per Play Console serve l'App Bundle: `-Bundle`. L'APK viene costruito
    comunque, perché è quello che si installa a mano con adb per verificare
    firma e payload prima di caricare.

.PARAMETER Bundle
    Costruisce anche l'App Bundle (.aab) in
    build/app/outputs/bundle/prodRelease/app-prod-release.aab.

.PARAMETER AllowDirty
    Build con modifiche non committate, targa `<sha>-dirty`. Non distribuibile.

.PARAMETER SkipClean
    Salta `flutter clean`. Solo per iterazioni locali: rischio di payload
    Dart stantio. Mai per un artefatto destinato allo store.

.PARAMETER AppLinkHost
    Host degli App Links (`-PfypAppLinkHost`). Predefinito `fantayoupong.it`.

.EXAMPLE
    .\scripts\build-prod.ps1 -Bundle
#>
[CmdletBinding()]
param(
    [switch]$Bundle,
    [switch]$AllowDirty,
    [switch]$SkipClean,
    [string]$AppLinkHost = 'fantayoupong.it'
)

$ErrorActionPreference = 'Stop'

& (Join-Path $PSScriptRoot 'build-release.ps1') `
    -Flavor prod `
    -AppLinkHost $AppLinkHost `
    -Bundle:$Bundle `
    -AllowDirty:$AllowDirty `
    -SkipClean:$SkipClean
