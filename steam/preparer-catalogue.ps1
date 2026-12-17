# Prépare exclusivement des fichiers locaux. Voir CATALOGUE.md pour le rendu sur bureau caché.
# https://partner.steamgames.com/doc/features/inventory/schema (ItemDef Properties, Playtime Item Drops)
param(
    [string]$Mode,
    [string]$AppId,
    [string]$BaseHttps,
    [string]$Dossier = (Join-Path $PSScriptRoot '..\.outils\preparation-steam\caravane-en'),
    [string]$Godot = (Join-Path $PSScriptRoot '..\.outils\godot\Godot_v4.7.2-stable_win64_console.exe'),
    [switch]$Verifier,
    [string]$SortieJeu,
    [switch]$Rendre,
    [string]$Fil = $env:AUTOWIN_CONVERSATION_ID,
    [string]$LanceurCache = 'D:\AutoWinOS\scripts\hdesk-lancer.ps1'
)
$ErrorActionPreference = 'Stop'
$projetCatalogue = Split-Path -Parent $PSScriptRoot

function Get-BaseCatalogue([string]$Mode, [string]$AppId, [string]$BaseHttps) {
    if ($Mode -eq 'Apercu') {
        if ($AppId -or $BaseHttps) { throw 'En aperçu, conserver 480 et les chemins relatifs.' }
        return ''
    }
    if ($Mode -ne 'Reel') { throw 'Mode explicite requis (-Mode Apercu ou -Mode Reel).' }
    # 4000000 est le numéro fictif de tests/steam/faux_steam.gd.
    if ($AppId -cnotmatch '^[1-9][0-9]{0,9}\z' -or [long]$AppId -ge [uint32]::MaxValue -or
        $AppId -in @('480','4000000') -or $AppId -match '^([0-9])\1+$' -or
        '1234567890'.StartsWith($AppId) -or '9876543210'.StartsWith($AppId)) {
        throw 'AppID du jeu requis (480, valeur fictive ou incorrecte).'
    }
    # Un chemin simple et canonique, sans identifiants, paramètres, port, fragment ou redirection ../.
    $uri = $null
    if ($BaseHttps -cnotmatch '^https://[a-zA-Z0-9.-]+(?:/[a-zA-Z0-9_-][a-zA-Z0-9._~-]*)*/?\z' -or
        ![Uri]::TryCreate($BaseHttps, [UriKind]::Absolute, [ref]$uri) -or
        $uri.HostNameType -ne [UriHostNameType]::Dns -or $uri.IsLoopback -or
        $uri.Host -notmatch '^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$' -or
        $uri.Host -match '\.(local|internal|lan|home|localhost|test|invalid|example|onion|arpa)$' -or
        $BaseHttps -match '(?i)(^|[./_-])(example|exemple|test|demo|fake|fictif|fictive|dummy|invalid|localhost|placeholder|todo|changeme|a-remplacer|a-renseigner|votre-?domaine|mon-?domaine|your-?domain|xxx)([./_-]|$)') {
        throw 'Base HTTPS publique du jeu requise, sans valeur fictive.'
    }
    return $BaseHttps.TrimEnd('/') + '/'
}

function Assert-TextesCatalogue($Item, $Fiche) {
    $champs = @('name')
    if ($Item.type -ceq 'item') { $champs += @('description','display_type') }
    foreach ($champ in $champs) {
        $fr = $champ + '_french'
        $zh = $champ + '_schinese'
        foreach ($cle in @($champ,$fr,$zh)) {
            if ($Item.$cle -isnot [string] -or [string]::IsNullOrWhiteSpace($Item.$cle) -or
                $Item.$cle -match '�|\b(TODO|TBD|placeholder)\b') { throw "Traduction $cle absente pour $($Item.itemdefid)" }
        }
        if ($Item.$zh -notmatch '[\u3400-\u9fff]' -or $Item.$fr -ceq $Item.$champ) {
            throw "Traduction $champ incorrecte pour $($Item.itemdefid)"
        }
    }
    if (!$Fiche) { return }
    $n = $Fiche.noms
    if ($Item.type -ceq 'playtimegenerator') {
        $francais = if ($n.fr -match '^[aeiouyéèêëàâôîïùû]') { "Tirage d’$($n.fr)" } else { "Tirage de $($n.fr)" }
        if ($Item.name -cne "$($n.en) drop" -or $Item.name_french -cne $francais -or
            $Item.name_schinese -cne "$($n.zh)掉落") { throw "Traduction du générateur $($Item.itemdefid)" }
        return
    }
    $rang = @('', 'I', 'II', 'III')[$Item.variante]
    # La première phrase identifie l'espèce et son lieu de travail avant le trait d'humour.
    $lieux = @{mine=@('mine','矿场'); ferme=@('farm','农场'); atelier=@('workshop','工坊'); cuisine=@('kitchen','厨房')}
    $lieu = $lieux[$Fiche.metier]
    if ($Item.name -cne "$($n.en) — Rare $rang" -or $Item.name_french -cne "$($n.fr) — rare $rang" -or
        $Item.name_schinese -cne "$($n.zh) · 稀有 $rang" -or !$lieu -or
        !$Item.description.StartsWith("A rare $($n.en) from the $($lieu[0]). ") -or
        !$Item.description_french.StartsWith("$($n.fr) aux couleurs rares. Métier : $($Fiche.metier).") -or
        !$Item.description_schinese.Contains("$($n.zh)。职业：$($lieu[1])。")) { throw "Traduction de la variante $($Item.itemdefid)" }
}

