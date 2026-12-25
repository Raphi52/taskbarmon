# Ouvre Taskbar Mon depuis les sources avec le Godot portable (.outils\godot\, voir AGENTS.md).
# La console reste ouverte et montre le journal du jeu ; Ctrl+C (ou fermer la console) arrête le jeu.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File lancer.ps1 [-Zones] [-Demo] [-Godot <Godot_..._console.exe>]
#   -Zones : la bande se teinte en jaune, pour voir les zones qui gardent les clics (le reste les laisse passer).
#   -Demo  : mode démo (donnees\equilibrage.json, demo) : temps accéléré, rien n'est enregistré.
# Journal : une partie écrit dans user://logs/partie/ (5 derniers gardés ici) ; la démo, les aperçus et les outils
# lancés depuis ces sources restent dans user://logs/, où Godot ne garde que 5 journaux pour tout le projet.
# Contrôle : tests\verifier-journal-partie.ps1.
# Code de sortie : celui du jeu ; 1 = import en échec ; 2 = Godot introuvable.
param(
  [string]$Godot = (Join-Path $PSScriptRoot '.outils\godot\Godot_v4.7.2-stable_win64_console.exe'),
  [switch]$Zones,
  [switch]$Demo
)
if (-not (Test-Path -LiteralPath $Godot -PathType Leaf)) {
  [Console]::Error.WriteLine("Godot introuvable : $Godot (Godot 4.7.2 portable attendu dans .outils\godot\, voir AGENTS.md).")
  exit 2
}
$ErrorActionPreference = 'Continue'

# Import d'abord (sans fenêtre) : les images ajoutées depuis la dernière ouverture sont prêtes.
& $Godot --headless --path $PSScriptRoot --import 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) {
  [Console]::Error.WriteLine("Import Godot en échec (code $LASTEXITCODE) : relance lancer-tests.ps1 pour voir le détail.")
  exit 1
}

$arguments = @('--path', $PSScriptRoot)
# Une partie a son propre dossier de journaux : le 2026-12-25, une démo filmée et quatre aperçus lancés depuis ces
# sources ont effacé, dans user://logs/, le journal d'une partie en cours (Godot y garde 5 journaux, toutes sessions
# confondues). Avec --log-file, Godot n'écrit que ce fichier et l'écrase : la rotation se fait donc ici.
if (-not $Demo) {
  $nom = [regex]::Match((Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $PSScriptRoot 'project.godot')), '(?m)^config/name="([^"]+)"').Groups[1].Value
  $journaux = Join-Path $env:APPDATA "Godot\app_userdata\$nom\logs\partie"
  New-Item -ItemType Directory -Force -Path $journaux | Out-Null
  $journal = Join-Path $journaux 'godot.log'
  if (Test-Path -LiteralPath $journal -PathType Leaf) {
    $date = (Get-Item -LiteralPath $journal).LastWriteTime.ToString('yyyy-MM-ddTHH.mm.ss')
    Move-Item -LiteralPath $journal -Destination (Join-Path $journaux "godot$date.log") -Force
  }
  # Comme Godot (debug/file_logging/max_log_files = 5) : le journal qui commence et les 4 précédents.
  Get-ChildItem -LiteralPath $journaux -Filter 'godot*.log' -File | Sort-Object LastWriteTime -Descending |
    Select-Object -Skip 4 | Remove-Item -Force
  $arguments = @('--log-file', $journal) + $arguments
}
$options = @()
if ($Zones) { $options += '--zones' }
if ($Demo) { $options += '--demo' }
if ($options.Count -gt 0) { $arguments += @('--') + $options }
& $Godot @arguments
exit $LASTEXITCODE
