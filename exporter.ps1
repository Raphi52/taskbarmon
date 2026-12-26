# Met à jour build\windows après préparation et contrôle du nouvel export.
#   TaskbarMon.exe + TaskbarMon.pck : le jeu exporté par Godot 4.7.2 (préréglage « Windows » d'export_presets.cfg,
#     modèle d'export officiel « release ») ;
#   sonde_plein_ecran.exe : la sonde du plein écran (natif\), que scripts\plein_ecran.gd cherche à côté de l'exe ;
#   GodotSteam : libgodotsteam.windows.template_release.x86_64.dll + steam_api64.dll,
#     posés par l'export de Godot (addons\godotsteam\godotsteam.gdextension).
#   Jamais steam_appid.txt : lancé par Steam, le jeu reçoit son AppID de Steam (steam\LISEZMOI.md).
# Modèles d'export : .outils\export_templates\4.7.2.stable\ (ignoré par git). Au premier passage, ils sont tirés de
# l'archive officielle de la page des versions de Godot (https://github.com/godotengine/godot/releases/tag/4.7.2-stable),
# vérifiée par le SHA-512 publié au même endroit (SHA512-SUMS.txt), puis l'archive (1,3 Go) est effacée.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File exporter.ps1 [-Godot <Godot_..._console.exe>]
# -Sortie hors build : dossier neuf sous %TEMP% pour un essai, ou destination séparée en mode Reel.
# Code de sortie : 0 = dossier complet ; 1 = échec (message sur la sortie d'erreur) ; 2 = Godot introuvable.
param(
  [string]$Godot = (Join-Path $PSScriptRoot '.outils\godot\Godot_v4.7.2-stable_win64_console.exe'),
  [string]$Sortie = (Join-Path $PSScriptRoot 'build\windows'),
  [ValidateSet('Apercu','Reel')][string]$Mode = 'Apercu',
  [string]$AppId,
  [string]$BaseHttps,
  [string]$DossierCatalogue = (Join-Path $PSScriptRoot '.outils\preparation-steam\caravane-en')
)
if (-not (Test-Path -LiteralPath $Godot -PathType Leaf)) {
  [Console]::Error.WriteLine("Godot introuvable : $Godot (Godot 4.7.2 portable attendu dans .outils\godot\, voir AGENTS.md).")
  exit 2
}
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
trap { [Console]::Error.WriteLine("Export en échec : $($_.Exception.Message)"); exit 1 }

