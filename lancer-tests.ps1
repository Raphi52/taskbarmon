# Banc de tests de Taskbar Mon, sans écran (Godot --headless).
# Joue tests\**\test_*.gd (voir tests\lanceur_tests.gd et tests\cas_de_test.gd), un Godot par fichier (ou par part d'un gros fichier), plusieurs à la
# fois. Joués l'un après l'autre et affichés seulement à la fin, ils prenaient 22 min sur un poste chargé (2026-12-25) :
# le contrôle d'envoi d'Autowin, qui coupe à 10 min, refusait un travail dont tous les tests étaient verts.
# Code de sortie : 0 = vert ; 1 = un test raté ou une erreur de script ; 2 = Godot introuvable.
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File lancer-tests.ps1 [-Godot <Godot_..._console.exe>]
#         [-Cible tests/jeu/test_sauvegarde.gd, répétable] [-Processus <nombre de Godot à la fois>]
#         [-Places <suites entières à la fois sur le poste>] [-- --sans-steam]
# « -- --sans-steam » est accepté et sans effet : le banc joue toujours sans le vrai Steam, de lui-même
# (tests\lanceur_tests.gd ; tests\steam\test_service_steam.gd le vérifie, d'où l'argument non transmis au jeu).
# Arguments lus à la main : avec un param() « --sans-steam » devenait le chemin de Godot (code 2), et un script
# avancé refuse « -- » sous powershell -File (mesuré le 2026-12-14).
$Godot = $null
$cibles = @()
$places = 1 # suites entières à la fois sur le poste : à 2, 677 s chacune ; à 1, 591 et 648 s (2026-12-26, processeur à 100 %)
$processus = [Math]::Max(1, [Math]::Min(8, [Math]::Floor([Environment]::ProcessorCount / 2)))
for ($i = 0; $i -lt $args.Count; $i++) {
  if ($args[$i] -eq '-Godot' -and $i + 1 -lt $args.Count) { $i++; $Godot = [string]$args[$i] }
  elseif ($args[$i] -eq '-Cible' -and $i + 1 -lt $args.Count) {
    $i++
    $cibles += ([string]$args[$i]).Replace('\','/') -replace '^\./',''
  }
  elseif ($args[$i] -eq '-Processus' -and $i + 1 -lt $args.Count -and [string]$args[$i + 1] -match '^[1-9][0-9]?$') {
    $i++
    $processus = [int]$args[$i]
  }
  elseif ($args[$i] -eq '-Places' -and $i + 1 -lt $args.Count -and [string]$args[$i + 1] -match '^[1-9][0-9]?$') {
    $i++
    $places = [int]$args[$i]
  }
  elseif ($args[$i] -notin @('--', '--sans-steam')) {
    [Console]::Error.WriteLine("Argument inconnu : $($args[$i]) (attendus : -Godot <exe>, -Cible <test.gd>, -Processus <1 à 99>, -Places <1 à 99>, -- --sans-steam).")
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

# LA SUITE ENTIÈRE ATTEND SON TOUR : chaque fil lance la sienne, et cinq ensemble (92 Godot, 2026-12-26) passaient toutes
# les 10 min du contrôle d'envoi. Avec -Cible, le banc part tout de suite.
# Un ticket est un fichier que Windows efface dès que son processus meurt, même tué. Le plus ancien ticket passe d'abord.
# Les deux phrases « [places de tests] » sont celles qu'Autowin retire du temps du contrôle : ne pas les reformuler.
# Il n'en retire que 10 min, donc coupe à 20 min en tout. L'attente s'arrête à 13 min : la suite (6 à 7 min) finit encore à
# temps, et partir plus tôt sans place ralentissait les deux (579 s au lieu de 371, 2026-12-26).
function Dire-Attente([string]$texte) {
  # Octets UTF-8 : dans l'encodage de la console, l'accent de « départ » ne serait pas reconnu.
  if (![Console]::IsOutputRedirected) { Write-Host $texte; return }
  $octets = [Text.Encoding]::UTF8.GetBytes("$texte`n")
  $flux = [Console]::OpenStandardOutput()
  $flux.Write($octets, 0, $octets.Length)
  $flux.Flush()
}
$ticket = $null
if (!$cibles.Count) {
  $file = (New-Item -ItemType Directory -Force -Path (Join-Path ([IO.Path]::GetTempPath()) 'taskbarmon-suites') -ErrorAction Stop).FullName
  $nom = '{0:D19}-{1}.ticket' -f [DateTime]::UtcNow.Ticks, $PID
  # Le contrôle d'envoi (« npm test ») passe devant les suites lancées à la main : derrière elles, il attendait plus de
  # 10 min, partait sans place et se faisait couper à 1 200 s (conv-459 et conv-430, 2026-12-26).
  if ($env:npm_lifecycle_event -eq 'test') { $nom = "00-$nom" }
  # Types écrits : avec le seul mot « Write », PowerShell prend une autre variante, et Windows n'efface plus rien.
  function New-Ticket([string]$nom) {
    [IO.FileStream]::new((Join-Path $file $nom), 'CreateNew', [IO.FileAccess]::Write, 'Read, Delete', 1, [IO.FileOptions]::DeleteOnClose)
  }
  $ticket = New-Ticket $nom
  $attenteDepuis = [Diagnostics.Stopwatch]::StartNew()
  $rappel = 0
  while ($true) {
    $devant = @([IO.Directory]::GetFiles($file, '*.ticket') | Where-Object { [string]::CompareOrdinal((Split-Path -Leaf $_), $nom) -lt 0 }).Count
    $ms = $attenteDepuis.ElapsedMilliseconds
    if ($devant -lt $places -or $ms -ge 780000) { break }
    if ($ms -ge $rappel) {
      Dire-Attente "[places de tests] en attente d'une place, $devant suite(s) devant [$ms ms]"
      $rappel = $ms + 30000
    }
    Start-Sleep -Milliseconds 500
  }
  # Partie, une suite lancée à la main tient sa place : un contrôle qui arrive ensuite l'attend.
  if ($nom -notlike '00-*') { $enPlace = New-Ticket "00-$nom" }
  if ($rappel) { Dire-Attente "[places de tests] départ$(if ($devant -ge $places) { ' sans place, 13 min écoulées' }) [$ms ms]" }
}

# LA SUITE ENTIÈRE PASSE DEVANT LE RESTE DU POSTE : processeur à 100 %, une seconde de calcul d'un test en prenait 1,8, et
# la suite 601 s (2026-12-26). Elle est seule à tourner et ses Godot n'occupent que la moitié des fils du processeur.
# L'exécutable « console » n'est qu'une enveloppe, et Windows ne passe pas cette priorité à l'enfant : le vrai est lancé.
$moteur = $Godot -replace '_console\.exe$', '.exe'
if (!(Test-Path -LiteralPath $moteur -PathType Leaf)) { $moteur = $Godot }
function Start-Godot([string]$sortie, [string[]]$arguments) {
  $lance = Start-Process -FilePath $moteur -NoNewWindow -PassThru -RedirectStandardOutput "$sortie\sortie.txt" `
    -RedirectStandardError "$sortie\erreurs.txt" -ArgumentList (@('--headless', '--path', "`"$PSScriptRoot`"") + $arguments)
  $null = $lance.Handle # Sans cette lecture, Windows PowerShell perd le code de sortie.
  if (!$cibles.Count) { try { $lance.PriorityClass = 'AboveNormal' } catch { } } # Déjà fini : rien à presser.
  $lance
}

# Import d'abord : il tient à jour .godot\ (classes nommées, ressources importées) sans ouvrir de fenêtre.
$dossier = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ('Mon-banc-' + [guid]::NewGuid().ToString('N'))) -ErrorAction Stop
$import = Start-Godot $dossier.FullName '--import'
$import.WaitForExit()
$sortie = @('sortie.txt', 'erreurs.txt' | ForEach-Object { [IO.File]::ReadAllLines((Join-Path $dossier.FullName $_)) })
if ($import.ExitCode -ne 0 -or $sortie -match '^\s*(SCRIPT ERROR|ERROR):') {
  $sortie | Write-Output
  [Console]::Error.WriteLine("Import Godot en échec (code $($import.ExitCode)).")
  Remove-Item -LiteralPath $dossier.FullName -Recurse -Force -ErrorAction SilentlyContinue
  exit 1
}

# Les plus gros fichiers d'abord : un long parti en dernier ferait attendre tout le banc.
# test_ascension_24h.gd passe devant : petit fichier, mais le plus long du banc (24 h de partie d'un seul tenant).
$attente = [Collections.Generic.Queue[string]]::new()
$tests = if ($cibles.Count) {
  foreach ($cible in $cibles | Select-Object -Unique) {
    $test = Get-Item -LiteralPath (Join-Path $PSScriptRoot $cible) -ErrorAction SilentlyContinue
    # Une cible absente part telle quelle : le lanceur la nomme et échoue.
    if ($test) { $test } else { $attente.Enqueue($cible) }
  }
}
else { Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'tests') -Recurse -File -Filter 'test_*.gd' | Where-Object { $_.Extension -eq '.gd' } }
$tests | Sort-Object @{ Expression = { $_.Name -eq 'test_ascension_24h.gd' }; Descending = $true }, @{ Expression = 'Length'; Descending = $true } |
  ForEach-Object {
    # Au-delà de 20 Ko, un fichier se joue en plusieurs parts : seul, le plus long retenait tout le banc.
    $parts = [Math]::Max(1, [Math]::Ceiling($_.Length / 20KB))
    for ($part = 1; $part -le $parts; $part++) {
      $suite = if ($parts -gt 1) { " $part/$parts" }
      $attente.Enqueue($_.FullName.Substring($PSScriptRoot.Length + 1).Replace('\','/') + $suite)
    }
  }

# LA MÉMOIRE BORNE AUSSI LE NOMBRE DE GODOT : 8 ensemble avec 3 Go libres donnaient des images illisibles et des tests
# rouges sans défaut (OutOfMemoryException, 2026-12-26). Un test grossit jusqu'à 1,2 Go, souvent après une minute : chaque
# Godot en cours garde donc 800 Mo réservés, moins ce qu'il a déjà pris. Le premier part toujours.
function Test-MemoirePourUnGodot($lances) {
  if (!$lances.Count) { return $true }
  $libre = (Get-CimInstance Win32_OperatingSystem -Property FreeVirtualMemory).FreeVirtualMemory * 1KB
  $aVenir = 0
  foreach ($lance in $lances) { $lance.Godot.Refresh(); $aVenir += [Math]::Max(0, 800MB - $lance.Godot.PrivateMemorySize64) }
  return $libre - $aVenir -gt 1500MB
}

$itineraire = $env:APPDATA
$local = $env:LOCALAPPDATA
$enCours = @()
$code = 0
$reussis = 0
$rates = 0
$rouges = @()
$bilan = $null
try {
  while ($attente.Count -or $enCours.Count) {
    while ($attente.Count -and $enCours.Count -lt $processus -and (Test-MemoirePourUnGodot $enCours)) {
      $fichier = $attente.Dequeue()
      # Un profil par Godot : deux tests ou deux copies de travail lancés ensemble ne se partagent pas user://tests.
      $profil = New-Item -ItemType Directory -Path (Join-Path $dossier.FullName ($fichier -replace '[^\w.-]','_')) -ErrorAction Stop
      $env:APPDATA = $env:LOCALAPPDATA = $profil.FullName
      $godotLance = Start-Godot $profil.FullName @('-s', 'res://tests/lanceur_tests.gd', '--', $fichier)
      $enCours += [pscustomobject]@{ Fichier = $fichier; Profil = $profil.FullName; Godot = $godotLance }
    }
    $finis = @($enCours | Where-Object { $_.Godot.HasExited })
    if (!$finis.Count) { Start-Sleep -Milliseconds $(if ($attente.Count -and $enCours.Count -lt $processus) { 2000 } else { 100 }); continue }
    $enCours = @($enCours | Where-Object { $_ -notin $finis })
    foreach ($fini in $finis) {
      $fini.Godot.WaitForExit()
      # Mêmes octets que Godot : relus puis récrits avec l'encodage de la console.
      $sortie = @('sortie.txt', 'erreurs.txt' | ForEach-Object {
          [IO.File]::ReadAllLines((Join-Path $fini.Profil $_), [Console]::OutputEncoding) })
      $compte = $sortie | Where-Object { $_ -match '^BANC : [0-9]+ ' } | Select-Object -Last 1
      $sortie | Where-Object { $_ -ne $compte -and $_ -notmatch '^(Godot Engine v.*|)$' } | Write-Output
      $rate = $fini.Godot.ExitCode -ne 0
      # Une erreur de script interrompt un test sans le marquer raté : elle fait échouer le banc.
      $erreurs = @($sortie | Where-Object { $_ -match '^\s*(SCRIPT ERROR|ERROR):' })
      if (!$rate -and $erreurs.Count) {
        Write-Output "BANC : $($erreurs.Count) erreur(s) de script ou du moteur dans $($fini.Fichier)."
        $rate = $true
      }
      if ($compte) {
        $bilan = $compte
        $nombres = [regex]::Matches($compte, '[0-9]+')
        $reussis += [int]$nombres[0].Value
        $rates += [int]$nombres[1].Value
      }
      else {
        [Console]::Error.WriteLine("$($fini.Fichier) interrompu avant le bilan de ses tests (code $($fini.Godot.ExitCode)).")
        $rate = $true
      }
      if ($rate) { $code = 1; $rouges += $fini.Fichier }
      Write-Output ('  [{0,3:N0} s] {1}{2}' -f ($fini.Godot.ExitTime - $fini.Godot.StartTime).TotalSeconds, $fini.Fichier, $(if ($rate) { ' ROUGE' }))
    }
  }
}
finally {
  $env:APPDATA = $itineraire
  $env:LOCALAPPDATA = $local
  # Banc interrompu : aucun Godot ne reste derrière lui.
  $enCours | Where-Object { !$_.Godot.HasExited } | ForEach-Object { taskkill.exe /PID $_.Godot.Id /T /F *> $null }
  Remove-Item -LiteralPath $dossier.FullName -Recurse -Force -ErrorAction SilentlyContinue
}
if ($ticket) { $ticket.Dispose() }
if ($enPlace) { $enPlace.Dispose() }
if ($code -eq 0 -and !$reussis) {
  [Console]::Error.WriteLine('Aucun test joué.')
  $code = 1
}
$rouges | ForEach-Object { Write-Output "  ROUGE $_" }
if ($bilan) {
  # La phrase vient de Godot, avec les totaux : écrite ici, ses accents changeraient d'encodage.
  $totaux = [Collections.Generic.Queue[int]]::new([int[]]@($reussis, $rates))
  Write-Output ([regex]::Replace($bilan, '[0-9]+', { $totaux.Dequeue() }))
}
exit $code
