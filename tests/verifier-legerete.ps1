# Tests sans jeu, écran, ni carte graphique : powershell -NoProfile -File tests/verifier-legerete.ps1
# -Rejouer fichier.json contrôle aussi les mesures d'une vraie session (lots 7 et 8).
param([string]$Rejouer)
$ErrorActionPreference = 'Stop'
$scriptMesure = Join-Path $PSScriptRoot '..\mesurer-legerete.ps1'
if (-not (Get-Command $scriptMesure).Parameters.ContainsKey('Rapport')) { throw 'Mesure sans rapport vérifiable.' }
. $scriptMesure -Processus $PID

$nombre = 0
function Verifier([bool]$Condition, [string]$Cas) {
  if (-not $Condition) { throw "Échec : $Cas" }
  $script:nombre++
}
function Verifier-Rejet([scriptblock]$Action, [string]$Motif) {
  $erreur = ''
  try { & $Action | Out-Null } catch { $erreur = $_.Exception.Message }
  Verifier ($erreur -match $Motif) "attendu '$Motif', reçu '$erreur'"
}

# Même géométrie que position_compacte et calculer_rect_bande, en pixels.
Initialize-Fenetres
function Test-Position([int]$X, [int]$Y, [int]$Largeur, [int]$Hauteur, [int]$Haut=0, [int]$Bas=1032) {
  [BandeMon]::Position($X,$Y,$X+$Largeur,$Y+$Hauteur,0,$Haut,1920,$Bas,1080)
}
Verifier (Test-Position 120 984 365 48) 'repli au-dessus de la barre'
Verifier (Test-Position 1571 1032 349 48) 'compacte dans la barre'
Verifier (Test-Position 120 984 357 96) 'deux rangées dans la barre'
Verifier (Test-Position 0 1040 320 40 0 1040) 'barre basse de 40 px'
Verifier (Test-Position 0 968 1920 64) 'grand format'
Verifier (Test-Position 40 48 365 48 48 1080) 'barre haute'
Verifier (!(Test-Position -32000 -32000 365 48)) 'masquée'
Verifier (!(Test-Position 1572 984 349 48)) 'fenêtre partiellement hors écran'
Verifier (!(Test-Position 0 500 365 48)) 'bande flottante'
Verifier (!(Test-Position 0 430 864 602)) 'panneau au bord'
Verifier (!(Test-Position 0 984 319 48)) 'trop étroite'
Verifier (!(Test-Position 0 984 365 48 0 1040)) 'mauvaise hauteur de barre'

