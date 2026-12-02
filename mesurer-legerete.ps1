# Mesure la légèreté du jeu qui tourne (AGENTS.md, Légèreté : moins de 1 % de processeur et 150 Mo de mémoire).
# Le jeu se lance d'abord, hors de l'écran du joueur si c'est un agent (bureau caché), par exemple :
#   build\windows\TaskbarMon.exe            (jeu normal)
#   build\windows\TaskbarMon.exe -- --demo  (démo)
# puis : powershell -NoProfile -ExecutionPolicy Bypass -File mesurer-legerete.ps1 -Processus <pid> [-Secondes 60] [-Demarrage 10]
# Compté : le processus du jeu et ses enfants (la sonde du plein écran). Une mesure par seconde.
#   mémoire = mémoire de travail (WorkingSet64), la plus haute relevée sur la durée ;
#   processeur = temps de processeur consommé sur la durée / (durée × nombre de processeurs logiques).
# Tâche de fond : la durée jugée commence -Demarrage secondes après le lancement du jeu (le script attend s'il le faut).
#   Le pic du démarrage (moteur et pilote graphique qui s'installent, avant que la sonde rende ces pages à Windows :
#   scripts\plein_ecran.gd, DELAI_MEMOIRE_MS) est relevé et affiché à part, sans être jugé.
# Code de sortie : 0 = dans les seuils ; 1 = au-dessus d'un seuil ; 2 = processus introuvable ou arrêté pendant la mesure.
param(
  [Parameter(Mandatory = $true)][int]$Processus,
  [int]$Secondes = 60,
  [int]$Demarrage = 10,
  [double]$MemoireMaxMo = 150,
  [double]$ProcesseurMaxPourcent = 1
)
$ErrorActionPreference = 'Stop'

function Get-Arbre([int]$Racine) {
  $tous = @(Get-CimInstance Win32_Process -Property ProcessId, ParentProcessId)
  $pids = [Collections.Generic.List[int]]::new()
  $pids.Add($Racine)
  for ($i = 0; $i -lt $pids.Count; $i++) {
    foreach ($p in $tous) { if ([int]$p.ParentProcessId -eq $pids[$i] -and -not $pids.Contains([int]$p.ProcessId)) { $pids.Add([int]$p.ProcessId) } }
  }
  return @($pids | ForEach-Object { Get-Process -Id $_ -ErrorAction SilentlyContinue } | Where-Object { $_ })
}

function Get-Releve([int]$Racine) {
  $arbre = Get-Arbre $Racine
  if (-not ($arbre | Where-Object { $_.Id -eq $Racine })) { return $null }
  $cpu = 0.0; $ws = 0L; $noms = @()
  foreach ($p in $arbre) {
    $cpu += $p.TotalProcessorTime.TotalSeconds
    $ws += $p.WorkingSet64
    $noms += "$($p.ProcessName)#$($p.Id)"
  }
  return [pscustomobject]@{ Cpu = $cpu; Ws = $ws; Noms = ($noms -join ', ') }
}

