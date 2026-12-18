# Test d'intégration sans écran. Il met réellement à jour build\windows deux fois.
param(
    [string]$Godot = (Join-Path $PSScriptRoot '..\.outils\godot\Godot_v4.7.2-stable_win64_console.exe'),
    # Export local de confiance uniquement : après les contrôles statiques, Godot joue ses scripts.
    [string]$Distribution,
    # Le banc lit le texte en UTF-8. OS.execute perd les caractères chinois sur la sortie Windows.
    [string]$JournalUtf8
)
$ErrorActionPreference = 'Stop'
$Godot = (Resolve-Path -LiteralPath $Godot).Path
$racine = Split-Path $PSScriptRoot
$build = Join-Path $racine 'build'
$jeu = Join-Path $build 'windows'
$paquet = Join-Path $jeu 'TaskbarMon.pck'
. "$racine\steam\verifier-distribution.ps1"
. "$PSScriptRoot\steam\verifier-profils-pck.ps1"

function Invoke-ExportTeste([int]$Code, [string[]]$Options, [string]$Motif) {
    $ErrorActionPreference = 'Continue'
    $journal = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$racine\exporter.ps1" -Godot $Godot @Options 2>&1 |
        ForEach-Object { "$_" }
    $resultat = $LASTEXITCODE
    $journal | Write-Output
    if ($resultat -ne $Code) { throw "Export terminé en code $resultat au lieu de $Code." }
    if ($Motif -and !($journal -cmatch $Motif)) { throw "Refus inattendu, motif attendu : $Motif" }
}

