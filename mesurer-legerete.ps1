# Mesure la légèreté du jeu qui tourne (AGENTS.md, Légèreté : moins de 1 % de processeur et 150 Mo de mémoire).
# Le jeu se lance d'abord, hors de l'écran du joueur si c'est un agent (bureau caché), par exemple :
#   build\windows\TaskbarMon.exe            (jeu normal)
#   build\windows\TaskbarMon.exe -- --demo  (démo)
# puis : powershell -NoProfile -ExecutionPolicy Bypass -File mesurer-legerete.ps1 -Processus <pid> [-Secondes 60]
# Compté : le processus du jeu et ses enfants (la sonde du plein écran). Une mesure par seconde.
#   mémoire = mémoire de travail (WorkingSet64), la plus haute relevée sur la durée ;
#   processeur = temps de processeur consommé sur la durée / (durée × nombre de processeurs logiques).
# Code de sortie : 0 = dans les seuils ; 1 = au-dessus d'un seuil ; 2 = processus introuvable ou arrêté pendant la mesure.
param(
  [Parameter(Mandatory = $true)][int]$Processus,
  [int]$Secondes = 60,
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
$inv = [Globalization.CultureInfo]::InvariantCulture
Write-Output ("Processus : {0}" -f $fin.Noms)
Write-Output ([string]::Format($inv, "Durée : {0:0.0} s, {1} relevés, {2} processeurs logiques", $duree, $releves, $coeurs))
Write-Output ([string]::Format($inv, "Mémoire de travail : max {0:0.0} Mo, moyenne {1:0.0} Mo, fin {2:0.0} Mo (seuil {3} Mo)", $moMax, $moMoyen, ($fin.Ws / 1MB), $MemoireMaxMo))
Write-Output ([string]::Format($inv, "Processeur : {0:0.000} % de la machine ({1:0.00} s de processeur ; seuil {2} %)", $processeur, ($fin.Cpu - $debut.Cpu), $ProcesseurMaxPourcent))
# Détail par processus. « privée » = la part qui n'appartient qu'à lui (colonne « Mémoire » du Gestionnaire des
# tâches) ; le reste de sa mémoire de travail = pages partagées (code du moteur, DLL de Windows et du pilote graphique).
foreach ($p in (Get-Arbre $Processus)) {
  $c = Get-CimInstance Win32_PerfRawData_PerfProc_Process -Filter "IDProcess=$($p.Id)" -ErrorAction SilentlyContinue
  $prive = if ($c) { $c.WorkingSetPrivate / 1MB } else { [double]::NaN }
  Write-Output ([string]::Format($inv, "  {0,-24} mémoire de travail {1,6:0.0} Mo, dont privée {2,6:0.0} Mo", "$($p.ProcessName)#$($p.Id)", ($p.WorkingSet64 / 1MB), $prive))
}
if ($moMax -gt $MemoireMaxMo -or $processeur -gt $ProcesseurMaxPourcent) { Write-Output "AU-DESSUS D'UN SEUIL"; exit 1 }
Write-Output "DANS LES SEUILS"
exit 0
