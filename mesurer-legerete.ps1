# Jeu déjà lancé, en arrière-plan sur le bureau de test :
# powershell -NoProfile -File mesurer-legerete.ps1 -Processus <pid> [-Secondes 60] [-Demarrage 10] [-Rapport fichier.json]
# 0 = seuils CPU et mémoire strictement tenus, GPU relevé. 1 = seuil atteint ou dépassé.
# 2 = mesure incomplète. Le code ne remplace pas la lecture des captures et de la progression.
# Démarrage compté depuis la naissance du jeu, hors seuils (voir scripts/plein_ecran.gd, DELAI_MEMOIRE_MS).
# Mo = 1 048 576 octets comme dans le relevé historique. Pics échantillonnés, pas des pics instantanés.
# Relire une session de 60 s ou plus : tests\verifier-legerete.ps1 -Rejouer fichier.json
param(
  [Parameter(Mandatory = $true)][int]$Processus,
  [ValidateRange(1, [int]::MaxValue)][int]$Secondes = 60,
  [ValidateRange(0, [int]::MaxValue)][int]$Demarrage = 10,
  [double]$MemoireMaxMo = 150,
  [double]$ProcesseurMaxPourcent = 1,
  [string]$Rapport
)
$ErrorActionPreference = 'Stop'

function Get-Arbre([int]$Racine) {
  $tous = Get-CimInstance Win32_Process -Property ProcessId, ParentProcessId, CreationDate
  $ids = [Collections.Generic.List[int]]::new()
  $ids.Add($Racine)
  for ($i = 0; $i -lt $ids.Count; $i++) {
    $id = $ids[$i]
    $p = Get-Process -Id $id -ErrorAction SilentlyContinue
    if (!$p -or $p.HasExited) { throw "Processus $id disparu." }
    $naissance = $p.StartTime
    foreach ($enfant in $tous) {
      # Windows peut avoir réattribué le numéro d'un ancien parent.
      if ($enfant.ParentProcessId -eq $id -and $enfant.CreationDate -ge $naissance -and
          !$ids.Contains($enfant.ProcessId)) { $ids.Add($enfant.ProcessId) }
    }
    [pscustomobject]@{
      Id = $id; Nom = $p.ProcessName; Creation = $naissance.ToUniversalTime().ToString('o')
      CpuTicks = $p.TotalProcessorTime.Ticks; Travail = $p.WorkingSet64; Engage = $p.PrivateMemorySize64
    }
    if ($p.HasExited) { throw "Processus $id disparu pendant la lecture." }
  }
}

# UtilizationPercentage brut = PERF_100NSEC_TIMER (542180608), pas un pourcentage déjà arrondi.
# https://learn.microsoft.com/windows/win32/wmisdk/timer-algorithm-counter-types
function ConvertTo-CompteursGpu($Lignes, [int[]]$Ids) {
  $brut = @{}
  $horloge = $null
  foreach ($ligne in $Lignes) {
    if ($ligne.Name -notmatch '^pid_(\d+)_luid_' -or $Ids -notcontains [int]$Matches[1]) { continue }
    if ($null -eq $ligne.UtilizationPercentage -or !$ligne.Timestamp_Sys100NS -or
        ($horloge -and $horloge -ne $ligne.Timestamp_Sys100NS)) { throw 'Compteur GPU incomplet.' }
    $horloge = [long]$ligne.Timestamp_Sys100NS
    $brut.Add($ligne.Name, [long]$ligne.UtilizationPercentage)
  }
  if (!$brut.Count) { throw 'Aucun compteur GPU pour ces processus.' }
  [pscustomobject]@{ Horloge = $horloge; Brut = $brut }
}