function New-SchemaCatalogue($Source, $Especes, $Niveaux, [long]$AppId, [string]$Prefixe) {
    if (($Source.appid -isnot [int] -and $Source.appid -isnot [long]) -or $Source.appid -ne 480 -or
        $Source.items -isnot [array] -or $Source.items.Count -ne 163) { throw 'Source attendue (480, 163 définitions).' }
    $fiches = @{}
    foreach ($e in $Especes) { $fiches.Add($e.id, $e) }
    if ($fiches.Count -ne 40 -or $Niveaux.Count -ne 10 -or
        @($Niveaux.boss | Sort-Object -Unique).Count -ne 10 -or
        @($Niveaux.boss | Where-Object { $_ -cnotin $fiches.Keys }).Count) { throw 'Espèces ou boss incorrects.' }
    $index = @{}
    $generateurs = @{}
    foreach ($i in $Source.items) {
        $id = $i.itemdefid
        if (($id -isnot [int] -and $id -isnot [long]) -or $id -le 0 -or $id -ge 1000000 -or $index.ContainsKey($id)) {
            throw "Identifiant incorrect ou en double ($id)"
        }
        $index[$id] = $i
        if ($i.type -isnot [string]) { throw "Type incorrect ($id)" }
        if ($i.type -ceq 'playtimegenerator') {
            # Les dix anciens générateurs conservent leur champ historique.
            $espece = if ($i.PSObject.Properties['boss']) { $i.boss } else { $i.espece }
            if ($id -notin (100..139) -or $espece -isnot [string] -or $espece -cnotin $fiches.Keys -or
                ($i.PSObject.Properties['boss'] -and ($id -gt 109 -or $espece -cnotin $Niveaux.boss)) -or
                $i.bundle -isnot [string] -or $generateurs.ContainsKey($espece)) {
                throw "Générateur incorrect ($id)"
            }
            $debut = 1010 + 10 * ($id - 100)
            if ($i.bundle -cne "$($debut+1);$($debut+2);$($debut+3)" -or $i.tradable -ne $false -or $i.marketable -ne $false) {
                throw "Générateur incorrect ($id)"
            }
            $generateurs[$espece] = $debut
        }
    }
    if ($generateurs.Count -ne $fiches.Count) { throw 'Un générateur par espèce attendu.' }
    $communs = @('itemdefid','type','name','name_french','name_schinese','tradable','marketable')
    $textes = @('description','description_french','description_schinese','display_type','display_type_french',
                'display_type_schinese','background_color','name_color')
    # Identifiants historiques 5001..5003, même ordre que dans le test du schéma du lot 2.
    $reserves = @('casque_chantier','echarpe_arc_en_ciel','couveuse_doree')
    $typesTraduits = @{}
    $items = foreach ($i in $Source.items) {
        $id = $i.itemdefid
        $permis = $communs
        $fiche = $null
        if ($i.tradable -isnot [bool] -or $i.marketable -isnot [bool]) { throw "Droits incorrects ($id)" }
        if ($i.type -ceq 'playtimegenerator') {
            $champ = if ($i.PSObject.Properties['boss']) { 'boss' } else { 'espece' }
            $fiche = $fiches[$i.$champ]
            $permis += @($champ,'bundle')
        } elseif ($i.type -ceq 'item' -and $i.espece) {
            if ($i.espece -isnot [string] -or $i.espece -cnotin $fiches.Keys) { throw "Espèce inconnue ($id)" }
            if (($i.variante -isnot [int] -and $i.variante -isnot [long]) -or $i.variante -notin (1..3) -or
                $id -ne ($generateurs[$i.espece] + $i.variante)) { throw "Variante incohérente ($id)" }
            if (!$i.marketable -or !$i.tradable) { throw "Objet non éligible ($id)" }
            $fiche = $fiches[$i.espece]
            $permis += $textes + @('espece','variante')
        } elseif ($i.type -ceq 'item' -and $i.cosmetique -is [string] -and $i.cosmetique) {
            if ($id -notin (5001..5003) -or $i.cosmetique -cne $reserves[$id - 5001]) { throw "Objet réservé incorrect ($id)" }
            $permis += $textes + @('cosmetique','price_category')
        } else { throw "Objet inattendu ($id)" }

        # Liste fermée : ne jamais introduire un canal de distribution, un tarif ou un compteur individuel.
        $objet = [ordered]@{}
        foreach ($p in $i.PSObject.Properties) {
            if ($p.Name -cnotin $permis) { throw "Champ inattendu $($p.Name) ($id)" }
            if ($p.Name -cne 'price_category') { $objet[$p.Name] = $p.Value }
        }
        Assert-TextesCatalogue $i $fiche
        if ($i.type -ceq 'item') {
            foreach ($champ in 'background_color','name_color') {
                if ($i.$champ -isnot [string] -or $i.$champ -notmatch '^[0-9a-f]{6}\z') { throw "Couleur incorrecte ($id)" }
            }
            # Un même type doit garder la même traduction pour tous ses objets.
            $famille = if ($i.espece) { 'shiny' } else { 'cosmetique' }
            if (!$typesTraduits.ContainsKey($famille)) { $typesTraduits[$famille] = $i }
            foreach ($champ in 'display_type','display_type_french','display_type_schinese') {
                if ($i.$champ -cne $typesTraduits[$famille].$champ) { throw "Traduction du type incohérente ($id)" }
            }
        }
        if ($i.cosmetique) {
            $objet.hidden = $true
            $objet.store_hidden = $true
            $objet.game_only = $true
            $objet.tradable = $false
            $objet.marketable = $false
        } elseif ($i.type -ceq 'item' -and $i.espece) {
            $objet.icon_url = "${Prefixe}icones/$id-200.png"
            $objet.icon_url_large = "${Prefixe}icones/$id-2048.png"
        }
        [pscustomobject]$objet
    }
    return [pscustomobject][ordered]@{appid=$AppId; items=$items}
}

