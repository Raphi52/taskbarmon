# Banc de tests de Taskbar Mon, sans écran (Godot --headless).
# Joue tests\**\test_*.gd (voir tests\lanceur_tests.gd et tests\cas_de_test.gd).
# Code de sortie : 0 = vert ; 1 = un test raté ou une erreur de script ; 2 = Godot introuvable.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File lancer-tests.ps1 [-Godot <Godot_..._console.exe>] [-Cible tests/jeu/test_sauvegarde.gd] [-- --sans-steam]
# « -- --sans-steam » est accepté et sans effet : le banc joue toujours sans le vrai Steam, de lui-même
# (tests\lanceur_tests.gd ; tests\steam\test_service_steam.gd le vérifie, d'où l'argument non transmis au jeu).
# Arguments lus à la main : avec un param() « --sans-steam » devenait le chemin de Godot (code 2), et un script
# avancé refuse « -- » sous powershell -File (mesuré le 2026-12-14).
$Godot = $null
$cible = @()
for ($i = 0; $i -lt $args.Count; $i++) {
  if ($args[$i] -eq '-Godot' -and $i + 1 -lt $args.Count) { $i++; $Godot = [string]$args[$i] }
  elseif ($args[$i] -eq '-Cible' -and $i + 1 -lt $args.Count -and !$cible.Count) {
    $i++
    $cible = @('--', ([string]$args[$i]).Replace('\','/') -replace '^\./','')
  }
  elseif ($args[$i] -notin @('--', '--sans-steam')) {
    [Console]::Error.WriteLine("Argument inconnu : $($args[$i]) (attendus : -Godot <exe>, -Cible <test.gd>, -- --sans-steam).")
    exit 2
  }
}
if ($null -eq $Godot) {
  $portable = '.outils\godot\Godot_v4.7.2-stable_win64_console.exe'
  $Godot = Join-Path $PSScriptRoot $portable
  # Git ne copie pas .outils dans les copies de travail. Seul le moteur est partagé.
  if (-not (Test-Path -LiteralPath $Godot -PathType Leaf) -and
      (Test-Path -LiteralPath (Join-Path $PSScriptRoot '.git') -PathType Leaf) -and
      (Get-Command git -CommandType Application -ErrorAction SilentlyContinue)) {
    $commun = git -C $PSScriptRoot rev-parse --path-format=absolute --git-common-dir
    if ($LASTEXITCODE -eq 0 -and (Split-Path -Leaf $commun) -eq '.git') {
      $Godot = Join-Path (Split-Path -Parent $commun) $portable
    }
  }
}
if (-not (Test-Path -LiteralPath $Godot -PathType Leaf)) {
  [Console]::Error.WriteLine("Godot introuvable : $Godot (Godot 4.7.2 portable attendu dans .outils\godot\, voir AGENTS.md).")
  exit 2
}
# Les sorties d'erreur de Godot sont lues comme du texte, pas comme des exceptions PowerShell.
$ErrorActionPreference = 'Continue'

# Import d'abord : il tient à jour .godot\ (classes nommées, ressources importées) sans ouvrir de fenêtre.
$import = & $Godot --headless --path $PSScriptRoot --import 2>&1 | ForEach-Object { "$_" }
if ($LASTEXITCODE -ne 0 -or $import -match '^\s*(SCRIPT ERROR|ERROR):') {
  $import | Write-Output
  [Console]::Error.WriteLine("Import Godot en échec (code $LASTEXITCODE).")
  exit 1
}

# Deux copies de travail lancées en même temps ne doivent pas se partager user://tests.
$itineraire = $env:APPDATA
$local = $env:LOCALAPPDATA
try {
  $profil = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ('Mon-banc-' + [guid]::NewGuid().ToString('N'))) -ErrorAction Stop
  $env:APPDATA = $env:LOCALAPPDATA = $profil.FullName
  $sortie = & $Godot --headless --path $PSScriptRoot -s res://tests/lanceur_tests.gd @cible 2>&1 | ForEach-Object { "$_" }
  $code = $LASTEXITCODE
} finally {
  $env:APPDATA = $itineraire
  $env:LOCALAPPDATA = $local
}
$sortie | Write-Output
# Une erreur de script interrompt un test sans le marquer raté : elle fait échouer le banc.
$erreurs = @($sortie | Where-Object { $_ -match '^\s*(SCRIPT ERROR|ERROR):' })
if ($code -eq 0 -and $erreurs.Count -gt 0) {
  Write-Output "BANC : $($erreurs.Count) erreur(s) de script ou du moteur pendant les tests."
  $code = 1
}
if ($code -eq 0 -and !($sortie -match '^BANC : [1-9][0-9]* ')) {
  [Console]::Error.WriteLine('Banc interrompu avant le bilan des tests.')
  $code = 1
}
exit $code