# Additionner les processus sur un même moteur physique, puis retenir le moteur le plus occupé.
# https://devblogs.microsoft.com/directx/gpus-in-the-task-manager/
function Get-IntervalleGpu($Avant, $Apres, [int]$Racine) {
  if (!$Avant -or !$Apres) { throw 'Compteur GPU indisponible.' }
  $duree = $Apres.Horloge - $Avant.Horloge
  if ($duree -le 0 -or $Avant.Brut.Count -ne $Apres.Brut.Count) { throw 'Compteurs GPU discontinus.' }
  $moteurs = @{}
  $jeuActif = $false
  foreach ($cle in $Apres.Brut.Keys) {
    $delta = $Apres.Brut[$cle] - $Avant.Brut[$cle]
    if (!$Avant.Brut.ContainsKey($cle) -or $delta -lt 0) { throw "Compteur GPU discontinu : $cle." }
    if ($delta -gt 0 -and $cle -like "pid_${Racine}_*") { $jeuActif = $true }
    $nom = $cle -replace '^pid_\d+_', ''
    $moteurs[$nom] += $delta
  }
  # Un autre processus peut continuer à dessiner pendant que la bande est suspendue.
  if (!$jeuActif) { throw "Aucune activité GPU du jeu $Racine sur un intervalle, rendu possiblement suspendu." }
  $pic = $moteurs.GetEnumerator() | Sort-Object @{Expression='Value';Descending=$true}, Key | Select-Object -First 1
  [pscustomobject]@{ Actif = $pic.Value; Duree = $duree; Moteur = $pic.Key; Pourcent = 100.0 * $pic.Value / $duree }
}

function Get-Totaux($Taches) {
  $cpu = 0L; $travail = 0L; $engage = 0L
  foreach ($p in $Taches) {
    if ($null -eq $p.CpuTicks -or !$p.Travail -or !$p.Engage) { throw "Relevé incomplet pour $($p.Id)." }
    $cpu += $p.CpuTicks
    $travail += $p.Travail
    $engage += $p.Engage
  }
  [pscustomobject]@{ Cpu = $cpu; Mo = $travail / 1MB; EngageMo = $engage / 1MB }
}

function Get-Bilan($Releves, [int]$Coeurs, [double]$LimiteMo, [double]$LimiteCpu, [int]$SecondesMin = 0) {
  $duree = $Releves[-1].Temps - $Releves[0].Temps
  if ($duree -le 0 -or $duree -lt $SecondesMin -or $Coeurs -lt 1) { throw 'Durée ou nombre de processeurs invalide.' }
  $suivis = @{}
  $precedent = $null
  $picGpu = $null; $moteur = $null; $motif = $null
  $tempsGpu = 0L; $actifGpu = 0L
  $totaux = foreach ($r in $Releves) {
    if ($null -eq $r.Temps -or ($precedent -and $r.Temps -le $precedent.Temps)) { throw 'Temps de mesure discontinu.' }
    if (!$r.Taches.Count) { throw 'Processus disparu, relevé vide.' }
    if (!$r.Bande) { throw 'Bande masquée, réduite ou introuvable. Rendu actif non mesuré.' }
    Get-Totaux $r.Taches
    # Ne jamais soustraire le temps cumulé d'un processus qui a quitté la mesure.
    foreach ($id in $suivis.Keys) {
      if ($r.Taches.Id -notcontains $id) { throw "Processus $id disparu." }
    }
    foreach ($p in $r.Taches) {
      $ancien = $suivis[$p.Id]
      if ($ancien -and $ancien.Creation -ne $p.Creation) { throw "Processus $($p.Id) disparu, numéro réutilisé." }
      if ($ancien -and $p.CpuTicks -lt $ancien.CpuTicks) { throw "Compteur CPU invalide pour $($p.Id)." }
      $suivis[$p.Id] = $p
    }
    if (!$motif -and $r.ErreurGpu) { $motif = $r.ErreurGpu }
    if ($precedent -and !$motif) {
      try {
        # Get-Arbre place toujours le jeu avant les enfants.
        $gpu = Get-IntervalleGpu $precedent.Gpu $r.Gpu $Releves[0].Taches[0].Id
        $tempsGpu += $gpu.Duree
        $actifGpu += $gpu.Actif
        if ($gpu.Pourcent -gt $picGpu) { $picGpu = $gpu.Pourcent; $moteur = $gpu.Moteur }
      } catch { $motif = $_.Exception.Message }
    }
    $precedent = $r
  }
  $travail = $totaux | Measure-Object Mo -Maximum -Average
  $cpu = ($totaux[-1].Cpu - $totaux[0].Cpu) / [TimeSpan]::TicksPerSecond
  if ($cpu -le 0) { throw 'Compteur CPU figé sur toute la mesure, rendu actif non mesuré.' }
  if (!$motif -and $tempsGpu -lt $SecondesMin * [TimeSpan]::TicksPerSecond) {
    $motif = "Le compteur GPU ne couvre pas les $SecondesMin secondes demandées."
  }
  $pourcent = 100.0 * $cpu / ($duree * $Coeurs)
  $depasse = $travail.Maximum -ge $LimiteMo -or $pourcent -ge $LimiteCpu
  if ($motif) { $picGpu = $null; $moteur = $null }
  [pscustomobject]@{
    Code = if ($motif) { 2 } elseif ($depasse) { 1 } else { 0 }
    Motif = $motif; SeuilAtteint = $depasse; Duree = $duree
    CpuSecondes = $cpu; CpuPourcent = $pourcent
    PicMo = $travail.Maximum; MoyenneMo = $travail.Average; FinMo = $totaux[-1].Mo
    PicEngageMo = ($totaux | Measure-Object EngageMo -Maximum).Maximum; FinEngageMo = $totaux[-1].EngageMo
    GpuSecondes = if (!$motif) { $tempsGpu / [TimeSpan]::TicksPerSecond } else { $null }
    GpuMoyen = if (!$motif) { 100.0 * $actifGpu / $tempsGpu } else { $null }
    GpuPic = $picGpu; MoteurPic = $moteur
  }
}

