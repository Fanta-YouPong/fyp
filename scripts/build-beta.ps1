<#
.SYNOPSIS
    Costruisce la beta Android (com.mav.fyp.beta, progetto fanta-youpong-beta)
    con targa di commit, host degli App Links e firma fail-closed.

.DESCRIPTION
    Involucro di build-release.ps1 con `-Flavor beta`: tutta la logica — e la
    storia dei difetti che l'ha resa necessaria — sta là. Questo file esiste
    perché il comando da digitare non contenga il flavor: un flavor sbagliato
    era il difetto BLK-02 (app marchiata "FYP Beta" che scriveva in produzione).

.PARAMETER Bundle
    Costruisce anche l'App Bundle (.aab).

.PARAMETER AllowDirty
    Build con modifiche non committate, targa `<sha>-dirty`. Non distribuibile.

.PARAMETER SkipClean
    Salta `flutter clean`. Solo per iterazioni locali: rischio di payload
    Dart stantio. Mai per un artefatto destinato ai tester.

.PARAMETER AppLinkHost
    Host degli App Links (`-PfypAppLinkHost`). Predefinito `fantayoupong.it`.

.EXAMPLE
    .\scripts\build-beta.ps1
    .\scripts\build-beta.ps1 -Bundle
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
    -Flavor beta `
    -AppLinkHost $AppLinkHost `
    -Bundle:$Bundle `
    -AllowDirty:$AllowDirty `
    -SkipClean:$SkipClean
