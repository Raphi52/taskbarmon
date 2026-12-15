# Test d'intégration sans écran. Il met réellement à jour build\windows deux fois.
param([string]$Godot = (Join-Path $PSScriptRoot '..\.outils\godot\Godot_v4.7.2-stable_win64_console.exe'))
$ErrorActionPreference = 'Stop'
$racine = Split-Path $PSScriptRoot
$build = Join-Path $racine 'build'
$jeu = Join-Path $build 'windows'
$paquet = Join-Path $jeu 'TaskbarMon.pck'

function Invoke-ExportTeste([int]$Code, [string[]]$Options) {
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$racine\exporter.ps1" -Godot $Godot @Options
    if ($LASTEXITCODE -ne $Code) { throw "Export terminé en code $LASTEXITCODE au lieu de $Code." }
}

$autres = @()
if (Test-Path -LiteralPath $build) {
    $autres = @(Get-ChildItem -LiteralPath $build -Directory -Force |
        Where-Object { $_.Name -ne 'windows' } | Select-Object -ExpandProperty Name)
}
Invoke-ExportTeste 0
$date = (Get-Item -LiteralPath $paquet).LastWriteTimeUtc
Invoke-ExportTeste 0
if ((Get-Item -LiteralPath $paquet).LastWriteTimeUtc -le $date) { throw 'Paquet non renouvelé.' }

# Une erreur de préparation doit laisser le jeu en place, sans dossier de secours à nettoyer.
$avant = @(Get-ChildItem -LiteralPath $jeu -Force | Get-FileHash)
Invoke-ExportTeste 1 @('-DossierCatalogue', (Join-Path $build 'catalogue-invalide'))
Invoke-ExportTeste 1 @('-Sortie', (Join-Path $build 'autre-version'))
$apres = @(Get-ChildItem -LiteralPath $jeu -Force | Get-FileHash)
if ($avant.Count -ne 5 -or (Compare-Object $avant $apres -Property Path,Hash)) {
    throw 'La version jouable a changé après un échec.'
}
$dossiers = @(Get-ChildItem -LiteralPath $build -Directory -Force | Select-Object -ExpandProperty Name)
if (Compare-Object ($autres + 'windows') $dossiers) { throw 'Un dossier supplémentaire subsiste.' }
Write-Output 'Deux mises à jour au même endroit, deux refus attendus, cinq fichiers intacts.'
exit 0