# Une bande masquée par scripts/bande.gd reste une fenêtre "visible" à (-32000,-32000).
# Vérifier aussi sa présence sur un écran. Seules les fenêtres du PID fourni sont interrogées.
function Initialize-Fenetres {
  if ('BandeMon' -as [type]) { return }
  Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class BandeMon {
    delegate bool Visiteur(IntPtr h, IntPtr param);
    [DllImport("user32.dll")] static extern bool EnumThreadWindows(int tid, Visiteur cb, IntPtr param);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern bool SystemParametersInfo(uint action, uint param, out Rect r, uint flags);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out Rect r);
    [DllImport("user32.dll")] static extern int GetSystemMetrics(int index);
    struct Rect { public int x, y, droite, bas; }
    // scripts/bande.gd : grand format (64), repli (48 par ligne) ou une à
    // deux lignes alignées sur le bas de la barre des tâches (40 à 48).
    public static bool Position(int x, int y, int droite, int bas,
                                int gaucheUtile, int hautUtile, int droiteUtile, int basUtile, int basEcran) {
        if (x < gaucheUtile || droite > droiteUtile || y < hautUtile || bas > basEcran) return false;
        int h = bas - y;
        bool enBord = bas == basUtile || (hautUtile > 0 && basUtile == basEcran && y == hautUtile);
        if (h == 64) return enBord && x == gaucheUtile && droite == droiteUtile;
        if (droite - x < 320) return false;
        if (enBord && (h == 48 || h == 96)) return true;
        int barre = basEcran - basUtile;
        int ligne = Math.Min(48, barre);
        return barre >= 40 && bas == basEcran && (h == ligne || h == 2 * ligne);
    }
    public static bool Visible(System.Diagnostics.Process jeu) {
        // SPI_GETWORKAREA : rectangle utile de l'écran principal, hors barre des tâches.
        // https://learn.microsoft.com/windows/win32/api/winuser/nf-winuser-systemparametersinfow
        Rect zone;
        if (!SystemParametersInfo(0x0030, 0, out zone, 0)) return false;
        int basEcran = GetSystemMetrics(1); // SM_CYSCREEN
        bool ok = false;
        foreach (System.Diagnostics.ProcessThread t in jeu.Threads) {
            EnumThreadWindows(t.Id, (h, param) => {
                Rect r;
                ok = IsWindowVisible(h) && !IsIconic(h) && GetWindowRect(h, out r)
                     && Position(r.x, r.y, r.droite, r.bas, zone.x, zone.y, zone.droite, zone.bas, basEcran);
                return !ok;
            }, IntPtr.Zero);
            if (ok) break;
        }
        return ok;
    }
}
'@
}