function Invoke-RenduCatalogue {
    if ($Verifier -or $Mode -ne 'Apercu') { throw 'Réserver -Rendre à un nouvel aperçu.' }
    if (Test-Path -LiteralPath $Dossier) { throw 'Le dossier du rendu existe déjà. Choisir un dossier neuf.' }
    if (!$Fil) { $Fil = $env:AUTOWIN_FIL_DU_CHAT }
    if ($Fil -notmatch '^conv-[0-9]+$') { throw 'Fil du bureau caché requis (-Fil conv-...).' }
    $executable = [IO.Path]::GetFullPath($Godot) -replace '_console\.exe$', '.exe'
    $log = Join-Path ([IO.Path]::GetTempPath()) ("rendu-$([guid]::NewGuid().ToString('N')).log")
    $arguments = '--path "{0}" --audio-driver Dummy --log-file "{1}" -s res://steam/rendre_icones.gd -- --sans-steam --rendre "{2}"' -f $projetCatalogue,$log,$Dossier
    $resultat = & $LanceurCache -Id "chat-$Fil" -Conversation $Fil -Executable $executable -Arguments $arguments -SurvieSecondes 0 -Travail 'Rendu des icônes Steam'
    if ($LASTEXITCODE -ne 0) { throw "Échec du bureau caché ($LASTEXITCODE). $resultat $log" }
    $instance = $resultat | ConvertFrom-Json
    $processus = Get-Process -Id $instance.pid -ErrorAction SilentlyContinue
    if ($processus -and !$processus.WaitForExit(180000)) { throw "Rendu toujours en cours. Voir $log" }
    $journal = Get-Content -LiteralPath $log -Encoding UTF8
    if (($journal -match '^(SCRIPT ERROR|ERROR):') -or !($journal -match '^CATALOGUE_OK ')) {
        throw "Rendu en échec. Voir $log. $journal"
    }
    Write-Output "Rendu sur le bureau caché $($instance.id). Journal $log"
}

