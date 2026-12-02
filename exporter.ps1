# Fabrique la version à distribuer de Taskbar Mon dans build\windows\ (ignoré par git) :
#   TaskbarMon.exe + TaskbarMon.pck : le jeu exporté par Godot 4.7.2 (préréglage « Windows » d'export_presets.cfg,
#     modèle d'export officiel « release ») ;
#   sonde_plein_ecran.exe : la sonde du plein écran (natif\), que scripts\plein_ecran.gd cherche à côté de l'exe ;
#   GodotSteam (si addons\godotsteam existe) : libgodotsteam.windows.template_release.x86_64.dll + steam_api64.dll,
#     posés par l'export de Godot (addons\godotsteam\godotsteam.gdextension).
#   Jamais steam_appid.txt : lancé par Steam, le jeu reçoit son AppID de Steam (steam\LISEZMOI.md).
# Modèles d'export : .outils\export_templates\4.7.2.stable\ (ignoré par git). Au premier passage, ils sont tirés de
# l'archive officielle de la page des versions de Godot (https://github.com/godotengine/godot/releases/tag/4.7.2-stable),
# vérifiée par le SHA-512 publié au même endroit (SHA512-SUMS.txt), puis l'archive (1,3 Go) est effacée.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File exporter.ps1 [-Godot <Godot_..._console.exe>]
# Code de sortie : 0 = dossier complet ; 1 = échec (message sur la sortie d'erreur) ; 2 = Godot introuvable.
param(
  [string]$Godot = (Join-Path $PSScriptRoot '.outils\godot\Godot_v4.7.2-stable_win64_console.exe')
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
$Modeles = Join-Path $PSScriptRoot ".outils\export_templates\$Version"
$Modele = Join-Path $Modeles 'windows_release_x86_64.exe'
$Sortie = Join-Path $PSScriptRoot 'build\windows'
$Exe = Join-Path $Sortie 'TaskbarMon.exe'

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

# 2. Import (sans fenêtre) : les images et données ajoutées depuis le dernier passage partent dans l'export.
$ErrorActionPreference = 'Continue'
& $Godot --headless --path $PSScriptRoot --import 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) { [Console]::Error.WriteLine("Import Godot en échec (code $LASTEXITCODE)."); exit 1 }

# 3. Dossier neuf : rien d'un export précédent ne reste (un ancien steam_appid.txt, une sonde périmée).
$ErrorActionPreference = 'Stop'
if (Test-Path -LiteralPath $Sortie) { Remove-Item -LiteralPath $Sortie -Recurse -Force }
New-Item -ItemType Directory -Force -Path $Sortie | Out-Null
# Godot n'importe rien de build\ (sinon il verrait l'export comme une partie du projet).
New-Item -ItemType File -Force -Path (Join-Path $PSScriptRoot 'build\.gdignore') | Out-Null

# 4. Export par Godot (préréglage « Windows »).
$ErrorActionPreference = 'Continue'
$journal = & $Godot --headless --path $PSScriptRoot --export-release 'Windows' $Exe 2>&1 | ForEach-Object { "$_" }
$codeGodot = $LASTEXITCODE
$erreurs = @($journal | Where-Object { $_ -match '^\s*(SCRIPT ERROR|ERROR):' })
if ($codeGodot -ne 0 -or $erreurs.Count -gt 0) {
  $journal | Write-Output
  [Console]::Error.WriteLine("Export Godot en échec (code $codeGodot, $($erreurs.Count) erreur(s)).")
  exit 1
}
$ErrorActionPreference = 'Stop'

# 5. Ce que l'export de Godot ne pose pas : la sonde du plein écran.
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'natif\sonde_plein_ecran.exe') -Destination $Sortie

# 6. Dossier complet ?
$requis = @('TaskbarMon.exe', 'TaskbarMon.pck', 'sonde_plein_ecran.exe')
if (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'addons\godotsteam') -PathType Container) {
  $requis += @('libgodotsteam.windows.template_release.x86_64.dll', 'steam_api64.dll')
}
$manquants = @($requis | Where-Object { -not (Test-Path -LiteralPath (Join-Path $Sortie $_) -PathType Leaf) })
if ($manquants.Count -gt 0) {
  [Console]::Error.WriteLine("Dossier incomplet ($Sortie), il manque : $($manquants -join ', ').")
  exit 1
}
if (Test-Path -LiteralPath (Join-Path $Sortie 'steam_appid.txt')) {
  [Console]::Error.WriteLine("steam_appid.txt ne doit pas être livré (steam\LISEZMOI.md).")
  exit 1
}
Get-ChildItem -LiteralPath $Sortie -File | ForEach-Object { Write-Output ("  {0,-52} {1,12} octets" -f $_.Name, $_.Length) }
Write-Output "Version à distribuer prête : $Sortie"
exit 0