# Sans le projet, ni ses imports en cache, ni la liste fournie par Assert-Distribution.
# Les PNG sources servent seulement de référence après décodage de la texture du paquet.
function Test-ContenuPaquet([string]$Pck, [string]$Rep) {
    $sonde = Join-Path $rep 'contenu.gd'
    [IO.File]::WriteAllText($sonde, @'
extends SceneTree

func _initialize() -> void:
    var args := OS.get_cmdline_user_args()
    if not ProjectSettings.load_resource_pack(args[0]):
        quit(1)
        return
    # Identifier le jeu avant --main-pack, sans démarrer ses scripts ni ses extensions.
    var extension := "addons/godotsteam/godotsteam.gdextension"
    if FileAccess.get_file_as_string("res://.godot/extension_list.cfg").strip_edges() != "res://" + extension \
            or FileAccess.get_sha256("res://" + extension) != FileAccess.get_sha256(args[1].path_join(extension)):
        refuser("Extension étrangère au projet.")
        return
    for chemin in ["project.binary", "scenes/bande.tscn.remap", "scripts/bande.gdc", "scripts/jeu/jeu.gdc",
            "scripts/interface/collection.gdc", "scripts/interface/interface.gdc", "scripts/en_ligne/service_en_ligne.gdc"]:
        if not FileAccess.file_exists("res://" + chemin):
            refuser("Export de Taskbar Mon attendu : " + chemin)
            return
    var recettes: Dictionary = lire("res://donnees/recettes.json").recettes
    var places := {}
    for recette: Dictionary in recettes.values():
        var place: String = recette.emplacement
        places[place] = places.get(place, 0) + 1
    if recettes.size() != 24 or places != {"main":4, "tete":4, "corps":4, "cou":4, "dos":4, "pieds":4}:
        refuser("%d recettes, emplacements %s" % [recettes.size(), places])
        return
    var attendues: Array = lire(args[1].path_join("donnees/especes.json")).especes.map(identifiant)
    var presentes: Array = lire("res://donnees/especes.json").especes
    if attendues.size() != 40 or presentes.map(identifiant) != attendues or attendues.any(func(id): return attendues.count(id) != 1):
        refuser("40 espèces distinctes et identiques aux sources attendues")
        return
    for espece: Dictionary in presentes:
        if espece.variantes.size() != 3:
            refuser("Trois variantes attendues pour " + espece.id)
            return
        for indice in range(4):
            var dessin: Dictionary = espece.images if indice == 0 else espece.variantes[indice - 1]
            var suffixe := "" if indice == 0 else "-v%d" % indice
            for stade: String in ["stade1", "stade2"]:
                var nom := "assets/creatures/%s/%s%s.png" % [espece.id, stade, suffixe]
                var chemin := "res://" + nom
                if dessin.get("indice", 0) != indice or dessin.get(stade) != chemin:
                    refuser("Mauvaise association dans le catalogue : " + nom)
                    return
                if not image_identique(chemin, args[1].path_join(nom), 512):
                    refuser("Portrait absent ou différent : " + nom)
                    return
        for cle: String in ["a1", "a2", "p1", "p2", "p3"]:
            var icone := "assets/competences/%s_%s.png" % [espece.id, cle]
            if not image_identique("res://" + icone, args[1].path_join(icone), 128):
                refuser("Icône absente ou différente : " + icone)
                return
    print("PCK_OK 24 recettes, 6 emplacements, %d x 8 = %d portraits et %d icônes identiques." % [
        presentes.size(), presentes.size() * 8, presentes.size() * 5])
    quit()

func identifiant(espece: Dictionary) -> String:
    return espece.id

func lire(chemin: String) -> Dictionary:
    return JSON.parse_string(FileAccess.get_file_as_string(chemin))

func image_identique(chemin: String, source: String, taille: int) -> bool:
    var importation := ConfigFile.new()
    if importation.load(chemin + ".import") != OK:
        return false
    var cible: String = importation.get_value("remap", "path", "")
    if cible.get_base_dir() != "res://.godot/imported" or not cible.ends_with(".ctex") or not FileAccess.file_exists(cible):
        return false
    var texture := load(cible) as Texture2D
    if texture == null or texture.get_size() != Vector2(taille, taille):
        return false
    var image := texture.get_image()
    image.clear_mipmaps()
    var attendu := Image.load_from_file(source)
    # À l'import sans perte, Godot étend les couleurs sous les bords transparents.
    attendu.fix_alpha_edges()
    return image.get_data() == attendu.get_data()

func refuser(motif: String) -> void:
    printerr(motif)
    quit(1)
'@)
    $ErrorActionPreference = 'Continue'
    $journal = & $Godot --headless --quit --path $Rep --script $sonde -- $Pck $racine 2>&1 | ForEach-Object { "$_" }
    $code = $LASTEXITCODE
    $journal | Write-Output
    # Le banc et la console interactive peuvent utiliser des pages de codes différentes.
    if ($code -ne 0 -or @($journal -cmatch '^PCK_OK ').Count -ne 1 -or $journal -match '^\s*(SCRIPT ERROR|ERROR):') {
        throw 'Contenu réel du PCK non confirmé.'
    }
}

function Test-PaquetWindows([string]$Dossier) {
    Assert-DossierWindows $Dossier
    $pck = (Resolve-Path -LiteralPath "$Dossier\TaskbarMon.pck").Path
    $rep = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ('Mon-export-' + [guid]::NewGuid()))
    $itineraire = $env:APPDATA
    $local = $env:LOCALAPPDATA
    $lecture = $null
    try {
        # Garder le même paquet en lecture seule du premier pixel à la dernière panne.
        $lecture = [IO.File]::OpenRead($pck)
        Write-Output "$pck SHA256 $((Get-FileHash -InputStream $lecture).Hash)"
        $env:APPDATA = $env:LOCALAPPDATA = (New-Item -ItemType Directory -Path "$rep\profil").FullName
        Test-ContenuPaquet $pck $rep.FullName
        Test-ProfilsPaquet $pck $rep.FullName $Godot
    } finally {
        if ($lecture) { $lecture.Dispose() }
        $env:APPDATA = $itineraire
        $env:LOCALAPPDATA = $local
        # Les sauvegardes des profils simulés dépassent parfois 260 caractères.
        # Windows PowerShell doit aussi pouvoir supprimer leurs copies .bak.
        $chemin = $rep.FullName
        if ($chemin -match '^[A-Za-z]:\\') { $chemin = '\\?\' + $chemin }
        Remove-Item -LiteralPath $chemin -Recurse -Force
    }
}

# L'export lit les fichiers suivis avec git ls-files. Un index privé présente la
# même sélection avec des fichiers absents. Aucun fichier du jeu n'est déplacé.
function Test-RefusFichiersManquants([string[]]$Absents, [string]$Motif) {
    $original = git -C $racine rev-parse --path-format=absolute --git-path index
    if ($LASTEXITCODE -ne 0 -or !$original) { throw 'Index du projet introuvable.' }
    $rep = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ('Mon-incomplet-' + [guid]::NewGuid()))
    $sortie = Join-Path $rep 'windows'
    $index = Join-Path $rep 'index'
    $precedent = $env:GIT_INDEX_FILE
    try {
        Copy-Item -LiteralPath $original -Destination $index
        $env:GIT_INDEX_FILE = $index
        git -C $racine update-index --force-remove -- @Absents
        if ($LASTEXITCODE -ne 0) { throw 'Retrait dans la copie de test impossible.' }
        Invoke-ExportTeste 1 @('-Sortie', $sortie) $Motif
        if (Test-Path -LiteralPath $sortie) { throw 'Paquet incomplet installé malgré le refus.' }
    } finally {
        $env:GIT_INDEX_FILE = $precedent
        if (Test-Path -LiteralPath $index) { Remove-Item -LiteralPath $index }
        if (!(Get-ChildItem -LiteralPath $rep -Force)) { [IO.Directory]::Delete($rep.FullName) }
    }
}

