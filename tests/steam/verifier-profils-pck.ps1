# Appelé par verifier-export.ps1 après identification du jeu et comparaison des pixels.
# Les cinq scripts de test sont externes. Le jeu, ses scènes et ses traductions
# restent exclusivement dans le PCK passé à --main-pack.
function Test-ProfilsPaquet([string]$Pck, [string]$Rep, [string]$Godot) {
    $tests = Split-Path $PSScriptRoot
    $depot = Split-Path $tests
    $externe = (New-Item -ItemType Directory -Path "$Rep\tests\steam").Parent.FullName
    foreach ($nom in 'cas_de_test.gd','depart_trio.gd','steam/faux_steam.gd','steam/test_profils.gd','steam/panne_bascule.gd') {
        $source = [IO.File]::ReadAllText("$tests\$nom")
        [IO.File]::WriteAllText("$externe\$nom", $source.Replace('res://tests/', $externe.Replace('\','/') + '/'))
    }

    # Godot console utilise la bibliothèque debug. Aucun exécutable ni DLL du dossier soumis.
    $dll = New-Item -ItemType Directory -Path "$Rep\addons\godotsteam\win64"
    $natif = New-Item -ItemType Directory -Path "$Rep\natif"
    foreach ($nom in 'libgodotsteam.windows.template_debug.x86_64.dll','steam_api64.dll') {
        Copy-Item -LiteralPath "$depot\addons\godotsteam\win64\$nom" -Destination $dll.FullName
    }
    Copy-Item -LiteralPath "$depot\natif\sonde_plein_ecran.exe" -Destination $natif.FullName
    $alerte = @(Import-Csv -LiteralPath "$depot\traductions\interface.csv" -Encoding UTF8 |
        Where-Object { $_.keys -ceq 'SAUVEGARDE_ECHEC' })
    if ($alerte.Count -ne 1) { throw 'Clé SAUVEGARDE_ECHEC absente ou ambiguë dans interface.csv.' }

    $echecs = @()
    # Hors du projet, Godot lance la sonde par « natif/... ». Les terminaux d'agents interdisent à Windows de chercher
    # un programme dans le dossier courant : le paquet serait refusé à tort. Levé ici seulement, puis rétabli.
    $rechercheLocale = $env:NoDefaultCurrentDirectoryInExePath
    $env:NoDefaultCurrentDirectoryInExePath = $null
    Push-Location -LiteralPath $Rep
    try {
        foreach ($scenario in 'partie','retour','carnet','persistante','sortie','fermeture','windows','absence') {
            # Les échecs d'ouverture provoqués par le test sont écrits sur stderr.
            $ErrorActionPreference = 'Continue'
            $journal = & $Godot --headless --fixed-fps 30 --quit-after 150 --main-pack $Pck `
                --script "$externe\steam\panne_bascule.gd" -- --sans-steam $scenario 2>&1 | ForEach-Object { "$_" }
            $code = $LASTEXITCODE
            $ErrorActionPreference = 'Stop'
            $fichier = if ($scenario -in 'partie','retour','absence') { 'partie' } else { 'collection' }
            $refus = if ($scenario -eq 'absence') { 0 } elseif ($scenario -in 'partie','persistante','sortie','windows') { 2 } else { 1 }
            $obstacles = @($journal -cmatch '^OBSTACLE ')
            $suffixe = if ($scenario -eq 'absence') { '\.json$' } else { '\.json\.\d+\.tmp$' }
            $motif = '^OBSTACLE user://tests/profils-\d+/partie\.json\.profils/[0-9a-f]{64}/' + $fichier + $suffixe
            $erreurs = @($journal -cmatch 'ERROR:|^\s*WARNING:')
            if ($code -ne 0 -or $obstacles.Count -ne 1 -or $obstacles[0] -cnotmatch $motif -or
                $erreurs.Count -ne $refus -or
                @($erreurs -cne "ERROR: Sauvegarde impossible ($($obstacles[0].Substring(9))) : Can't open file").Count -ne 0 -or
                @($journal -cmatch '^BASCULE_OK ').Count -ne 1 -or $journal -cnotcontains "BASCULE_OK $scenario") {
                $journal | Write-Output
                $echecs += "profil $scenario (code $code)"
            } else {
                $journal -cmatch '^(35 images|Espace |Découverte |ABSENCE |CONCURRENT |BASCULE_OK )' | Write-Output
                Write-Output "Code $code, $refus refus attendus de $fichier.json."
            }

            # Continuer même en cas d'écart de texte : distinguer la panne du message périmé.
            if ($scenario -eq 'partie') {
                foreach ($langue in 'fr','en','zh_CN') {
                    $texte = $alerte[0].$langue
                    $lignes = @($journal -cmatch "^ALERTE $langue ")
                    if (!$texte -or $lignes.Count -ne 1 -or
                        $lignes[0] -cne "ALERTE $langue $([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($texte)))") {
                        $echecs += "SAUVEGARDE_ECHEC $langue absente ou différente du CSV"
                    } else {
                        Write-Output "ALERTE_OK $langue $texte"
                    }
                }
            }
        }
    } finally {
        $env:NoDefaultCurrentDirectoryInExePath = $rechercheLocale
        Pop-Location
    }
    if ($echecs.Count) { throw "PCK refusé : $($echecs -join ', ')." }
}
