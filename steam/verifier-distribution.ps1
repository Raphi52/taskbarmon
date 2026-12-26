# Contrôle du dossier Windows, avant installation et lors de la vérification du marché.
# Godot monte le PCK comme unique source de ressources. Pas d'autoload ni de DLL du paquet.
function Read-Paquet([string]$Chemin, [string]$Godot) {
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

function Assert-DossierWindows([string]$Distribution) {
    $attendus = 'TaskbarMon.exe','TaskbarMon.pck','sonde_plein_ecran.exe','libgodotsteam.windows.template_release.x86_64.dll','steam_api64.dll'
    $rep = Get-Item -LiteralPath $Distribution -Force
    if (!$rep.PSIsContainer -or ($rep.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Dossier Windows attendu sans redirection : $Distribution."
    }
    $contenu = Get-ChildItem -LiteralPath $Distribution -Force
    if (!$contenu -or (Compare-Object $attendus $contenu.Name -CaseSensitive) -or
        ($contenu | Where-Object { $_.PSIsContainer -or !$_.Length -or ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) })) {
        throw 'Dossier incomplet ou inattendu. Exiger les cinq binaires, sans steam_appid.txt, réglage, sauvegarde ni autre fichier.'
    }
}

function Assert-Distribution {
    param(
        [Parameter(Mandatory)][string]$Distribution,
        [Parameter(Mandatory)][string]$Godot,
        [Parameter(Mandatory)][string]$Catalogue,
        [string]$ProjetImporte
    )
    $racine = Split-Path $PSScriptRoot
    Assert-DossierWindows $Distribution
    foreach ($nom in 'sonde_plein_ecran.exe','libgodotsteam.windows.template_release.x86_64.dll','steam_api64.dll') {
        $original = if ($nom -like '*.dll') { "$racine\addons\godotsteam\win64\$nom" } else { "$racine\natif\$nom" }
        if ((Get-FileHash -LiteralPath $original).Hash -ne (Get-FileHash -LiteralPath "$Distribution\$nom").Hash) {
            throw "Binaire différent du projet ($nom)."
        }
    }

    $paquet = Read-Paquet "$Distribution\TaskbarMon.pck" $Godot
    $fichiers = @($paquet.PSObject.Properties.Name)
    $prevus = @('project.binary','.godot/extension_list.cfg','.godot/global_script_class_cache.cfg','.godot/uid_cache.bin',
        'addons/godotsteam/godotsteam.gdextension','assets/polices/NotoSansSC-Regular.otf.import','assets/polices/Nunito.ttf.import','traductions/interface.csv.import',
        'traductions/interface.en.translation','traductions/interface.fr.translation','traductions/interface.zh_CN.translation')
    $sources = Get-ChildItem -LiteralPath "$racine\scripts","$racine\scenes" -Recurse -File |
        Where-Object { $_.Extension -in '.gd','.tscn' -and $_.BaseName -ne 'apercu_panneau' }
    foreach ($f in $sources) {
        $nom = $f.FullName.Substring($racine.Length+1).Replace('\','/')
        $prevus += "$nom.remap"
        if ($f.Extension -eq '.gd') { $prevus += "$($nom)c" }
        else { $prevus += ".godot/exported/*/export-*-$($f.BaseName).scn" }
    }
    $prevus += '.godot/imported/NotoSansSC-Regular.otf-*.fontdata', '.godot/imported/Nunito.ttf-*.fontdata'
    # Le catalogue du jeu fait foi, indépendamment des filtres de copie de l'export.
    $especes = (Get-Content -LiteralPath "$racine\donnees\especes.json" -Raw -Encoding UTF8 | ConvertFrom-Json).especes
    $portraits = @(foreach ($espece in $especes) {
        foreach ($dessin in @($espece.images) + $espece.variantes) {
            foreach ($stade in 'stade1','stade2') {
                if ($dessin.$stade -cnotmatch '^res://(assets/creatures/[a-z0-9_]+/[a-z0-9_-]+\.png)$') {
                    throw "Portrait invalide ou absent ($($espece.id), $stade)."
                }
                $Matches[1]
            }
        }
    })
    if (!$portraits.Count) { throw 'Catalogue de portraits vide.' }
    $manquants = @($portraits | Where-Object { "$_.import" -cnotin $fichiers })
    if ($manquants.Count) { throw "$($manquants.Count) portraits absents du PCK sur $($portraits.Count), dont $($manquants[0])." }
    $images = git -C $racine -c core.quotepath=false ls-files -- 'assets/caravane/*.png' 'assets/competences/*.png' 'assets/cosmetiques/*.png' 'assets/interface/*.png' `
        'assets/paysages/*.png' 'assets/village/*.png' 'assets/creatures/*-nu.png' `
        'assets/objets/*.png'
    if ($LASTEXITCODE -ne 0 -or !$images) { throw 'Illustrations du jeu introuvables.' }
    foreach ($image in @($images) + $portraits) {
        $import = Get-Content -LiteralPath "$racine\$image.import" -Encoding UTF8
        $chemins = @($import -cmatch '^path=')
        if ($chemins.Count -ne 1 -or $chemins[0] -cnotmatch '^path="res://(\.godot/imported/[a-z0-9_-]+\.png-[0-9a-f]{32}\.ctex)"$') {
            throw "Texture absente ou ambiguë ($image)."
        }
        $texture = $Matches[1]
        if ($prevus -contains $texture) { throw "Texture en double ($image)." }
        # À l'export ou après les tests, comparer aussi les octets de chaque texture.
        if ($ProjetImporte -and $paquet.$texture -ne (Get-FileHash -LiteralPath "$ProjetImporte\$texture").Hash) {
            throw "Texture absente ou différente dans le paquet ($image)."
        }
        $prevus += "$image.import", $texture
    }
    # Godot garde aussi le PNG d'origine de l'icône de fenêtre dans le paquet.
    $icone = 'assets/creatures/bouloche/stade1.png'
    $bruts = @{ 'steam/itemdefs.json' = $catalogue; $icone = (Join-Path $racine $icone) }
    foreach ($notice in 'addons/godotsteam/license.md','assets/polices/OFL.txt','assets/polices/OFL-nunito.txt') {
        $bruts[$notice] = Join-Path $racine $notice
    }
    foreach ($nom in 'aventure','competences','cosmetiques','croisement','equilibrage','especes','recettes') {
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
    foreach ($nom in 'TaskbarMon.exe','TaskbarMon.pck') {
        $f = Get-Item -LiteralPath "$Distribution\$nom"
        if ($f.LastWriteTimeUtc -le $derniere.LastWriteTimeUtc) { throw "$nom périmé par rapport à $($derniere.Name)." }
        Write-Output "$nom $($f.LastWriteTime.ToString('s')) SHA256 $((Get-FileHash -LiteralPath $f.FullName).Hash)"
    }
    Write-Output "Dernière source $($derniere.Name) $($derniere.LastWriteTime.ToString('s')). $($fichiers.Count) fichiers dans le PCK, $($portraits.Count) portraits, huit JSON et deux notices identiques. DLL et sonde conformes."
}
