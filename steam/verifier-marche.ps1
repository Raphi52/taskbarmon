# Contrôle local par défaut. Seuls Sonde et Sonde480 interrogent Steam, en lecture seule.
# Publication refuse de certifier les démarches privées. Voir A-FAIRE-PAR-RAPHAEL.md.
param(
    [ValidateSet('Local','Reel','Sonde','Sonde480','Publication')][string]$Mode = 'Local',
    [string]$Distribution,
    [string]$DossierCatalogue = (Join-Path $PSScriptRoot '..\.outils\preparation-steam\caravane-en'),
    [string]$Godot = (Join-Path $PSScriptRoot '..\.outils\godot\Godot_v4.7.2-stable_win64_console.exe'),
    [string]$AppId,
    [string]$BaseHttps,
    [switch]$Tests
)
$ErrorActionPreference = 'Stop'
$racine = Split-Path $PSScriptRoot
$reel = $Mode -in 'Reel','Sonde','Publication'
trap {
    [Console]::Error.WriteLine("Contrôle refusé. $($_.Exception.Message) Publication interdite.")
    exit 1
}
function Refuser-Publication([string]$Motif) {
    [Console]::Error.WriteLine("PUBLICATION REFUSÉE. $Motif Voir steam\A-FAIRE-PAR-RAPHAEL.md.")
    exit 2
}

# Godot monte le PCK comme unique source de ressources. Pas d'autoload ni de DLL du paquet.
function Read-Paquet([string]$Chemin) {
    $rep = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ('Mon-pck-' + [guid]::NewGuid().ToString('N')))
    $vide = New-Item -ItemType Directory -Path "$rep\vide"
    $inspecteur = "$rep\lecture.gd"
    [IO.File]::WriteAllText($inspecteur, @'
extends SceneTree
var entrees := {}
func _initialize() -> void:
    if not ProjectSettings.load_resource_pack(OS.get_cmdline_user_args()[0]):
        quit(1)
        return
    lire("res://")
    print("PCK ", JSON.stringify(entrees))
    quit()
func lire(dossier: String) -> void:
    for nom: String in DirAccess.get_files_at(dossier):
        var chemin := dossier.path_join(nom)
        entrees[chemin.trim_prefix("res://")] = FileAccess.get_sha256(chemin)
    for sous_dossier: String in DirAccess.get_directories_at(dossier):
        lire(dossier.path_join(sous_dossier))
'@)
    $ErrorActionPreference = 'Continue'
    $journal = & $Godot --headless --path $vide.FullName --script $inspecteur -- $Chemin 2>&1 | ForEach-Object { "$_" }
    $lignes = @($journal -cmatch '^PCK ')
    if ($LASTEXITCODE -ne 0 -or $lignes.Count -ne 1 -or $journal -match '^\s*(SCRIPT ERROR|ERROR):') {
        throw 'Lecture du PCK hors du projet impossible.'
    }
    return ($lignes[0].Substring(4) | ConvertFrom-Json)
}

