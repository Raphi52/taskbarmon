# Contrôle local par défaut. Seuls Sonde et Sonde480 interrogent Steam, en lecture seule.
# Publication refuse de certifier les démarches privées. Voir A-FAIRE-PAR-RAPHAEL.md.
param(
    [ValidateSet('Local','Reel','Sonde','Sonde480','Publication')][string]$Mode = 'Local',
    [string]$Distribution,
    [string]$DossierCatalogue = (Join-Path $PSScriptRoot '..\.outils\preparation-steam\caravane-en'),
    [string]$Godot = (Join-Path $PSScriptRoot '..\.outils\godot\Godot_v4.7.2-stable_win64_console.exe'),
    [string]$AppId,
    [string]$BaseHttps,
    [switch]$Tests
)
$ErrorActionPreference = 'Stop'
$racine = Split-Path $PSScriptRoot
$reel = $Mode -in 'Reel','Sonde','Publication'
trap {
    [Console]::Error.WriteLine("Contrôle refusé. $($_.Exception.Message) Publication interdite.")
    exit 1
}
function Refuser-Publication([string]$Motif) {
    [Console]::Error.WriteLine("PUBLICATION REFUSÉE. $Motif Voir steam\A-FAIRE-PAR-RAPHAEL.md.")
    exit 2
}

if ($reel -and (!$AppId -or $AppId -eq '480' -or !$BaseHttps)) {
    Refuser-Publication 'Fournir le vrai -AppId autorisé (480 est Spacewar), -BaseHttps publique et le catalogue Reel du même export.'
}
if (!$Distribution) { throw 'Préciser -Distribution avec le dossier à vérifier (en local : .\build\windows).' }
$Distribution = (Resolve-Path -LiteralPath $Distribution).Path
$Godot = (Resolve-Path -LiteralPath $Godot).Path
$DossierCatalogue = (Resolve-Path -LiteralPath $DossierCatalogue).Path
$catalogue = Join-Path $DossierCatalogue $(if ($reel) { 'itemdefs.json' } else { 'apercu.hors-ligne.json' })
$version = if ($reel) { 'Reel' } else { 'Apercu' }
# Le banc importe les polices et les images dont dépend le contrôle du catalogue.
if ($Tests) {
    $env:TASKBARMON_EXPORT = $Distribution
    & "$racine\lancer-tests.ps1" -Godot $Godot
    if ($LASTEXITCODE -ne 0) { throw 'Banc Godot en échec.' }
}
& "$PSScriptRoot\preparer-catalogue.ps1" -Mode $version -Dossier $DossierCatalogue -Godot $Godot -Verifier -AppId $AppId -BaseHttps $BaseHttps
if ($Tests) {
    & "$racine\tests\steam\verifier-catalogue.ps1" -Dossier $DossierCatalogue -Godot $Godot
    & "$racine\tests\verifier-legerete.ps1"
}
$projetImporte = if ($Tests) { $racine }
. "$PSScriptRoot\verifier-distribution.ps1"
Assert-Distribution -Distribution $Distribution -Godot $Godot -Catalogue $catalogue -ProjetImporte $projetImporte
Write-Output 'Contrôle local réussi. Aucun droit au marché démontré.'
if ($Mode -eq 'Publication') {
    Refuser-Publication 'Restent les preuves privées Valve, les images publiques, le schéma enregistré, les limites partagées, les échanges, le marché, les délais, la commission et les essais autorisés à deux comptes.'
}
if ($Mode -in 'Sonde','Sonde480') {
    $option = '--lecture'
    if (!$reel) { $option = '--spacewar'; $AppId = '480' }
    # Le moteur console exécute la sonde externe sur le PCK vérifié. Son extension
    # de diagnostic reste hors distribution, et aucun steam_appid.txt ne peut imposer 480.
    $probe = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ('Mon-lecture-' + [guid]::NewGuid().ToString('N')))
    $extension = "$racine\addons\godotsteam\win64\libgodotsteam.windows.template_debug.x86_64.dll"
    Copy-Item -LiteralPath $Godot,($Godot -replace '_console.exe$','.exe'),$extension,"$Distribution\steam_api64.dll" -Destination $probe.FullName
    $moteur = Join-Path $probe.FullName (Split-Path $Godot -Leaf)
    $script = Join-Path $racine 'tests\steam\sonde_steam.gd'
    # Ne pas transmettre les sorties natives de Steam (identifiants possibles).
    Push-Location -LiteralPath $probe.FullName
    try {
        $ErrorActionPreference = 'Continue'
        $journal = & $moteur --headless --main-pack "$Distribution\TaskbarMon.pck" -s $script -- --sans-steam $option $AppId res://steam/itemdefs.json 2>&1 |
            ForEach-Object { "$_" }
        $code = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = 'Stop'
        Pop-Location
    }
    $bilan = @($journal -cmatch '^SONDE ')
    $bilan | Write-Output
    if ($code -ne 0 -or $bilan.Count -ne 1 -or $bilan[0] -cnotmatch '^SONDE OK ' -or
        $journal -match '^\s*(SCRIPT ERROR|ERROR):|already initialized') { throw 'Sonde Steam non confirmée.' }
}
exit 0