function Assert-IconesCatalogue([string]$Dossier, $Schema, [string]$Godot, [string]$Prefixe) {
    foreach ($i in $Schema.items) {
        if ($i.type -cne 'item' -or !$i.espece) { continue }
        foreach ($taille in 200,2048) {
            $nom = "icones/$($i.itemdefid)-$taille.png"
            $lien = if ($taille -eq 200) { $i.icon_url } else { $i.icon_url_large }
            if ($lien -cne ($Prefixe + $nom)) { throw "URL incorrecte ou absente ($nom)" }
            if (!(Test-Path -LiteralPath (Join-Path $Dossier $nom) -PathType Leaf)) { throw "PNG absent ($nom)" }
        }
    }
    if (!(Test-Path -LiteralPath $Godot -PathType Leaf)) { throw 'Godot console 4.7.2 introuvable (-Godot).' }
    $ErrorActionPreference = 'Continue'
    $journal = & $Godot --headless --path $projetCatalogue -s res://steam/rendre_icones.gd -- --sans-steam --verifier $Dossier 2>&1 |
        ForEach-Object { "$_" }
    if ($LASTEXITCODE -ne 0 -or ($journal -match '^(SCRIPT ERROR|ERROR):') -or !($journal -match '^CATALOGUE_OK ')) {
        throw "Contrôle des images en échec. $journal"
    }
}

function Write-SchemaCatalogue($Schema, [string]$Fichier, [switch]$Verifier) {
    $json = ConvertTo-Json -InputObject $Schema -Depth 10
    $aRelire = $Fichier
    if (!$Verifier) {
        if (Test-Path -LiteralPath $Fichier) { throw "Le fichier existe déjà ($Fichier)." }
        $aRelire = "$Fichier.$([guid]::NewGuid().ToString('N')).tmp"
        [IO.File]::WriteAllText($aRelire, $json + [Environment]::NewLine, [Text.UTF8Encoding]::new($false))
    }
    $lu = Get-Content -LiteralPath $aRelire -Encoding UTF8 -Raw | ConvertFrom-Json
    if ((ConvertTo-Json -InputObject $lu -Depth 10) -cne $json) { throw "Schéma différent du catalogue attendu ($Fichier)." }
    # Le nom définitif n'apparaît qu'après relecture. Move refuse aussi une création concurrente.
    if (!$Verifier) { [IO.File]::Move($aRelire, $Fichier) }
}

if ($MyInvocation.InvocationName -eq '.') { return }
if ($SortieJeu -and ($Verifier -or $Rendre)) { throw 'La copie du jeu demande une sortie neuve.' }
$prefixe = Get-BaseCatalogue $Mode $AppId $BaseHttps
if ($Mode -eq 'Apercu') {
    $AppId = '480'
    $nomFichier = 'apercu.hors-ligne.json'
} else { $nomFichier = 'itemdefs.json' }
$Dossier = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Dossier)
if ($Dossier -cnotmatch '^[a-zA-Z]:\\.*\\\.outils\\preparation-steam\\[a-zA-Z0-9_-]+\z') {
    throw 'Dossier attendu sous .outils\preparation-steam\ (nom simple).'
}
$source = Get-Content -LiteralPath "$PSScriptRoot\itemdefs.json" -Raw -Encoding UTF8 | ConvertFrom-Json
$especes = Get-Content -LiteralPath "$projetCatalogue\donnees\especes.json" -Raw -Encoding UTF8 | ConvertFrom-Json
$aventure = Get-Content -LiteralPath "$projetCatalogue\donnees\aventure.json" -Raw -Encoding UTF8 | ConvertFrom-Json
$schema = New-SchemaCatalogue $source $especes.especes $aventure.niveaux $AppId $prefixe
# L'export local fonctionne aussi sur une copie sans les PNG hors dépôt. Aucun fichier
# commercial ne peut être produit ainsi : en réel on exige le catalogue préparé et ses images.
if ($SortieJeu -and $Mode -eq 'Apercu') {
    Write-SchemaCatalogue $schema $SortieJeu
    return
}
if ($Rendre) { Invoke-RenduCatalogue }
Assert-IconesCatalogue $Dossier $schema $Godot $prefixe
$fichier = Join-Path $Dossier $nomFichier
Write-SchemaCatalogue $schema $fichier -Verifier:($Verifier -or $SortieJeu)
if ($SortieJeu) { [IO.File]::Copy($fichier, $SortieJeu) }
Write-Output "$Mode local, AppID $AppId. 40 générateurs, 120 variantes, 240 PNG et 3 cosmétiques masqués. $fichier"
