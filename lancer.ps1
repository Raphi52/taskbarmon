# Ouvre Taskbar Mon depuis les sources avec le Godot portable (.outils\godot\, voir AGENTS.md).
# La console reste ouverte et montre le journal du jeu ; Ctrl+C (ou fermer la console) arrête le jeu.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File lancer.ps1 [-Zones] [-Demo] [-Godot <Godot_..._console.exe>]
#   -Zones : la bande se teinte en jaune, pour voir les zones qui gardent les clics (le reste les laisse passer).
#   -Demo  : mode démo (donnees\equilibrage.json, demo) : temps accéléré, rien n'est enregistré.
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
$options = @()
if ($Zones) { $options += '--zones' }
if ($Demo) { $options += '--demo' }
if ($options.Count -gt 0) { $arguments += @('--') + $options }
& $Godot @arguments
exit $LASTEXITCODE
