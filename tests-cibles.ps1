# Tests ciblés de Taskbar Mon : joue les tests les plus proches des fichiers changés, et dit lesquels.
# Appelé par Autowin à l'entrée de chaque lot d'un plan (package.json, « test:cibles ») ; la suite entière
# (lancer-tests.ps1) se joue une fois à la fin du plan, sur le travail réuni.
# Usage : npm run test:cibles -- <liste> <rapport>
#   <liste>   : les fichiers changés, un chemin par ligne, en UTF-8.
#   <rapport> : écrit ici, en JSON : { "couvertures": { "<fichier>": ["<test>"] }, "enEchec": ["<test>"] }.
# Un test couvre un fichier s'il le cite (« res://... »), directement ou de fichier en fichier. Seuls les plus proches
# sont joués : partie.gd est atteinte par presque tout le banc. Sans test qui y mène (la plupart des images),
# la liste est vide, et le fichier n'est pas dit testé.
# Code de sortie : celui de lancer-tests.ps1 ; 0 sans rien jouer si aucun fichier n'a de test ; 2 = mauvais arguments.
$ErrorActionPreference = 'Stop'
if ($args.Count -ne 2 -or !(Test-Path -LiteralPath $args[0] -PathType Leaf)) {
  [Console]::Error.WriteLine('Attendu : tests-cibles.ps1 <liste des fichiers changés> <rapport à écrire>.')
  exit 2
}
$liste, $rapport = $args
$utf8 = New-Object Text.UTF8Encoding $false
$estUnTest = '^tests/(?:.+/)?test_[^/]+\.gd$'

# « res://chemin » cité par un fichier du jeu -> les fichiers qui le citent. Un chemin disparu garde ses citations.
$citePar = @{}
foreach ($dossier in 'scripts', 'scenes', 'tests', 'steam') {
  $racine = Join-Path $PSScriptRoot $dossier
  if (!(Test-Path -LiteralPath $racine)) { continue }
  foreach ($source in Get-ChildItem -LiteralPath $racine -Recurse -File | Where-Object { $_.Extension -in '.gd', '.tscn' }) {
    $chemin = $source.FullName.Substring($PSScriptRoot.Length + 1).Replace('\', '/')
    foreach ($citation in [regex]::Matches([IO.File]::ReadAllText($source.FullName, $utf8), 'res://([\w./-]+)')) {
      $cite = $citation.Groups[1].Value
      if ($cite -eq $chemin) { continue }
      if (!$citePar.ContainsKey($cite)) { $citePar[$cite] = New-Object 'Collections.Generic.HashSet[string]' }
      $null = $citePar[$cite].Add($chemin)
    }
  }
}

function Get-TestsProches([string]$fichier) {
  # Godot pose ces deux compagnons à côté du vrai fichier.
  $fichier = $fichier -replace '\.(uid|import)$', ''
  if ($fichier -match $estUnTest) {
    if (Test-Path -LiteralPath (Join-Path $PSScriptRoot $fichier) -PathType Leaf) { $fichier }
    return
  }
  $vus = New-Object 'Collections.Generic.HashSet[string]'
  $null = $vus.Add($fichier)
  $bord = @($fichier)
  while ($bord.Count) {
    $bord = @(foreach ($cite in $bord) { if ($citePar.ContainsKey($cite)) { $citePar[$cite] | Where-Object { $vus.Add($_) } } })
    $tests = @($bord | Where-Object { $_ -match $estUnTest } | Sort-Object)
    if ($tests.Count) { return $tests }
  }
}

$couvertures = [ordered]@{}
$aJouer = New-Object 'Collections.Generic.HashSet[string]'
foreach ($ligne in [IO.File]::ReadAllLines($liste, $utf8)) {
  $fichier = $ligne.Trim().Replace('\', '/')
  if (!$fichier -or $couvertures.Contains($fichier)) { continue }
  [string[]]$tests = @(Get-TestsProches $fichier)
  $couvertures[$fichier] = $tests
  $tests | ForEach-Object { $null = $aJouer.Add($_) }
}

$code = 0
[string[]]$enEchec = @()
if ($aJouer.Count) {
  Write-Output "Tests ciblés : $($aJouer.Count) fichier(s) de test pour $($couvertures.Count) fichier(s) changé(s)."
  $arguments = @($aJouer | ForEach-Object { '-Cible'; $_ })
  & (Join-Path $PSScriptRoot 'lancer-tests.ps1') @arguments | Tee-Object -Variable sortie
  $code = $LASTEXITCODE
  # Un gros fichier se joue en parts (« ... 2/3 ») : le rapport nomme le fichier, une fois.
  $enEchec = @($sortie | ForEach-Object { if ("$_" -match '^  ROUGE (tests/.+?\.gd)(?: \d+/\d+)?$') { $Matches[1] } } | Select-Object -Unique)
}
$couvertures.GetEnumerator() | Where-Object { !$_.Value.Count } | ForEach-Object { Write-Output "  SANS TEST $($_.Key)" }
[IO.File]::WriteAllText($rapport, (ConvertTo-Json @{ couvertures = $couvertures; enEchec = $enEchec } -Depth 4), $utf8)
exit $code