function Get-Releve($Jeu, $Chrono, [switch]$EnRegime) {
  $Jeu.Refresh()
  if ($Jeu.HasExited) { throw "Processus $($Jeu.Id) disparu." }
  $taches = @(Get-Arbre $Jeu.Id)
  $temps = $Chrono.Elapsed.TotalSeconds
  $date = [DateTimeOffset]::Now
  if ($Jeu.HasExited) { throw "Processus $($Jeu.Id) disparu." }
  $gpu = $null; $erreurGpu = $null; $bande = $null
  if ($EnRegime) {
    $bande = [BandeMon]::Visible($Jeu)
    $filtre = ($taches | ForEach-Object { "Name LIKE 'pid[_]$($_.Id)[_]%'" }) -join ' OR '
    try {
      $lignes = Get-CimInstance Win32_PerfRawData_GPUPerformanceCounters_GPUEngine -Filter $filtre -Property Name, UtilizationPercentage, Timestamp_Sys100NS
      $gpu = ConvertTo-CompteursGpu $lignes $taches.Id
    } catch { $erreurGpu = $_.Exception.Message }
  }
  [pscustomobject]@{
    Date = $date.ToString('o'); Age = ($date.LocalDateTime - $Jeu.StartTime).TotalSeconds
    Temps = $temps; Taches = $taches; Bande = $bande; Gpu = $gpu; ErreurGpu = $erreurGpu
  }
}

if ($MyInvocation.InvocationName -eq '.') { return } # Les tests appellent les calculs avec des données fixes.

$inv = [Globalization.CultureInfo]::InvariantCulture
$coeurs = [Environment]::ProcessorCount
$depart = [Collections.Generic.List[object]]::new()
$serie = [Collections.Generic.List[object]]::new()
$bilan = $null
try {
  $jeu = Get-Process -Id $Processus -ErrorAction SilentlyContinue
  if (!$jeu) { throw "Processus $Processus introuvable." }
  if ($Rapport -and (Test-Path -LiteralPath $Rapport)) { throw "Rapport déjà présent : $Rapport" }
  $chrono = [Diagnostics.Stopwatch]::StartNew()
  Initialize-Fenetres
  while (((Get-Date) - $jeu.StartTime).TotalSeconds -lt $Demarrage) {
    $lecture = Get-Releve $jeu $chrono
    if ($lecture.Age -lt $Demarrage) { $depart.Add($lecture) }
    $attente = [Math]::Min(500, ($Demarrage - $lecture.Age) * 1000)
    if ($attente -gt 0) { Start-Sleep -Milliseconds ([Math]::Ceiling($attente)) }
  }
  if ($depart.Count) {
    $initial = foreach ($r in $depart) { Get-Totaux $r.Taches }
    $pic = ($initial | Measure-Object Mo -Maximum).Maximum
    $engage = ($initial | Measure-Object EngageMo -Maximum).Maximum
    Write-Output ([string]::Format($inv, "Démarrage (avant {0} s, non jugé) : pics travail {1:0.00} Mo, engagement privé {2:0.00} Mo, {3} relevés", $Demarrage, $pic, $engage, $depart.Count))
  } else { Write-Output 'Démarrage : non mesuré.' }

  $serie.Add((Get-Releve $jeu $chrono -EnRegime))
  # Partir après le premier compteur GPU, lu un peu après la première lecture CPU.
  $origine = $chrono.Elapsed.TotalSeconds
  do {
    $pause = $origine + $serie.Count - $chrono.Elapsed.TotalSeconds
    if ($pause -gt 0) { Start-Sleep -Milliseconds ([Math]::Ceiling(1000 * $pause)) }
    $serie.Add((Get-Releve $jeu $chrono -EnRegime))
  } while ($serie[-1].Temps - $origine -lt $Secondes)
  $bilan = Get-Bilan $serie $coeurs $MemoireMaxMo $ProcesseurMaxPourcent $Secondes
} catch {
  $bilan = [pscustomobject]@{ Code = 2; Motif = $_.Exception.Message }
}