if ($JournalUtf8 -and !$Distribution) { throw 'Préciser -Distribution avec -JournalUtf8.' }
if ($Distribution) {
    if ($JournalUtf8) {
        $encodage = [Console]::OutputEncoding
        try {
            # PowerShell emploie aussi cette page de codes pour lire Godot.
            [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
            Test-PaquetWindows $Distribution | Out-File -LiteralPath $JournalUtf8 -NoClobber -Encoding UTF8
        } finally {
            [Console]::OutputEncoding = $encodage
        }
    } else {
        Test-PaquetWindows $Distribution
    }
    exit 0
}

$autres = @()
if (Test-Path -LiteralPath $build) {
    $autres = @(Get-ChildItem -LiteralPath $build -Directory -Force |
        Where-Object { $_.Name -ne 'windows' } | Select-Object -ExpandProperty Name)
}
Invoke-ExportTeste 0
$date = (Get-Item -LiteralPath $paquet).LastWriteTimeUtc
Invoke-ExportTeste 0
if ((Get-Item -LiteralPath $paquet).LastWriteTimeUtc -le $date) { throw 'Paquet non renouvelé.' }
Test-PaquetWindows $jeu

# Une erreur de préparation doit laisser le jeu en place, sans dossier de secours à nettoyer.
$avant = @(Get-ChildItem -LiteralPath $jeu -Force | Get-FileHash)
$absent = 'assets/creatures/bouloche/stade2-v3.png'
Test-RefusFichiersManquants @($absent, "$absent.import") ('\b1 portraits? absents? du PCK sur 320, dont ' + [regex]::Escape($absent))
foreach ($nom in 'assets/competences/geobon_a2.png.import','scripts/jeu/aventure.gd.uid') {
    Test-RefusFichiersManquants @($nom) ([regex]::Escape("$nom manque."))
}
Invoke-ExportTeste 1 @('-DossierCatalogue', (Join-Path $build 'catalogue-invalide'))
Invoke-ExportTeste 1 @('-Sortie', (Join-Path $build 'autre-version'))
$apres = @(Get-ChildItem -LiteralPath $jeu -Force | Get-FileHash)
if ($avant.Count -ne 5 -or (Compare-Object $avant $apres -Property Path,Hash)) {
    throw 'La version jouable a changé après un échec.'
}
$dossiers = @(Get-ChildItem -LiteralPath $build -Directory -Force | Select-Object -ExpandProperty Name)
if (Compare-Object ($autres + 'windows') $dossiers) { throw 'Un dossier supplémentaire subsiste.' }
Write-Output 'Deux mises à jour au même endroit, cinq refus attendus, cinq fichiers intacts.'
exit 0
