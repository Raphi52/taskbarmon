# CONTRÔLE : le journal d'une partie lancée par lancer.ps1 survit aux aperçus, démos et outils lancés depuis ces sources.
# Cause (2026-12-25) : Godot ne garde que 5 journaux dans user://logs, toutes sessions du projet confondues ; une démo
# filmée et quatre aperçus du panneau y ont effacé celui d'une partie en cours. Tout se joue dans un APPDATA temporaire :
# la vraie partie n'est pas touchée. Joue deux parties par lancer.ps1 (sans écran, arrêtées seules, sans Steam), une démo
# (lancer.ps1 -Demo), puis six aperçus du panneau lancés comme un outil distrait, sans --log-file.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File tests\verifier-journal-partie.ps1 [-Godot <Godot_..._console.exe>]
# Code de sortie : 0 = les deux journaux de partie sont intacts, dans logs\partie ; 1 = journal perdu ou mal rangé ;
# 2 = Godot introuvable.
param([string]$Godot = (Join-Path (Split-Path -Parent $PSScriptRoot) '.outils\godot\Godot_v4.7.2-stable_win64_console.exe'))
$depot = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path -LiteralPath $Godot -PathType Leaf)) {
  [Console]::Error.WriteLine("Godot introuvable : $Godot (Godot 4.7.2 portable attendu dans .outils\godot\, voir AGENTS.md).")
  exit 2
}
$Godot = (Resolve-Path -LiteralPath $Godot).Path
$ErrorActionPreference = 'Continue'
# Godot écrit en UTF-8 : sans cela, « Aperçu » arrive déformé et l'aperçu passerait pour raté.
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$chrono = [Diagnostics.Stopwatch]::StartNew()
$nom = [regex]::Match((Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $depot 'project.godot')), '(?m)^config/name="([^"]+)"').Groups[1].Value
$profil = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ('Mon-journal-' + [guid]::NewGuid().ToString('N')))
$logs = Join-Path $profil.FullName "Godot\app_userdata\$nom\logs"
# lancer.ps1 garde ses propres arguments ; l'enveloppe ajoute seulement « sans écran, arrêt seul, sans Steam ».
$enveloppe = Join-Path $profil.FullName 'godot-essai.cmd'
Set-Content -LiteralPath $enveloppe -Encoding ASCII -Value "@`"$Godot`" --headless --quit-after 45 %* -- --sans-steam"
$defauts = [Collections.Generic.List[string]]::new()

$itineraire = $env:APPDATA
$local = $env:LOCALAPPDATA
try {
  $env:APPDATA = $env:LOCALAPPDATA = $profil.FullName
  foreach ($options in @(@(), @(), @('-Demo'))) {
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $depot 'lancer.ps1') -Godot $enveloppe @options 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) { $defauts.Add("lancer.ps1 $options : code $LASTEXITCODE.") }
    Write-Output ("lancer.ps1 {0} : {1:N0} s" -f ($options -join ' '), $chrono.Elapsed.TotalSeconds)
    Start-Sleep -Milliseconds 1100
  }
  for ($i = 1; $i -le 6; $i++) {
    $sortie = & $Godot --headless --quit-after 10 --path $depot res://scenes/interface/apercu_panneau.tscn -- --sans-steam --langue fr 2>&1 |
      ForEach-Object { "$_" }
    # Un aperçu qui n'a pas tourné ferait passer son journal pour celui d'une partie.
    if (!($sortie -match 'Aperçu du panneau')) { $defauts.Add("Aperçu $i : il n'a pas affiché « Aperçu du panneau »."); break }
    Start-Sleep -Milliseconds 1100
  }
} finally {
  $env:APPDATA = $itineraire
  $env:LOCALAPPDATA = $local
}

function Lire([IO.FileInfo]$f) { Get-Content -Raw -Encoding UTF8 -LiteralPath $f.FullName }
$journaux = @(Get-ChildItem -LiteralPath $logs -Recurse -File -Filter 'godot*.log' -ErrorAction SilentlyContinue)
$parties = @($journaux | Where-Object {
  $texte = Lire $_
  $texte -match 'Godot Engine' -and $texte -notmatch 'Aperçu du panneau' -and $texte -notmatch 'mode démo'
})
$demos = @($journaux | Where-Object { (Lire $_) -match 'mode démo' })
$dossierPartie = Join-Path $logs 'partie'
if ($parties.Count -ne 2) { $defauts.Add("Journaux de partie retrouvés : $($parties.Count) sur 2 (les aperçus et la démo les ont effacés).") }
foreach ($j in $parties) {
  if ($j.DirectoryName -ne $dossierPartie) { $defauts.Add("Journal de partie hors de logs\partie : $($j.FullName).") }
}
foreach ($j in $demos) {
  if ($j.DirectoryName -eq $dossierPartie) { $defauts.Add("Journal de démo rangé avec ceux des parties : $($j.FullName).") }
}
if (!(Test-Path -LiteralPath (Join-Path $dossierPartie 'godot.log') -PathType Leaf)) { $defauts.Add('logs\partie\godot.log absent.') }

Write-Output ("Six aperçus joués : {0:N0} s au total." -f $chrono.Elapsed.TotalSeconds)
Write-Output "Journaux : $($journaux.Count) ; de partie : $($parties.Count) ; de démo : $($demos.Count)."
$journaux | ForEach-Object { Write-Output ('  ' + $_.FullName.Substring($logs.Length + 1)) }
if ($defauts.Count -gt 0) {
  $defauts | ForEach-Object { Write-Output "DÉFAUT : $_" }
  Write-Output "Profil temporaire gardé pour lecture : $($profil.FullName)"
  exit 1
}
Remove-Item -LiteralPath $profil.FullName -Recurse -Force -ErrorAction SilentlyContinue
Write-Output 'JOURNAL DE PARTIE : intact (2 parties, 1 démo, 6 aperçus).'
exit 0