function Assert-Distribution {
    $attendus = 'TaskbarMon.exe','TaskbarMon.pck','sonde_plein_ecran.exe','libgodotsteam.windows.template_release.x86_64.dll','steam_api64.dll'
    $contenu = Get-ChildItem -LiteralPath $Distribution -Force
    if (!$contenu -or (Compare-Object $attendus $contenu.Name -CaseSensitive) -or
        ($contenu | Where-Object { $_.PSIsContainer -or !$_.Length -or ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) })) {
        throw 'Dossier incomplet ou inattendu. Exiger les cinq binaires, sans steam_appid.txt, réglage, sauvegarde ni autre fichier.'
    }
    foreach ($nom in $attendus[2..4]) {
        $original = if ($nom -like '*.dll') { "$racine\addons\godotsteam\win64\$nom" } else { "$racine\natif\$nom" }
        if ((Get-FileHash -LiteralPath $original).Hash -ne (Get-FileHash -LiteralPath "$Distribution\$nom").Hash) {
            throw "Binaire différent du projet ($nom)."
        }
    }

    $paquet = Read-Paquet "$Distribution\TaskbarMon.pck"
    $fichiers = @($paquet.PSObject.Properties.Name)
    $prevus = @('project.binary','.godot/extension_list.cfg','.godot/global_script_class_cache.cfg','.godot/uid_cache.bin',
        'addons/godotsteam/godotsteam.gdextension','assets/polices/NotoSansSC-Regular.otf.import','traductions/interface.csv.import',
        'traductions/interface.en.translation','traductions/interface.fr.translation','traductions/interface.zh_CN.translation')
    $sources = Get-ChildItem -LiteralPath "$racine\scripts","$racine\scenes" -Recurse -File |
        Where-Object { $_.Extension -in '.gd','.tscn' -and $_.BaseName -ne 'apercu_panneau' }
    foreach ($f in $sources) {
        $nom = $f.FullName.Substring($racine.Length+1).Replace('\','/')
        $prevus += "$nom.remap"
        if ($f.Extension -eq '.gd') { $prevus += "$($nom)c" }
        else { $prevus += ".godot/exported/*/export-*-$($f.BaseName).scn" }
    }
    $prevus += '.godot/imported/NotoSansSC-Regular.otf-*.fontdata'
    # Les dix portraits ont tous le même nom. Exiger le chemin exact de chaque
    # texture déclaré par Godot, jamais un joker commun à tous les stade1.png.
    $images = git -C $racine -c core.quotepath=false ls-files -- 'assets/caravane/*.png' 'assets/competences/*.png' 'assets/creatures/*/stade1.png'
    if ($LASTEXITCODE -ne 0 -or !$images) { throw 'Illustrations du jeu introuvables.' }
    foreach ($image in $images) {
        $import = Get-Content -LiteralPath "$racine\$image.import" -Encoding UTF8
        $chemins = @($import -cmatch '^path=')
        if ($chemins.Count -ne 1 -or $chemins[0] -cnotmatch '^path="res://(\.godot/imported/[a-z0-9_]+\.png-[0-9a-f]{32}\.ctex)"$') {
            throw "Texture absente ou ambiguë ($image)."
        }
        $texture = $Matches[1]
        if ($prevus -contains $texture) { throw "Texture en double ($image)." }
        # -Tests vient de réimporter les sources avec le même moteur.
        if ($Tests -and $paquet.$texture -ne (Get-FileHash -LiteralPath "$racine\$texture").Hash) {
            throw "Texture absente ou différente dans le paquet ($image)."
        }
        $prevus += "$image.import", $texture
    }
    # Godot garde aussi le PNG d'origine de l'icône de fenêtre dans le paquet.
    $icone = 'assets/creatures/bouloche/stade1.png'
    $bruts = @{ 'steam/itemdefs.json' = $catalogue; $icone = (Join-Path $racine $icone) }
    foreach ($notice in 'addons/godotsteam/license.md','assets/polices/OFL.txt') {
        $bruts[$notice] = Join-Path $racine $notice
    }
    foreach ($nom in 'aventure','competences','croisement','equilibrage','especes','recettes') {
        $bruts["donnees/$nom.json"] = "$racine\donnees\$nom.json"
    }
    foreach ($nom in $bruts.Keys) {
        $prevus += $nom
        if ($paquet.$nom -ne (Get-FileHash -LiteralPath $bruts[$nom]).Hash) {
            throw "Absent ou différent dans le paquet : $nom. Vérifier mode, AppID et version des données."
        }
    }
    foreach ($motif in $prevus) {
        $noms = @($fichiers -clike $motif)
        if ($noms.Count -ne 1 -or $paquet.($noms[0]) -notmatch '^[0-9a-f]{64}$') { throw "Ressource absente ou ambiguë ($motif)." }
    }
    if ($prevus.Count -ne $fichiers.Count) { throw 'Fichiers en trop dans le PCK. Vérifier les exclusions.' }
    $sources += Get-Item -LiteralPath "$racine\project.godot","$racine\steam\itemdefs.json","$racine\export_presets.cfg"
    $sources += Get-Item -LiteralPath @($bruts.Values)
    $sources += Get-ChildItem -LiteralPath "$racine\addons\godotsteam","$racine\traductions","$racine\assets" -File -Recurse
    $derniere = $sources | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
    foreach ($nom in $attendus[0..1]) {
        $f = Get-Item -LiteralPath "$Distribution\$nom"
        if ($f.LastWriteTimeUtc -le $derniere.LastWriteTimeUtc) { throw "$nom périmé par rapport à $($derniere.Name)." }
        Write-Output "$nom $($f.LastWriteTime.ToString('s')) SHA256 $((Get-FileHash -LiteralPath $f.FullName).Hash)"
    }
    Write-Output "Dernière source $($derniere.Name) $($derniere.LastWriteTime.ToString('s')). $($fichiers.Count) fichiers dans le PCK, sept JSON et deux notices identiques. DLL et sonde conformes."
}