function Compteur($Id, $Moteur, $Temps, $Valeur) {
  [pscustomobject]@{
    Name = "pid_${Id}_luid_0x0_0x1_phys_0_eng_$Moteur"
    Timestamp_Sys100NS = $Temps
    UtilizationPercentage = $Valeur
  }
}
function Tache($Id, $Ticks, $Ws) {
  [pscustomobject]@{ Id = $Id; Creation = 'date1'; CpuTicks = $Ticks; Travail = $Ws; Engage = 90MB }
}
function Instant($Temps, $Cpu, $Ws, $Gpu) {
  [pscustomobject]@{
    Temps = $Temps; Taches = @((Tache 7 $Cpu $Ws), (Tache 8 100 1MB))
    Bande = $true; Gpu = $Gpu; ErreurGpu = $null
  }
}
# Le compteur du PID 70 ne doit jamais être imputé au PID 7. Le moteur 3D est partagé par 7 et 8.
function Echantillon($Temps, $Jeu, $Enfant, $Copie) {
  ConvertTo-CompteursGpu @(
    (Compteur 7 '0_engtype_3D' $Temps $Jeu)
    (Compteur 8 '0_engtype_3D' $Temps $Enfant)
    (Compteur 7 '1_engtype_Copy' $Temps $Copie)
    (Compteur 70 '2_engtype_3D' $Temps (10 * $Temps))
  ) @(7,8)
}
$a = Instant 0 3000000 148MB (Echantillon 1000 100 20 1)
$b = Instant 1 3100000 140MB (Echantillon 2000 200 70 101)
$c = Instant 4 3400000 130MB (Echantillon 5000 200 70 1001)
$c.Taches[1].CpuTicks += 200000
$serie = @($a, $b, $c)
$r = Get-Bilan $serie 4 150 1
Verifier ($r.Code -eq 0 -and $r.CpuPourcent -eq 0.375) 'CPU des deux processus / 4 s / 4 processeurs'
Verifier ($r.PicMo -eq 149 -and $r.PicEngageMo -eq 180) 'pic initial inclus, engagement distinct du seuil'
Verifier ($r.GpuMoyen -eq 26.25 -and $r.GpuPic -eq 30) 'moyenne pondérée, moteur le plus occupé par intervalle'
Verifier ($r.MoteurPic -like '*_1_engtype_Copy') 'moteur du pic et filtrage des identifiants'
Verifier ((Get-Bilan $serie 4 150 1 -SecondesMin 4).Code -eq 2) 'durée GPU insuffisante malgré 4 s côté CPU'
Verifier-Rejet { Get-Bilan @($a, (Instant 1 3000000 148MB $b.Gpu)) 4 150 1 } 'CPU'
Verifier ((Get-Bilan $serie 4 149 1).Code -eq 1) 'seuil mémoire personnalisé'
Verifier ((Get-Bilan $serie 4 150 0.375).Code -eq 1) 'seuil CPU personnalisé'
$b.Taches[0].Travail = 149MB
Verifier ((Get-Bilan $serie 4 150 1).Code -eq 1) '150 Mo exacts au milieu de la mesure'
$b.Taches[0].Travail++
Verifier ((Get-Bilan $serie 4 150 1).Code -eq 1) 'un octet au-dessus'
$b.Taches[0].Travail -= 2
$c.Taches[0].CpuTicks = 4400000
Verifier ((Get-Bilan $serie 4 150 1).Code -eq 1) '1 % exact'
$c.Taches[0].CpuTicks++
Verifier ((Get-Bilan $serie 4 150 1).Code -eq 1) 'CPU au-dessus'
$c.Taches[0].CpuTicks -= 2
Verifier ((Get-Bilan $serie 4 150 1).Code -eq 0) 'juste en dessous des deux limites, sans arrondi'

