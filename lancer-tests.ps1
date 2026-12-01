# Banc de tests de Taskbar Mon, sans écran (Godot --headless).
# Joue tests\**\test_*.gd (voir tests\lanceur_tests.gd et tests\cas_de_test.gd).
# Code de sortie : 0 = vert ; 1 = un test raté ou une erreur de script ; 2 = Godot introuvable.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File lancer-tests.ps1 [-Godot <Godot_..._console.exe>]
param(
  [string]$Godot = (Join-Path $PSScriptRoot '.outils\godot\Godot_v4.7.2-stable_win64_console.exe')
)
if (-not (Test-Path -LiteralPath $Godot -PathType Leaf)) {
  [Console]::Error.WriteLine("Godot introuvable : $Godot (Godot 4.7.2 portable attendu dans .outils\godot\, voir AGENTS.md).")
  exit 2
}
# Les sorties d'erreur de Godot sont lues comme du texte, pas comme des exceptions PowerShell.
$ErrorActionPreference = 'Continue'

# Import d'abord : il tient à jour .godot\ (classes nommées, ressources importées) sans ouvrir de fenêtre.
$import = & $Godot --headless --path $PSScriptRoot --import 2>&1 | ForEach-Object { "$_" }
if ($LASTEXITCODE -ne 0) {
  $import | Write-Output
  [Console]::Error.WriteLine("Import Godot en échec (code $LASTEXITCODE).")
  exit 1
}

$sortie = & $Godot --headless --path $PSScriptRoot -s res://tests/lanceur_tests.gd 2>&1 | ForEach-Object { "$_" }
$code = $LASTEXITCODE
$sortie | Write-Output
# Une erreur de script interrompt un test sans le marquer raté : elle fait échouer le banc.
$erreurs = @($sortie | Where-Object { $_ -match '^\s*(SCRIPT ERROR|ERROR):' })
if ($code -eq 0 -and $erreurs.Count -gt 0) {
  Write-Output "BANC : $($erreurs.Count) erreur(s) de script ou du moteur pendant les tests."
  $code = 1
}
exit $code
