# Vérifie les refus et les fichiers générés, sans réseau ni fenêtre.
param(
    [string]$Dossier,
    [string]$Godot
)
$ErrorActionPreference = 'Stop'
$racine = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$outil = Join-Path $racine 'steam\preparer-catalogue.ps1'
# Conserver les arguments du test en dehors des paramètres du script chargé.
$cible = $Dossier
$moteur = $Godot
. $outil

function Assert-Refus([scriptblock]$Action, [string]$Motif) {
    try { & $Action | Out-Null }
    catch {
        if ($_.Exception.Message -notmatch $Motif) { throw }
        Write-Output "Refus attendu ($Motif)"
        return
    }
    throw "Accepté à tort ($Motif)"
}

# Dossier neuf. Aucun test ne modifie les entrées du dépôt ou les fichiers du rendu.
$temp = Join-Path ([IO.Path]::GetTempPath()) ('catalogue-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($temp)
$source = Get-Content -LiteralPath (Join-Path $racine 'steam\itemdefs.json') -Raw -Encoding UTF8
$especes = (Get-Content -LiteralPath (Join-Path $racine 'donnees\especes.json') -Raw -Encoding UTF8 | ConvertFrom-Json).especes
$niveaux = (Get-Content -LiteralPath (Join-Path $racine 'donnees\aventure.json') -Raw -Encoding UTF8 | ConvertFrom-Json).niveaux
# Entièrement synthétiques et jamais contactés. Seul le fichier temporaire sert de témoin.
$base = "https://cdn-$([guid]::NewGuid().ToString('N')).fr/images/v1"
$id = [string](Get-Random -Minimum 3010000 -Maximum 3110000)
foreach ($faux in @('', '0', '480', '0480', '4000000', '1234567', '999999', '4294967296', '1.2')) {
    Assert-Refus { Get-BaseCatalogue Reel $faux $base } 'AppID'
}
foreach ($url in @('', 'http://cdn.fr', 'https://localhost', 'https://127.0.0.1', 'https://cdn.test',
        'https://example.com/images', 'https://cdn.example.org', 'https://mon-domaine.fr', 'https://cdn-fictif.fr',
        'https://user@cdn.fr', "$base/../", "$base?q=1", "$base#ici", "$base//", "$base/placeholder")) {
    Assert-Refus { Get-BaseCatalogue Reel $id $url } 'HTTPS'
}
Assert-Refus { Get-BaseCatalogue Apercu $id $base } 'aperçu'
Assert-Refus { Get-BaseCatalogue '' '' '' } 'Mode'
$prefixe = Get-BaseCatalogue Reel $id "$base/"
if ($prefixe -cne "$base/") { throw 'Base modifiée' }
function New-ExempleCatalogue([scriptblock]$Mutation) {
    $entree = $source | ConvertFrom-Json
    $rare = @($entree.items | Where-Object variante)[0]
    $tirage = @($entree.items | Where-Object boss)[0]
    $reserve = @($entree.items | Where-Object cosmetique)[0]
    & $Mutation
    New-SchemaCatalogue $entree $especes $niveaux $id $prefixe
}
Assert-Refus { New-ExempleCatalogue { $rare.itemdefid = $tirage.itemdefid } } 'identifiant'
Assert-Refus { New-ExempleCatalogue { $entree.appid = '480' } } 'source'
Assert-Refus { New-ExempleCatalogue { $rare.type = @('item') } } 'type'
Assert-Refus { New-ExempleCatalogue { $rare.name_color = '#bad' } } 'couleur'
Assert-Refus { New-ExempleCatalogue { $rare.variante = 0 } } 'variante'
Assert-Refus { New-ExempleCatalogue { $rare.variante = 1.1 } } 'variante'
Assert-Refus { New-ExempleCatalogue { $rare.espece = 'inconnue' } } 'espèce'
Assert-Refus { New-ExempleCatalogue { $rare.name_french = 'autre' } } 'traduction'
Assert-Refus { New-ExempleCatalogue { $tirage.name_french = '??? Amewthyst' } } 'traduction'
Assert-Refus { New-ExempleCatalogue { $rare.description = $rare.description.Replace('mine','kitchen') } } 'traduction'
Assert-Refus { New-ExempleCatalogue { $rare.description_schinese = $rare.description_schinese.Replace('矿场','厨房') } } 'traduction'
Assert-Refus { New-ExempleCatalogue { $rare.display_type_french = $reserve.display_type_french } } 'traduction'
Assert-Refus { New-ExempleCatalogue { $rare.description_schinese = ' ' } } 'traduction'
Assert-Refus { New-ExempleCatalogue { $rare.display_type_schinese = $rare.display_type } } 'traduction'
Assert-Refus { New-ExempleCatalogue { $rare.tradable = $false } } 'éligible'
Assert-Refus { New-ExempleCatalogue { $rare | Add-Member hidden $true } } 'inattendu'
Assert-Refus { New-ExempleCatalogue { $tirage.bundle = '1011;1012;1023' } } 'générateur'
foreach ($champ in 'drop_interval','use_drop_window','drop_window','drop_max_per_window','use_drop_limit','drop_limit') {
    Assert-Refus { New-ExempleCatalogue { $tirage | Add-Member $champ 0 } } 'inattendu'
    Assert-Refus { New-ExempleCatalogue { ($entree.items | Where-Object itemdefid -eq 139) | Add-Member $champ 0 } } 'inattendu'
}
Assert-Refus { New-ExempleCatalogue { $tirage | Add-Member espece 'mirelou' } } 'inattendu'
Assert-Refus { New-ExempleCatalogue { ($entree.items | Where-Object itemdefid -eq 139).espece = 'mirelou' } } 'générateur'
Assert-Refus { New-ExempleCatalogue { ($entree.items | Where-Object itemdefid -eq 1403).variante = 2 } } 'variante'
Assert-Refus { New-ExempleCatalogue { $tirage.tradable = $true } } 'générateur'
Assert-Refus { New-ExempleCatalogue { $reserve.itemdefid = 5004 } } 'réservé'
Assert-Refus { New-ExempleCatalogue { $reserve.cosmetique = 'autre' } } 'réservé'
Assert-Refus { New-ExempleCatalogue { $entree.items = @($entree.items | Select-Object -Skip 1) } } '163'
$schema = New-ExempleCatalogue {}
$fichier = Join-Path $temp 'synthetique.json'
Write-SchemaCatalogue $schema $fichier
$lu = Get-Content -Raw -Encoding UTF8 -LiteralPath $fichier | ConvertFrom-Json
if ($lu.appid -ne [int]$id -or $lu.items.Count -ne 163) { throw 'AppID ou nombre de définitions' }
foreach ($i in $lu.items) {
    $eligible = $i.type -ceq 'item' -and [bool]$i.espece
    if ($i.marketable -ne $eligible -or $i.tradable -ne $eligible -or $i.PSObject.Properties['price'] -or
        $i.PSObject.Properties['price_category']) { throw "Droits de $($i.itemdefid)" }
    if ($eligible) {
        if ($i.icon_url -cne "$base/icones/$($i.itemdefid)-200.png" -or
            $i.icon_url_large -cne "$base/icones/$($i.itemdefid)-2048.png") { throw 'URL non conforme' }
    } elseif ($i.icon_url -or $i.icon_url_large) { throw 'Image exposée' }
    if ($i.cosmetique -and !($i.hidden -and $i.store_hidden -and $i.game_only)) { throw 'Réserve visible' }
}
Assert-Refus { Write-SchemaCatalogue $schema $fichier } 'existe'
Write-SchemaCatalogue $schema $fichier -Verifier
$exemple = @($lu.items | Where-Object variante)[0]
$lien = $exemple.icon_url
$exemple.icon_url = 'icones/absente.png'
Assert-Refus { Write-SchemaCatalogue $lu $fichier -Verifier } 'différent'
$exemple.icon_url = $lien
$exemple.description_french = 'Texte étranger'
Assert-Refus { Write-SchemaCatalogue $lu $fichier -Verifier } 'différent'
$exemple.icon_url = ''
Assert-Refus { Assert-IconesCatalogue $temp $lu $moteur $prefixe } 'URL incorrecte'
Assert-Refus { Assert-IconesCatalogue $temp $schema $moteur $prefixe } 'PNG absent'
Write-Output 'Tests synthétiques du catalogue réussis.'
if ($cible) {
    $options = @{Mode='Apercu'; Dossier=$cible; Verifier=$true}
    if ($moteur) { $options.Godot = $moteur }
    & $outil @options
    # Même chemin que la commande réelle, mais avec l'AppID et la base synthétiques dans %TEMP%.
    $copie = Join-Path $temp '.outils\preparation-steam\synthetique'
    [void][IO.Directory]::CreateDirectory($copie)
    $reel = @{Mode='Reel'; Dossier=$copie; AppId=$id; BaseHttps=$base}
    if ($moteur) { $reel.Godot = $moteur }
    Assert-Refus { & $outil @reel } 'PNG absent'
    foreach ($nom in 'icones','planche.png','rendu.json') {
        Copy-Item -LiteralPath (Join-Path $cible $nom) -Destination $copie -Recurse
    }
    & $outil @reel | Out-Null
    Write-SchemaCatalogue $schema (Join-Path $copie 'itemdefs.json') -Verifier
    $image = Join-Path $copie 'icones\1011-200.png'
    [IO.File]::Move($image, (Join-Path $temp 'miniature.png'))
    [IO.File]::Copy((Join-Path $copie 'icones\1012-200.png'), $image)
    Assert-Refus { & $outil @reel -Verifier } '1011-200.png'
    Write-Output 'Préparation réelle simulée en espace temporaire et permutation rejetée.'
}