$coeurs = [Environment]::ProcessorCount
$inv = [Globalization.CultureInfo]::InvariantCulture
$jeu = Get-Process -Id $Processus -ErrorAction SilentlyContinue
if ($null -eq $jeu) { [Console]::Error.WriteLine("Processus $Processus introuvable."); exit 2 }
# Démarrage : relevé à part jusqu'à $Demarrage s après le lancement. fix-ok: jeu exporté vu à 157 Mo dès 1,4 s après
# son lancement, puis 36 Mo une fois ces pages rendues à Windows (mesuré le 2026-12-02).
$wsDemarrage = 0L; $relevesDemarrage = 0
while (((Get-Date) - $jeu.StartTime).TotalSeconds -lt $Demarrage) {
  $r = Get-Releve $Processus
  if ($null -eq $r) { [Console]::Error.WriteLine("Le jeu ($Processus) s'est arrêté pendant son démarrage."); exit 2 }
  $wsDemarrage = [Math]::Max($wsDemarrage, $r.Ws); $relevesDemarrage++
  Start-Sleep -Milliseconds 500
}
if ($relevesDemarrage -gt 0) {
  Write-Output ([string]::Format($inv, "Démarrage (jusqu'à {0} s après le lancement, non jugé) : pic {1:0.0} Mo de mémoire de travail, {2} relevés", $Demarrage, ($wsDemarrage / 1MB), $relevesDemarrage))
} else {
  Write-Output "Démarrage : non relevé (mesure lancée plus de $Demarrage s après le jeu)."
}
$debut = Get-Releve $Processus
if ($null -eq $debut) { [Console]::Error.WriteLine("Processus $Processus introuvable."); exit 2 }
$chrono = [Diagnostics.Stopwatch]::StartNew()
$wsMax = $debut.Ws; $wsSomme = 0.0; $releves = 0
$fin = $debut
while ($chrono.Elapsed.TotalSeconds -lt $Secondes) {
  Start-Sleep -Milliseconds 1000
  $r = Get-Releve $Processus
  if ($null -eq $r) { [Console]::Error.WriteLine("Le jeu ($Processus) s'est arrêté pendant la mesure, à $([int]$chrono.Elapsed.TotalSeconds) s."); exit 2 }
  $fin = $r
  $wsMax = [Math]::Max($wsMax, $r.Ws); $wsSomme += $r.Ws; $releves++
}
$duree = $chrono.Elapsed.TotalSeconds
$processeur = 100.0 * ($fin.Cpu - $debut.Cpu) / ($duree * $coeurs)
$moMax = $wsMax / 1MB
$moMoyen = ($wsSomme / [Math]::Max(1, $releves)) / 1MB
Write-Output ("Processus : {0}" -f $fin.Noms)
Write-Output ([string]::Format($inv, "Durée : {0:0.0} s, {1} relevés, {2} processeurs logiques", $duree, $releves, $coeurs))
Write-Output ([string]::Format($inv, "Mémoire de travail : max {0:0.0} Mo, moyenne {1:0.0} Mo, fin {2:0.0} Mo (seuil {3} Mo)", $moMax, $moMoyen, ($fin.Ws / 1MB), $MemoireMaxMo))
Write-Output ([string]::Format($inv, "Processeur : {0:0.000} % de la machine ({1:0.00} s de processeur ; seuil {2} %)", $processeur, ($fin.Cpu - $debut.Cpu), $ProcesseurMaxPourcent))
# Détail par processus. « privée » = la part qui n'appartient qu'à lui (colonne « Mémoire » du Gestionnaire des
# tâches) ; le reste de sa mémoire de travail = pages partagées (code du moteur, DLL de Windows et du pilote graphique).
# « réservée » = mémoire privée allouée (PrivateMemorySize64), en mémoire vive ou non : rendre des pages à Windows ne la
# fait pas baisser.
foreach ($p in (Get-Arbre $Processus)) {
  $c = Get-CimInstance Win32_PerfRawData_PerfProc_Process -Filter "IDProcess=$($p.Id)" -ErrorAction SilentlyContinue
  $prive = if ($c) { $c.WorkingSetPrivate / 1MB } else { [double]::NaN }
  Write-Output ([string]::Format($inv, "  {0,-24} mémoire de travail {1,6:0.0} Mo, dont privée {2,6:0.0} Mo ; réservée {3,6:0.0} Mo", "$($p.ProcessName)#$($p.Id)", ($p.WorkingSet64 / 1MB), $prive, ($p.PrivateMemorySize64 / 1MB)))
}
if ($moMax -gt $MemoireMaxMo -or $processeur -gt $ProcesseurMaxPourcent) { Write-Output "AU-DESSUS D'UN SEUIL"; exit 1 }
Write-Output "DANS LES SEUILS"
exit 0