if ($Rapport) {
  $donnees = [ordered]@{
    Processus = $Processus; ProcesseursLogiques = $coeurs; Secondes = $Secondes; Demarrage = $Demarrage
    MemoireMaxMo = $MemoireMaxMo; ProcesseurMaxPourcent = $ProcesseurMaxPourcent
    MethodeGpu = 'Win32_PerfRawData_GPUPerformanceCounters_GPUEngine, delta UtilizationPercentage / delta Timestamp_Sys100NS, somme par moteur, maximum par intervalle'
    Bilan = $bilan; DemarrageReleves = $depart; Releves = $serie
  }
  try {
    $donnees | ConvertTo-Json -Depth 9 | Out-File -LiteralPath $Rapport -NoClobber -Encoding utf8
  } catch { Write-Output "Rapport non écrit : $($_.Exception.Message)"; exit 2 }
}
if ($null -eq $bilan.Duree) { Write-Output "Non mesuré : $($bilan.Motif)"; exit 2 }
Write-Output ([string]::Format($inv, "Durée : {0:0.000} s, {1} relevés, {2} processeurs logiques", $bilan.Duree, $serie.Count, $coeurs))
Write-Output ([string]::Format($inv, "Mémoire de travail : max {0:0.000} Mo, moyenne {1:0.00} Mo, fin {2:0.00} Mo (seuil < {3} Mo)", $bilan.PicMo, $bilan.MoyenneMo, $bilan.FinMo, $MemoireMaxMo))
Write-Output ([string]::Format($inv, "Mémoire privée engagée : max {0:0.00} Mo, fin {1:0.00} Mo", $bilan.PicEngageMo, $bilan.FinEngageMo))
Write-Output ([string]::Format($inv, "Processeur : {0:0.0000} % de la machine ({1:0.0000} s de processeur, seuil < {2} %)", $bilan.CpuPourcent, $bilan.CpuSecondes, $ProcesseurMaxPourcent))
foreach ($p in $serie[-1].Taches) {
  $compteur = Get-CimInstance Win32_PerfRawData_PerfProc_Process -Filter "IDProcess=$($p.Id)" -ErrorAction SilentlyContinue
  $prive = if ($null -ne $compteur.WorkingSetPrivate) { ($compteur.WorkingSetPrivate / 1MB).ToString('0.00', $inv) + ' Mo' } else { 'non mesurée' }
  Write-Output ([string]::Format($inv, "  {0}#{1} : travail {2:0.00} Mo (dont part privée {3}), engagement privé {4:0.00} Mo", $p.Nom, $p.Id, ($p.Travail / 1MB), $prive, ($p.Engage / 1MB)))
}
if ($bilan.Motif) {
  Write-Output "GPU non mesuré : $($bilan.Motif)"
} else {
  Write-Output ([string]::Format($inv, "GPU Windows par PID (moteur le plus occupé) : moyenne {0:0.0000} %, pic {1:0.0000} % sur {2} en {3:0.000} s", $bilan.GpuMoyen, $bilan.GpuPic, $bilan.MoteurPic, $bilan.GpuSecondes))
}
if ($bilan.SeuilAtteint) { Write-Output 'SEUIL ATTEINT OU DÉPASSÉ' }
if ($bilan.Code -eq 0) { Write-Output 'DANS LES SEUILS' }
exit $bilan.Code