$Version = '4.7.2.stable'
$Publication = 'https://github.com/godotengine/godot/releases/download/4.7.2-stable'
$NomArchive = 'Godot_v4.7.2-stable_export_templates.tpz'
# Le même chemin que custom_template/release d'export_presets.cfg (relatif au projet).
$Godot = (Resolve-Path -LiteralPath $Godot).Path
$Modeles = Join-Path $PSScriptRoot ".outils\export_templates\$Version"
$portables = Join-Path (Split-Path (Split-Path $Godot)) "export_templates\$Version"
if (Test-Path -LiteralPath "$portables\windows_release_x86_64.exe" -PathType Leaf) { $Modeles = $portables }
$Modele = Join-Path $Modeles 'windows_release_x86_64.exe'
# %TEMP% peut utiliser le nom court Windows (8.3). Comparer les deux chemins
# sous la même forme avant de vérifier les limites de build et du dossier temporaire.
$Sortie = [IO.Path]::GetFullPath($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Sortie)).TrimEnd('\')
$build = Join-Path $PSScriptRoot 'build'
$local = $Sortie -eq (Join-Path $build 'windows')
if (!$local -and ($Sortie -eq $build -or $Sortie.StartsWith("$build\", 'OrdinalIgnoreCase'))) {
    throw 'Seul build\windows est réservé au jeu. Relancer sans -Sortie.'
}
if ($Mode -eq 'Reel' -and $local) { throw 'Préciser une -Sortie distincte pour le catalogue réel.' }
if (!$local -and $Mode -eq 'Apercu' -and !$Sortie.StartsWith([IO.Path]::GetTempPath(), 'OrdinalIgnoreCase')) {
    throw 'Relancer sans -Sortie pour mettre à jour build\windows. Réserver les essais séparés à %TEMP%.'
}
if (!$local -and (Test-Path -LiteralPath $Sortie)) { throw "Sortie séparée déjà présente : $Sortie." }

. "$PSScriptRoot\steam\verifier-distribution.ps1"

# 1. Modèle d'export officiel.
if (-not (Test-Path -LiteralPath $Modele -PathType Leaf)) {
  $telechargements = Join-Path $PSScriptRoot '.outils\telechargements'
  New-Item -ItemType Directory -Force -Path $telechargements, $Modeles | Out-Null
  $archive = Join-Path $telechargements $NomArchive
  $sommes = (Invoke-WebRequest -UseBasicParsing -Uri "$Publication/SHA512-SUMS.txt").Content
  if ($sommes -is [byte[]]) { $sommes = [Text.Encoding]::ASCII.GetString($sommes) }
  $ligne = @($sommes -split "`n" | Where-Object { $_ -match "^\s*([0-9a-fA-F]{128})\s+\*?$([regex]::Escape($NomArchive))\s*$" })
  if ($ligne.Count -ne 1) { throw "SHA512-SUMS.txt de $Publication ne donne pas l'empreinte de $NomArchive." }
  $attendu = ([regex]::Match($ligne[0], '[0-9a-fA-F]{128}').Value).ToLowerInvariant()
  $deja = (Test-Path -LiteralPath $archive -PathType Leaf) -and
    ((Get-FileHash -LiteralPath $archive -Algorithm SHA512).Hash.ToLowerInvariant() -eq $attendu)
  if (-not $deja) {
    Write-Output "Téléchargement des modèles d'export : $Publication/$NomArchive (1,3 Go)..."
    & curl.exe -fsSL --retry 3 -o $archive "$Publication/$NomArchive"
    if ($LASTEXITCODE -ne 0) { throw "téléchargement de $NomArchive impossible (curl, code $LASTEXITCODE)." }
    $obtenu = (Get-FileHash -LiteralPath $archive -Algorithm SHA512).Hash.ToLowerInvariant()
    if ($obtenu -ne $attendu) {
      Remove-Item -LiteralPath $archive -Force
      throw "empreinte SHA-512 de $NomArchive différente de SHA512-SUMS.txt : archive refusée et effacée."
    }
  }
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $zip = [IO.Compression.ZipFile]::OpenRead($archive)
  try {
    foreach ($nom in @('version.txt', 'windows_release_x86_64.exe')) {
      $entree = $zip.GetEntry("templates/$nom")
      if ($null -eq $entree) { throw "$NomArchive n'a pas templates/$nom." }
      [IO.Compression.ZipFileExtensions]::ExtractToFile($entree, (Join-Path $Modeles $nom), $true)
    }
  } finally {
    $zip.Dispose()
  }
  $versionLue = (Get-Content -LiteralPath (Join-Path $Modeles 'version.txt') -Raw).Trim()
  if ($versionLue -ne $Version) { throw "les modèles d'export sont en version « $versionLue », pas $Version." }
  Remove-Item -LiteralPath $archive -Force
  Write-Output "Modèle d'export prêt : $Modele"
}

# 2. Préparer sur le même volume pour installer le dossier complet par renommage.
# Le dossier de travail exclusif empêche deux exports de se remplacer en cours de route.
$parentSortie = Split-Path -Parent $Sortie
[void][IO.Directory]::CreateDirectory($parentSortie)
if ($local -and ((Get-Item -LiteralPath $parentSortie -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    throw 'Le dossier build ne doit pas être redirigé.'
}
$travail = Join-Path $parentSortie ('.' + (Split-Path -Leaf $Sortie) + '.en-cours')
$copie = Join-Path $travail 'projet'
$nouveau = Join-Path $travail 'nouveau'
$ancien = Join-Path $travail 'precedent'
$installe = $false
$cree = New-Item -ItemType Directory -Path $travail
try {
    New-Item -ItemType Directory -Path "$copie\steam" | Out-Null
    & "$PSScriptRoot\steam\preparer-catalogue.ps1" -Mode $Mode -AppId $AppId -BaseHttps $BaseHttps `
        -Dossier $DossierCatalogue -Godot $Godot -SortieJeu "$copie\steam\itemdefs.json"
    # Ne pas importer de fichiers personnels ou d'essais placés à côté des sources.
    # Lire les contenus actuels, y compris les changements locaux des fichiers suivis.
    $entrees = git -C $PSScriptRoot -c core.quotepath=false ls-files -- project.godot export_presets.cfg addons/godotsteam assets/polices donnees scenes scripts traductions `
        'assets/caravane/*.png' 'assets/caravane/*.png.import' 'assets/competences/*.png' 'assets/competences/*.png.import' `
        'assets/interface/*.png' 'assets/interface/*.png.import' 'assets/paysages/*.png' 'assets/paysages/*.png.import' 'assets/village/*.png' 'assets/village/*.png.import' `
        'assets/cosmetiques/*.png' 'assets/cosmetiques/*.png.import' `
        'assets/objets/*.png' 'assets/objets/*.png.import' `
        'assets/creatures/*/stade[12].png' 'assets/creatures/*/stade[12].png.import' `
        'assets/creatures/*/stade[12]-v[1-3].png' 'assets/creatures/*/stade[12]-v[1-3].png.import' `
        'assets/creatures/*/stade[12]*-nu.png' 'assets/creatures/*/stade[12]*-nu.png.import'
    if ($LASTEXITCODE -ne 0 -or !$entrees) { throw 'Liste des ressources du projet introuvable.' }
    # Godot régénère silencieusement les UID et les réglages d'import absents.
    # Vérifier les paires dans la sélection Git avant le premier import.
    $selection = [Collections.Generic.HashSet[string]]::new([string[]]$entrees, [StringComparer]::Ordinal)
    foreach ($entree in $entrees) {
        if ($entree -notin @('addons/godotsteam/license.md', 'assets/polices/OFL.txt', 'assets/polices/OFL-nunito.txt') -and
            ($entree -match '/apercu_panneau\.' -or $entree -notmatch '\.(godot|cfg|gdextension|dll|uid|otf|ttf|import|json|tscn|gd|csv)$|^assets/.+\.png$')) { continue }
        $associe = switch -Regex -CaseSensitive ($entree) {
            '\.gd$' { "$entree.uid" }
            '\.png$' { "$entree.import" }
            '\.(gd\.uid|png\.import)$' { $entree.Substring(0, $entree.LastIndexOf('.')) }
        }
        if ($associe -and !$selection.Contains($associe)) { throw "Paire incomplète dans Git : $associe manque." }
        $source = Join-Path $PSScriptRoot $entree
        $parent = Split-Path (Join-Path $copie $entree)
        [void][IO.Directory]::CreateDirectory($parent)
        Copy-Item -LiteralPath $source -Destination $parent
    }
    $modelesCopie = New-Item -ItemType Directory -Path "$copie\.outils\export_templates\$Version"
    Copy-Item -LiteralPath $Modele -Destination $modelesCopie

    function Invoke-GodotExport([string[]]$Options) {
        $ErrorActionPreference = 'Continue'
        $journal = & $Godot --headless --path $copie @Options 2>&1 | ForEach-Object { "$_" }
        $code = $LASTEXITCODE
        if ($code -ne 0 -or ($journal -match '^\s*(SCRIPT ERROR|ERROR):')) {
            $journal | Write-Output
            throw "Échec de Godot $($Options[0]) (code $code)."
        }
    }

    Invoke-GodotExport @('--import')
    New-Item -ItemType Directory -Path $nouveau | Out-Null
    Invoke-GodotExport @('--export-release', 'Windows', (Join-Path $nouveau 'TaskbarMon.exe'))
    Copy-Item -LiteralPath "$PSScriptRoot\natif\sonde_plein_ecran.exe" -Destination $nouveau
    Assert-Distribution -Distribution $nouveau -Godot $Godot `
        -Catalogue "$copie\steam\itemdefs.json" -ProjetImporte $copie

    # 3. Ne retirer que la version locale reconnue, jamais une sortie externe ou un jeu ouvert.
    if ($local -and (Test-Path -LiteralPath $Sortie)) {
        Assert-DossierWindows $Sortie
        $exe = Join-Path $Sortie 'TaskbarMon.exe'
        if ([Diagnostics.Process]::GetProcessesByName('TaskbarMon') | Where-Object { $_.Path -eq $exe }) {
            throw 'Fermer Taskbar Mon avant de le mettre à jour. La version en cours est intacte.'
        }
        [IO.Directory]::Move($Sortie, $ancien)
    }
    try {
        [IO.Directory]::Move($nouveau, $Sortie)
    } catch {
        if (Test-Path -LiteralPath $ancien) { [IO.Directory]::Move($ancien, $Sortie) }
        throw
    }
    $installe = $true
} finally {
    # Si la restauration elle-même échoue, conserver l'ancienne version à son emplacement de secours.
    if (!$installe -and (Test-Path -LiteralPath $ancien)) {
        Write-Warning "Version précédente conservée dans $ancien."
    } elseif ($cree.FullName -eq $travail -and (Split-Path -Parent $travail) -eq $parentSortie) {
        Remove-Item -LiteralPath $travail -Recurse -Force
    }
}
Write-Output "Export Windows local ($Mode) : $Sortie\TaskbarMon.exe"
exit 0
