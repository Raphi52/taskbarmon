# Préparer les icônes et le catalogue Steam en local

Les commandes partent de la racine du jeu dans Windows PowerShell. Aucune ne se connecte à Steam,
ne contacte le serveur d’images ou ne publie de fichier. Le [catalogue de développement](itemdefs.json)
reste en 480. **Ne pas le transmettre à Steamworks**. Il contient encore les anciens tarifs des cosmétiques.

## Relire le catalogue anglais de Caravane

```powershell
$lot = 'D:\TaskbarMon\.outils\preparation-steam\caravane-en'
powershell -NoProfile -ExecutionPolicy Bypass -File steam/preparer-catalogue.ps1 -Mode Apercu -Verifier -Dossier $lot
```

Le dossier est ignoré par Git. Une copie de travail sans moteur peut ajouter
`-Godot D:\TaskbarMon\.outils\godot\Godot_v4.7.2-stable_win64_console.exe` à chaque commande.

| Fichier dans le dossier | Utilité |
|---|---|
| `planche.png` | 20 lignes de 6 miniatures, chacune avec son identifiant et son nom anglais. |
| `icones/<itemdefid>-200.png` et `icones/<itemdefid>-2048.png` | 240 PNG transparents, seuls fichiers destinés à un éventuel hébergement. |
| `rendu.json` | Empreintes SHA-256 des fichiers PNG et de la planche pour détecter les modifications. |
| `apercu.hors-ligne.json` | AppID 480 et liens relatifs au dossier. Uniquement pour inspection locale. |
| `itemdefs.json` | Créé uniquement en mode réel avec l’AppID du jeu et des liens HTTPS. |

## Refaire le rendu sur un bureau caché

Choisir un nom **neuf** sous `.outils\preparation-steam\` (lettres, chiffres, tirets, traits de soulignement).
Le fil Autowin fournit son identifiant par l’environnement. Si nécessaire, passer `-Fil` suivi de son identifiant.
Le lanceur par défaut est `D:\AutoWinOS\scripts\hdesk-lancer.ps1`, configurable par `-LanceurCache`.
Une erreur de lancement arrête la commande sans ouvrir de fenêtre sur le bureau courant.

```powershell
$lot = Join-Path $PWD ('.outils\preparation-steam\rendu-' + [guid]::NewGuid().ToString('N'))
powershell -NoProfile -ExecutionPolicy Bypass -File steam/preparer-catalogue.ps1 -Mode Apercu -Rendre -Dossier $lot
```

Godot 4.7.2 dessine chaque variante au stade 1 dans une surface transparente de 2048 pixels de côté.
[CreatureJeu](../scripts/jeu/creature_jeu.gd) reprend l’illustration de la collection et la teinte de la
variante calculée par [Jeu](../scripts/jeu/jeu.gd). Après un nouveau dessin, refaire ce rendu : les 40 espèces ont été redessinées
le 25 décembre 2026, un dossier plus ancien montre les anciens portraits. Une illustration manquante bloque le rendu.
La pose et l’étoile sont fixes. Le rendu corrige les couleurs des bords translucides avant
l’écriture du PNG et réduit l’original à 200 pixels. La planche utilise les miniatures relues sur disque.
Le jeu reste hors ligne (`--sans-steam`) et ne charge aucune sauvegarde.

Relire la planche avant de retenir un rendu. Sans `-Rendre`, la préparation relit les PNG existants.
Un dossier déjà occupé est refusé pour le rendu. Un fichier de schéma existant est refusé en écriture.
`-Verifier` compare le schéma présent au résultat attendu sans écrire. Après une interruption,
choisir un dossier neuf pour refaire le rendu.

## Préparer le schéma pour le vrai jeu

Les deux variables ci-dessous sont à renseigner avec les valeurs du jeu. La base désigne le dossier
**parent** de `icones/`. Avec ou sans barre oblique finale, le suffixe est par exemple
`icones/1011-200.png` pour `icon_url` et `icones/1011-2048.png` pour `icon_url_large`.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File steam/preparer-catalogue.ps1 -Mode Reel -Dossier $lot -AppId $env:STEAM_APP_ID -BaseHttps $env:STEAM_BASE_HTTPS
```

Ajouter `-Verifier` pour contrôler ensuite le fichier réel. Le mode réel refuse notamment 480, l’identifiant
du faux Steam, les valeurs d’exemple reconnues, les adresses locales, les domaines de test, les paramètres
et les fragments. Il attend un nom de domaine HTTPS et un chemin simple. Le contrôle local ne peut établir
ni la propriété d’un numéro plausible ni la disponibilité publique des images. Ces points, l’AppID du jeu
exporté, les droits du marché et les réglages de tirage restent à vérifier sur la vraie application.
Le lot 8 doit conserver la source de développement et exclure l’outil de préparation de l’export Windows.

## Contenu et contrôles

Le [schéma Steamworks](https://partner.steamgames.com/doc/features/inventory/schema) définit les propriétés,
les tailles recommandées, les traductions et les générateurs. L’outil lit directement le catalogue du lot 2.

- Les générateurs 100 à 139 servent les œufs des 40 espèces. Les dix premiers servent aussi les victoires sur les boss. Chaque tirage propose trois variantes à poids égal, sans compteur individuel. [Liste des identifiants](LISEZMOI.md#catalogue-et-tirage-commun).
- Les 120 apparences rares sont seuls échangeables et vendables dans le schéma. Les textes anglais, français et chinois
  simplifié reprennent les champs de base, `_french` et `_schinese`. Les contrôles recoupent les noms avec les
  espèces, les rangs avec les variantes et les trois descriptions avec le métier. Les générateurs ont un nom
  dans les trois langues.
- Les cosmétiques 5001 à 5003 restent réservés avec `hidden`, `store_hidden`, `game_only` à vrai, `tradable`
  et `marketable` à faux. Aucune URL pour ces objets. Aucun prix ni catégorie de prix dans la sortie.
- Chaque PNG est décodé. Le contrôle vérifie la taille, les marges transparentes, l’unicité des images,
  la réduction exacte du grand format, les légendes anglaises et les empreintes du rendu. Sur le grand
  format, il compare aussi l’opacité et la couleur à l’illustration teintée du jeu sur une grille de 15 × 15.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File lancer-tests.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/steam/verifier-catalogue.ps1 -Dossier $lot
```

Le second test utilise des données synthétiques dans un dossier temporaire. Avec `-Dossier`, il relit aussi
l’aperçu, simule la commande réelle sur une copie temporaire et intervertit une miniature pour vérifier le refus.
Code 0 en cas de succès. Une erreur de configuration, une incohérence ou un fichier absent donne un code non nul.