Verifier-Rejet { ConvertTo-CompteursGpu @() @(7) } 'aucun compteur'
Verifier-Rejet { ConvertTo-CompteursGpu @((Compteur 70 '0_engtype_3D' 100 50)) @(7) } 'aucun compteur'
Verifier-Rejet { ConvertTo-CompteursGpu @((Compteur 7 '0_engtype_3D' 100 $null)) @(7) } 'incomplet'
$ancien = $b.Gpu
foreach ($cas in @(
    @{ Nom='absent'; Donnees=$null }
    @{ Nom='figé'; Donnees=$a.Gpu }
    @{ Nom='rendu suspendu'; Donnees=(Echantillon 2000 100 20 1) }
    @{ Nom='seul un enfant utilise le GPU'; Donnees=(Echantillon 2000 100 70 1) }
    @{ Nom='compteur réinitialisé'; Donnees=(Echantillon 2000 50 70 101) }
    @{ Nom='un moteur disparu'; Donnees=(ConvertTo-CompteursGpu @((Compteur 7 '0_engtype_3D' 2000 200)) @(7)) }
)) {
  $b.Gpu = $cas.Donnees
  $r = Get-Bilan $serie 4 150 1
  Verifier ($r.Code -eq 2 -and $null -eq $r.GpuMoyen -and $null -eq $r.GpuPic -and $r.Motif) "GPU $($cas.Nom)"
}
$b.Gpu = $ancien
$b.ErreurGpu = 'Classe GPU indisponible'
$r = Get-Bilan $serie 4 150 1
Verifier ($r.Code -eq 2 -and $null -eq $r.GpuMoyen -and $r.Motif -eq $b.ErreurGpu) 'échec du fournisseur Windows'
$b.ErreurGpu = $null
$b.Temps = 0
Verifier-Rejet { Get-Bilan $serie 4 150 1 } 'temps'
$b.Temps = 1
$b.Taches[1].Engage = $null
Verifier-Rejet { Get-Bilan $serie 4 150 1 } 'incomplet'
$b.Taches[1].Engage = 90MB
$b.Taches[1].CpuTicks = $null
Verifier-Rejet { Get-Bilan $serie 4 150 1 } 'incomplet'
$b.Taches[1].CpuTicks = 100
$b.Bande = $false
Verifier-Rejet { Get-Bilan $serie 4 150 1 } 'bande'
$b.Bande = $true
$b.Taches[1].Creation = 'date2'
Verifier-Rejet { Get-Bilan $serie 4 150 1 } 'disparu'
$b.Taches = @($b.Taches[0])
Verifier-Rejet { Get-Bilan $serie 4 150 1 } 'disparu'
$b.Taches = @($a.Taches[1])
Verifier-Rejet { Get-Bilan $serie 4 150 1 } 'disparu'
$b.Taches = @($a.Taches[0],$a.Taches[1])
$b.Taches[0] = Tache 7 2900000 140MB
Verifier-Rejet { Get-Bilan $serie 4 150 1 } 'CPU'
$b.Taches[0] = Tache 7 3100000 $null
Verifier-Rejet { Get-Bilan $serie 4 150 1 } 'incomplet'
# Ancienne ligne de commande et vrai code de sortie Windows, sans dépendre de la présence du GPU.
$message = & "$PSHOME\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File $scriptMesure -Processus 2147483647 -Demarrage 0 -Secondes 1 -MemoireMaxMo 150 -ProcesseurMaxPourcent 1
Verifier ($LASTEXITCODE -eq 2 -and "$message" -match '2147483647') 'processus introuvable en ligne de commande'
if ($Rejouer) {
  $rapportLu = Get-Content -LiteralPath $Rejouer -Raw -Encoding UTF8 | ConvertFrom-Json
  $points = $rapportLu.Releves
  Verifier ($rapportLu.Demarrage -eq 10 -and $points[0].Age -ge 10) 'démarrage exclu'
  Verifier ($rapportLu.DemarrageReleves.Count -gt 0 -and
    $rapportLu.DemarrageReleves[-1].Age -lt 10) 'démarrage relevé à part'
  Verifier ($rapportLu.ProcesseurMaxPourcent -eq 1 -and $rapportLu.MemoireMaxMo -eq 150) 'limites du jeu'
  foreach ($point in $points) {
    if ($point.Taches[0].Id -ne $rapportLu.Processus -or $point.Taches.Nom -notcontains 'sonde_plein_ecran') {
      throw "Jeu ou sonde absents à $($point.Date)."
    }
    if (!$point.Gpu) { throw "GPU non mesuré à $($point.Date) : $($point.ErreurGpu)" }
    # Retrouver les types de la collecte. Windows PowerShell relit un double comme decimal.
    $point.Temps = [double]::Parse($point.Temps.ToString())
    $brut = @{}
    foreach ($propriete in $point.Gpu.Brut.PSObject.Properties) {
      if ($propriete.Name -notmatch '^pid_(\d+)_luid_' -or $point.Taches.Id -notcontains [int]$Matches[1] -or
          $null -eq $propriete.Value) { throw "Compteur étranger ou incomplet : $($propriete.Name)" }
      $brut[$propriete.Name] = $propriete.Value
    }
    $point.Gpu.Brut = $brut
  }
  $lu = Get-Bilan $points $rapportLu.ProcesseursLogiques 150 1 $rapportLu.Secondes
  Verifier ($lu.Duree -ge 60 -and $lu.GpuSecondes -ge 60) 'au moins 60 s de CPU et de GPU'
  foreach ($champ in 'Code','Duree','CpuSecondes','CpuPourcent','PicMo','MoyenneMo','FinMo',
      'PicEngageMo','FinEngageMo','GpuSecondes','GpuMoyen','GpuPic','MoteurPic') {
    $attendu = $rapportLu.Bilan.$champ
    if ($attendu -is [decimal]) { $attendu = [double]::Parse($attendu.ToString()) }
    Verifier ($lu.$champ -eq $attendu) "recalcul de $champ"
  }
  Verifier ($lu.Code -eq 0) "mesure incomplète ou seuil atteint : $($lu.Motif)"
}
Write-Output "$nombre contrôles réussis."