if ($reel -and (!$AppId -or $AppId -eq '480' -or !$BaseHttps)) {
    Refuser-Publication 'Fournir le vrai -AppId autorisé (480 est Spacewar), -BaseHttps publique et le catalogue Reel du même export.'
}
if (!$Distribution) { throw 'Préciser -Distribution avec le dossier à vérifier (en local : .\build\windows).' }
$Distribution = (Resolve-Path -LiteralPath $Distribution).Path
$Godot = (Resolve-Path -LiteralPath $Godot).Path
$DossierCatalogue = (Resolve-Path -LiteralPath $DossierCatalogue).Path
$catalogue = Join-Path $DossierCatalogue $(if ($reel) { 'itemdefs.json' } else { 'apercu.hors-ligne.json' })
$version = if ($reel) { 'Reel' } else { 'Apercu' }
# Le banc importe les polices et les images dont dépend le contrôle du catalogue.
if ($Tests) {
    $env:TASKBARMON_EXPORT = $Distribution
    & "$racine\lancer-tests.ps1" -Godot $Godot
    if ($LASTEXITCODE -ne 0) { throw 'Banc Godot en échec.' }
}
& "$PSScriptRoot\preparer-catalogue.ps1" -Mode $version -Dossier $DossierCatalogue -Godot $Godot -Verifier -AppId $AppId -BaseHttps $BaseHttps
if ($Tests) {
    & "$racine\tests\steam\verifier-catalogue.ps1" -Dossier $DossierCatalogue -Godot $Godot
    & "$racine\tests\verifier-legerete.ps1"
}
Assert-Distribution
Write-Output 'Contrôle local réussi. Aucun droit au marché démontré.'
if ($Mode -eq 'Publication') {
    Refuser-Publication 'Restent les preuves privées Valve, les images publiques, le schéma enregistré, les limites partagées, les échanges, le marché, les délais, la commission et les essais autorisés à deux comptes.'
}
if ($Mode -in 'Sonde','Sonde480') {
    $option = '--lecture'
    if (!$reel) { $option = '--spacewar'; $AppId = '480' }
    # Le moteur console exécute la sonde externe sur le PCK vérifié. Son extension
    # de diagnostic reste hors distribution, et aucun steam_appid.txt ne peut imposer 480.
    $probe = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ('Mon-lecture-' + [guid]::NewGuid().ToString('N')))
    $extension = "$racine\addons\godotsteam\win64\libgodotsteam.windows.template_debug.x86_64.dll"
    Copy-Item -LiteralPath $Godot,($Godot -replace '_console.exe$','.exe'),$extension,"$Distribution\steam_api64.dll" -Destination $probe.FullName
    $moteur = Join-Path $probe.FullName (Split-Path $Godot -Leaf)
    $script = Join-Path $racine 'tests\steam\sonde_steam.gd'
    # Ne pas transmettre les sorties natives de Steam (identifiants possibles).
    Push-Location -LiteralPath $probe.FullName
    try {
        $ErrorActionPreference = 'Continue'
        $journal = & $moteur --headless --main-pack "$Distribution\TaskbarMon.pck" -s $script -- --sans-steam $option $AppId res://steam/itemdefs.json 2>&1 |
            ForEach-Object { "$_" }
        $code = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = 'Stop'
        Pop-Location
    }
    $bilan = @($journal -cmatch '^SONDE ')
    $bilan | Write-Output
    if ($code -ne 0 -or $bilan.Count -ne 1 -or $bilan[0] -cnotmatch '^SONDE OK ' -or
        $journal -match '^\s*(SCRIPT ERROR|ERROR):|already initialized') { throw 'Sonde Steam non confirmée.' }
}
exit 0
