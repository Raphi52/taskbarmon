# Steam — inventaire des espèces et réglages avant activation

**Version Windows jouable** — `build\windows\TaskbarMon.exe`. Utiliser [la procédure de mise à jour](#refaire-le-contrôle-local).

## Relevé historique du 13 décembre 2026 après intégration

Les chemins datés des deux relevés du 13 décembre désignent les anciens essais.
Le premier essai (`20261213-L8-final`) a précédé l’intégration des sources et le changement
de fins de ligne de `donnees/especes.json`. Les commandes suivantes documentent le second.

```powershell
$dist = 'D:\TaskbarMon-Windows\20261213-ba3524b'
powershell -NoProfile -ExecutionPolicy Bypass -File steam\verifier-marche.ps1 -Mode Local -Distribution $dist -Tests
powershell -NoProfile -ExecutionPolicy Bypass -File tests\verifier-legerete.ps1 -Rejouer "$env:TEMP\Mon-chef-2489-L8-bc63b304\controle\mesure\mesure.json"
powershell -NoProfile -ExecutionPolicy Bypass -File steam\verifier-marche.ps1 -Mode Publication -Distribution $dist
```

Sur cet export de 15 h 36, le contrôle local (216 tests) et la relecture des mesures (51 contrôles)
ont réussi (codes **0**). La publication a été refusée (code **2**). Pour la sonde facultative
de développement, utiliser `-Mode Sonde480 -Distribution $dist` avec le dossier ci-dessus.
La lecture sur Spacewar (480) a réussi. Le jeu a conservé les dix victoires, le brassard et le bébé
après redémarrage. Les captures et les journaux sont dans `%TEMP%\Mon-chef-2489-L8-bc63b304\parcours\`.

Après 10 s de démarrage, sur 61,82 s sans capture, le processeur atteint 0,491 % en moyenne
et le GPU 2,67 %. La mémoire de travail culmine à 36,86 Mo en jeu et à 172,67 Mo au lancement.
La mémoire privée engagée atteint 167,27 Mo en jeu. Le masquage en plein écran reste non observé.
Le paquet `TaskbarMon.pck` porte l’empreinte SHA-256
`833036491688CFCE134CB816A340DECE9EF09BAF0D818A83F8BA201258B83592`.

**État du dépôt** — l’AppID de développement est `480` (Spacewar). Aucun marché actif n’est
déduit du banc local. Le jeu passe par [ServiceEnLigne](../scripts/en_ligne/service_en_ligne.gd).
[InventaireSteam](../scripts/en_ligne/inventaire_steam.gd) décode les objets, sans accès au client.

## Ce qui a été vérifié le 13 décembre 2026

Depuis la racine du dépôt sous Windows PowerShell, avec Git, Godot 4.7.2 et les modèles Windows.
Les chemins de cette livraison sur le poste sont les suivants.

| Usage | Chemin |
|---|---|
| Jeu Windows local | `D:\TaskbarMon-Windows\20261213-L8-final\TaskbarMon.exe` |
| Paquet contrôlé | `D:\TaskbarMon-Windows\20261213-L8-final\TaskbarMon.pck` |
| Catalogue local, 480 seulement | `D:\TaskbarMon\.outils\preparation-steam\lot5-verifie\apercu.hors-ligne.json` |
| 60 PNG et planche | `D:\TaskbarMon\.outils\preparation-steam\lot5-verifie\icones\` et `planche.png` dans le dossier parent |
| Captures et journaux temporaires | `%TEMP%\Mon-L8-2499\final\` et `%TEMP%\Mon-L8-2499\controle\` |

Le paquet contient 87 fichiers, dont les cinq données de jeu et le catalogue lu par `FileAccess`.
L’exécutable et le paquet datent de 15 h 20 min 54 s et 55 s, après la dernière source de jeu à
15 h 19 min 54 s. Empreinte SHA-256 du paquet
`33E3A716D7B0EDE55497097783A1E04405A83DB28FD7640D5F9D5C4A6444C371`.

- **En temps réel**, le premier boss a été capturé au cours de la mesure de l’export hors du dépôt.
  En bureau caché, le contrôle du parcours a ensuite utilisé directement le même exécutable avec un
  observateur temporaire, une sauvegarde séparée et `-- --sans-steam`. L’observateur avance le jeu
  seconde par seconde, sans mode démo. Dix boss en 2 289 secondes simulées, duel, fabrication, équipement,
  naissance puis reprise du bébé et du brassard. Deux sorties 0, aucun tirage. Captures relues dans
  `final\`, dont `capture.png`, `collection.png`, `atelier.png` et `reprise.png`. L’observateur et son
  réglage sont hors distribution.
- **Sans capture**, sur ce poste, après 10 s de démarrage, 60,26 s de mesure de la bande avec la sonde
  native. CPU moyen 0,515 %, GPU moyen 2,67 %, mémoire de travail maximale 37,28 Mo en jeu et 173,30 Mo
  au lancement. Mémoire privée engagée en jeu 166,83 Mo. Par rapport à la référence 58504c1,
  le CPU baisse de 0,066 point, le pic de travail augmente de 1,01 Mo et l’engagement de 7,88 Mo.
  Le seuil de 150 Mo est respecté pour la mémoire de travail en jeu uniquement. Le plein écran reste
  non observé, Windows indique `premier=0` sur ce bureau.
- **Lecture de développement**, sonde 480 réussie sur ce paquet. La branche de configuration réelle
  a été exercée hors ligne avec un identifiant synthétique et une base simulée. Associer ce catalogue à
  l’export 480 donne un refus. Aucun test sur l’AppID du jeu, aucune écriture Steam.

```powershell
$dist = 'D:\TaskbarMon-Windows\20261213-L8-final'
powershell -NoProfile -ExecutionPolicy Bypass -File steam\verifier-marche.ps1 -Mode Local -Distribution $dist -Tests
powershell -NoProfile -ExecutionPolicy Bypass -File tests\verifier-legerete.ps1 -Rejouer "$env:TEMP\Mon-L8-2499\controle\export\mesure.json"
powershell -NoProfile -ExecutionPolicy Bypass -File steam\verifier-marche.ps1 -Mode Publication -Distribution $dist
```

Le premier contrôle a donné **216 tests Godot** réussis, les contrôles des icônes avec rejet d’une
permutation et 33 contrôles de mesure. Le deuxième a donné 51 contrôles réussis, tous deux en code 0.
Le troisième refuse la publication en code 2. Ces commandes n’ouvrent pas le jeu sur le bureau du joueur.

## Refaire le contrôle local

Fermer la version jouable avant la mise à jour. Depuis la racine du dépôt, utiliser le même
dossier `build\windows` à chaque export. Le script prépare les fichiers suivis sans fichier AppID,
contrôle les cinq fichiers de la nouvelle version, puis remplace l’ancienne. Un fichier étranger
dans la destination bloque le remplacement. Réserver `-Sortie` aux essais isolés sous `%TEMP%`
et aux paquets Steam réels, qui exigent un dossier neuf distinct.

```powershell
$dist = '.\build\windows'
powershell -NoProfile -ExecutionPolicy Bypass -File exporter.ps1
if ($LASTEXITCODE) { throw 'Export refusé' }
powershell -NoProfile -ExecutionPolicy Bypass -File steam\verifier-marche.ps1 -Mode Local -Distribution $dist -Tests
```

Pour jouer hors ligne, lancer soi-même `& "$dist\TaskbarMon.exe" -- --sans-steam`. Cette commande
utilise la sauvegarde du joueur. Ajouter `--demo` pour la démonstration sans enregistrement.

Le contrôle monte le PCK seul depuis un dossier vide. Il vérifie la liste des ressources du moteur,
les scènes, scripts, traductions, police et extension, et compare par SHA-256 les six JSON
(`aventure`, `competences`, `croisement`, `equilibrage`, `especes`, `recettes`) et `steam/itemdefs.json`.
Les 50 icônes de `assets/competences/` font partie des illustrations attendues.
À côté du jeu, seules les deux DLL de distribution et `sonde_plein_ecran.exe` sont admises en plus
de l’EXE et du PCK. Le contrôle compare ces trois fichiers à ceux du projet. Les tests, sauvegardes,
`steam_appid.txt`, réglages privés, outils de rendu et scène d’aperçu restent exclus.
Un contrôle de contenu et de date ne remplace pas un lancement du nouvel export.

## Même configuration pour le catalogue et le jeu

Voir [CATALOGUE.md](CATALOGUE.md) pour refaire les images en bureau caché. Les deux variables
d’environnement ci-dessous désignent l’AppID autorisé et le dossier HTTPS **parent** de `icones/`.
Un seul couple sert aux trois commandes. Le premier appel crée le fichier
`D:\TaskbarMon\.outils\preparation-steam\caravane-en\itemdefs.json` uniquement s’il est absent.
S’il existe, utiliser `-Verifier` ou choisir un nouveau dossier de rendu. Réserver cette préparation
aux données du jeu. Aucune commande ne téléverse le schéma ou les images.

```powershell
$lot = 'D:\TaskbarMon\.outils\preparation-steam\caravane-en'
$dist = Join-Path 'D:\TaskbarMon-Windows' ('reel-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
$jeu = @('-AppId', $env:STEAM_APP_ID, '-BaseHttps', $env:STEAM_BASE_HTTPS)
powershell -NoProfile -ExecutionPolicy Bypass -File steam\preparer-catalogue.ps1 -Mode Reel -Dossier $lot @jeu
if ($LASTEXITCODE) { throw 'Catalogue refusé' }
powershell -NoProfile -ExecutionPolicy Bypass -File exporter.ps1 -Mode Reel -Sortie $dist -DossierCatalogue $lot @jeu
if ($LASTEXITCODE) { throw 'Export refusé' }
powershell -NoProfile -ExecutionPolicy Bypass -File steam\verifier-marche.ps1 -Mode Reel -Distribution $dist -DossierCatalogue $lot @jeu -Tests
```

Seul le catalogue **Reel** vérifié est copié dans un export Reel. Le fichier du dépôt reste en
480, tout comme `steam_appid.txt`. Ne modifier ni l’un ni l’autre. En local, l’export reconstruit
l’aperçu normalisé à partir du dépôt, même sur une copie sans les icônes. Le contrôle complet exige
les images et le catalogue préparés. Dans une copie sans outils, préciser `-Godot` avec le chemin du
moteur console et `-DossierCatalogue` avec le dossier du rendu (`-Dossier` pour la préparation).

## Sonde facultative en lecture seule

Uniquement avec Steam déjà connecté, l’accès autorisé et sur le bureau caché pour les essais automatisés.
Exécuter séparément selon le cas. La première commande emploie la configuration réelle ci-dessus.
La seconde est exclusivement un diagnostic de développement avec l’export local 480.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File steam\verifier-marche.ps1 -Mode Sonde -Distribution $dist -DossierCatalogue $lot @jeu
powershell -NoProfile -ExecutionPolicy Bypass -File steam\verifier-marche.ps1 -Mode Sonde480 -Distribution '.\build\windows'
```

La [sonde](../tests/steam/sonde_steam.gd) charge le paquet vérifié avec le moteur console sans fenêtre et
son extension de diagnostic dans un répertoire temporaire, sans démarrer la scène. L’autoload reste
local. Une instance de ServiceEnLigne initialise la session une seule fois, sans reconnexion automatique.
Le mode Sonde exige le bon AppID, le même compte connecté, une lecture d’inventaire validée, les
163 identifiants de définitions et le classement `team_score`. Le mode Sonde480 lit l’inventaire de test
et des scores de « Quickest Win ». Aucun tirage, envoi de score, partage, création, achat ou vente.
Le pilote filtre les sorties natives. Garder les journaux bruts privés.

Code **0** pour les seules lectures ou vérifications demandées. Code **1** en cas d’erreur de fichier,
de paquet périmé, de lecture refusée ou de résultat incomplet. Code **2** pour les prérequis réels
manquants et pour le refus de certification automatique en mode Publication, y compris si le contrôle
local réussit. Les propriétés réellement enregistrées, les restrictions, les droits et les transactions
exigent les [preuves privées](A-FAIRE-PAR-RAPHAEL.md).

## Catalogue et tirage commun

[Le schéma Valve](https://partner.steamgames.com/doc/features/inventory/schema) décrit le fichier
`{ "appid": 480, "items": [...] }`, ses propriétés et la grammaire des générateurs.
[Le catalogue](itemdefs.json) contient 123 objets possédables et 40 `playtimegenerator`.
Les générateurs désignent leur espèce par `espece` ou, pour les dix premiers, le champ historique
`boss`. Une espèce peut avoir un générateur sans niveau de boss. Les rares portent les champs
`espece` et `variante`. Les accessoires portent `cosmetique`. Les noms utilisent l’anglais par défaut, puis les suffixes
`_french` et `_schinese`. L’ordre des niveaux et celui des lignes du fichier ne changent aucun identifiant.

| Espèce | Générateur | `bundle` des trois variantes I, II et III |
|---|---:|---|
| bouloche | 100 | `1011;1012;1013` |
| escarwagon | 101 | `1021;1022;1023` |
| capioche | 102 | `1031;1032;1033` |
| patatou | 103 | `1041;1042;1043` |
| ornisoc | 104 | `1051;1052;1053` |
| ratelou | 105 | `1061;1062;1063` |
| tricopaga | 106 | `1071;1072;1073` |
| bricolin | 107 | `1081;1082;1083` |
| baobo | 108 | `1091;1092;1093` |
| poelpe | 109 | `1101;1102;1103` |
| mirelou | 110 | `1111;1112;1113` |
| geobon | 111 | `1121;1122;1123` |
| boulot | 112 | `1131;1132;1133` |
| goutyl | 113 | `1141;1142;1143` |
| vrilli | 114 | `1151;1152;1153` |
| serrile | 115 | `1161;1162;1163` |
| blairelle | 116 | `1171;1172;1173` |
| pliato | 117 | `1181;1182;1183` |
| trufine | 118 | `1191;1192;1193` |
| cricuit | 119 | `1201;1202;1203` |
| poulio | 120 | `1211;1212;1213` |
| oursel | 121 | `1221;1222;1223` |
| raizo | 122 | `1231;1232;1233` |
| loutis | 123 | `1241;1242;1243` |
| heriz | 124 | `1251;1252;1253` |
| nacline | 125 | `1261;1262;1263` |
| craboc | 126 | `1271;1272;1273` |
| pelou | 127 | `1281;1282;1283` |
| macrou | 128 | `1291;1292;1293` |
| algumi | 129 | `1301;1302;1303` |
| tamisou | 130 | `1311;1312;1313` |
| mottine | 131 | `1321;1322;1323` |
| arroki | 132 | `1331;1332;1333` |
| plumail | 133 | `1341;1342;1343` |
| volin | 134 | `1351;1352;1353` |
| lumite | 135 | `1361;1362;1363` |
| filili | 136 | `1371;1372;1373` |
| pistoupi | 137 | `1381;1382;1383` |
| edelune | 138 | `1391;1392;1393` |
| moussel | 139 | `1401;1402;1403` |

Chaque variante a le même poids (1 par défaut). Le générateur **100** est réaffecté à Amewthyst (`bouloche`).
L’ancien tirage couvrant toutes les espèces disparaît. Les 40 générateurs ont `tradable` et
`marketable` à `false`. Seules les 120 variantes ont ces deux indicateurs à `true` dans le catalogue préparé.
Les cosmétiques 5001–5003 y sont cachés, réservés au jeu, non échangeables et invendables.
Les anciens tarifs du fichier de développement sont supprimés à la préparation. Aucun prix direct. Aucune créature commune, ressource ou progression personnelle dans le catalogue.

Dans **Community → Inventory Service → Playtime Item Grants**, régler sur l’application du jeu
un intervalle de **60 minutes de jeu** et une fenêtre activée de **10 080 minutes** avec **3 gains
au maximum par compte**, boss et couveuse confondus. Ces valeurs sont des cibles à vérifier sur Steamworks.
La section [Playtime Item Drops](https://partner.steamgames.com/doc/features/inventory/schema#PlaytimeDrops)
précise que la seule présence de `drop_interval`, `use_drop_window`, `drop_window` ou
`drop_max_per_window` crée un compteur indépendant pour le générateur. **Omettre les quatre clés**,
même vides ou à faux, y compris sur le 100.

[Steam Inventory Service](https://partner.steamgames.com/doc/features/inventory) explique le partage
des responsabilités. En jeu ouvert, une victoire de boss (rejeux compris) ou une éclosion de couveuse
peut déclencher [TriggerItemDrop](https://partner.steamgames.com/doc/api/ISteamInventory#TriggerItemDrop)
pour son espèce. Le premier événement accepté garde la demande jusqu’à sa résolution, sans file d’attente.
Steam compte le temps, applique ses règles de fréquence et peut ne rien donner. **Sans serveur de
confiance, Steam ne certifie ni la victoire, ni la naissance, ni le choix de l’espèce.** Un client modifié peut demander
un générateur de son choix. Les vérifications locales de progression restent utiles pour le jeu,
sans constituer une preuve pour Steam.

## Propriété et progression dans le jeu

Le service compare `getAppID()` à l’AppID du **catalogue livré avec le jeu**. L’identifiant passé
à `steamInitEx` doit aussi correspondre s’il est non nul. Il vient de `steam_appid.txt` en
développement, ou vaut 0 en son absence dans l’export. Un identifiant quelconque différent de 480
ne suffit jamais. Le faux Steam injecte son propre catalogue en mémoire.

| `etat_inventaire().etat` | Sens |
|---|---|
| `local` | Démo, `--sans-steam`, banc ou autoload de la sonde. Seule la démo simule des rares, sans objet Steam. |
| `test_480` | Spacewar. Aucun inventaire du jeu, tirage, envoi de score ou publication d’équipe. |
| `indisponible` | Module ou connexion absent, initialisation refusée, compte invalide ou changé. |
| `app_inattendue` | AppID nul ou incohérent. Aucune propriété reconnue. |
| `jeu` | AppID réel attendu, compte connecté et identique à celui du démarrage. La lecture peut encore être en attente ou en échec. |

1. S’abonner à `inventaire_lu`, `inventaire_en_verification` et `inventaire_indisponible`, puis appeler
   `etat_inventaire() -> Dictionary`. Cette copie contient `etat`, `compte` (texte), `charge` (booléen),
   `fiable` (booléen) et `rares`. N’appliquer une collection que dans l’état `jeu` avec `charge` et
   `fiable` vrais. Une vérification ou une erreur suspend les droits. Le jeu conserve une copie du même compte
   avec `fiable=false`. Après retour du marché, seule une lecture commencée après ce retour rétablit les droits.
   Une session différente n’accède pas à cette copie. La fermeture de la session efface les
   exemplaires et les annonces du compte précédent. L’indisponibilité ne signifie jamais une vente.
2. Chaque entrée a la forme `{"objet":"9007199254740993","definition":1011,"espece":"bouloche","variante":1,"quantite":1}`.
   Identifier l’exemplaire par `objet` et séparer les sauvegardes par compte. Garder les deux
   identifiants en **chaînes décimales**, y compris en JSON. Deux objets de même définition restent
   distincts. L’empilement automatique est désactivé par défaut. Une pile éventuelle reste une
   instance avec sa quantité. Seule la collection complète établit la propriété. Une apparence se
   porte sur un Mon local de la même espèce, sans ajouter de créature ni changer ses caractéristiques,
   son métier, sa puissance ou sa place en duel. Le numéro négatif de la fiche d’apparence reste
   distinct du numéro positif du Mon.
3. Chaque victoire en jeu ouvert peut demander une fois `demander_tirage_boss(espece: String, jeu_ouvert: bool) -> bool`.
   Faux signifie refus immédiat (hors ligne, espèce inconnue, session non vérifiée, autre tirage
   en cours ou requête invalide). Aucun rappel dans ce cas. Une demande acceptée reçoit
   `tirage_boss_termine(espece: String, succes: bool, objet: Dictionary)`. Succès avec `{}` signifie
   zéro gain. Succès avec objet indique l’instance exacte, au format ci-dessus. Échec avec `{}`
   signifie résultat inexploitable. Ce signal sert à l’annonce. **Ne pas ajouter une créature sur
   ce signal**. Réconcilier la collection par identifiant sur
   `inventaire_lu`. Aucun tirage de rattrapage hors ligne.
4. La couveuse sauvegarde le nouveau Mon commun et la consommation de l’œuf avant toute demande.
   Avec un inventaire fiable, `demander_tirage_espece(espece: String, jeu_ouvert: bool) -> bool`
   partage les limites du boss. Le signal `tirage_confirme(espece: String, succes: bool, objet: Dictionary)`
   exige le bon compte et une nouvelle instance de la bonne espèce en un seul exemplaire.
   L’inventaire complet doit confirmer cette instance exacte. « Voir fiche » ouvre la fiche du nouveau-né.
   Refus, erreur ou expiration laissent le Mon commun. Aucune demande à la nurserie, en 480, au
   chargement ou à la reconnexion.

Le service lance `getAllItems()` à la connexion, puis toutes les cinq minutes pour repérer les
ventes externes. Il groupe sur trois secondes les changements signalés, les gains et la fermeture
de la surcouche Steam. `actualiser_inventaire() -> bool` permet une relecture explicite en cas
de changement attendu. Éviter les appels à chaque image, Steam peut répondre depuis son cache.
Après erreur, nouvel essai de lecture au bout d’une minute. Aucun nouvel essai automatique de tirage.

## Formats contrôlés

Références consultées le 13 décembre 2026 — [ISteamInventory](https://partner.steamgames.com/doc/api/ISteamInventory),
[ISteamUser](https://partner.steamgames.com/doc/api/ISteamUser), [ISteamUtils](https://partner.steamgames.com/doc/api/ISteamUtils),
[API Inventory GodotSteam](https://godotsteam.com/classes/inventory/) et
[source de la GDExtension 4.24](https://codeberg.org/godotsteam/godotsteam/src/tag/v4.24-gde/godotsteam.cpp).
Les signatures suivantes ont été lues sur `Steam` avec `ClassDB` dans Godot 4.7.2.
Le banc compare les noms, l’ordre, les types, les valeurs par défaut et les signaux du faux à l’extension.

```gdscript
steamInitEx(app_id: int = 0, embed_callbacks: bool = false) -> Dictionary
getAppID() -> int
loggedOn() -> bool
getSteamID() -> int
run_callbacks() -> void
getAllItems() -> int
triggerItemDrop(definition: int) -> int
getResultStatus(this_inventory_handle: int = 0) -> int
checkResultSteamID(steam_id_expected: int, this_inventory_handle: int = 0) -> bool
getResultTimestamp(this_inventory_handle: int = 0) -> int
getResultItems(this_inventory_handle: int = 0) -> Array
destroyResult(this_inventory_handle: int = 0) -> void
steamShutdown() -> void
signal inventory_full_update(inventory_handle: int)
signal inventory_result_ready(result: int, inventory_handle: int)
signal overlay_toggled(active: bool, user_initiated: bool, app_id: int)
```

- `steamInitEx` rend `status` (0 au succès) et `verbal`. Les deux appels d’inventaire renvoient
  directement un identifiant de résultat. Fournir cet identifiant explicitement, même à la
  destruction. Valve réserve −1 au résultat invalide. Sur Spacewar la première lecture a rendu
  **0** avec statut 1, compte et date contrôlés. L’extension réutilise aussi 0 pour désigner le dernier
  résultat. Le service accepte 0 uniquement pour une première lecture isolée au statut en attente ou
  réussi, vérifie son propre rappel et n’appelle `destroyResult(0)` que dans celui-ci. Le contrôle du
  propriétaire prend **le SteamID en premier** dans GodotSteam, ordre inverse de la fonction Valve.
- [`inventory_full_update`](https://partner.steamgames.com/doc/api/ISteamInventory#SteamInventoryFullUpdate_t)
  est facultatif. Steam ne le répète pas quand le contenu reste identique. Seul
  `inventory_result_ready` termine une demande. Exiger le code 1 à la fois sur le rappel et sur
  `getResultStatus`, vérifier le compte et l’horodatage serveur (secondes Unix).
  Seule la dernière demande de lecture peut publier la collection. Le service numérote les demandes
  pour écarter les réponses arrivées après une réponse plus récente, même à la même seconde.
  Un achat ou un gain confirmé invalide les lectures lancées avant lui.
  Une réponse d’achat ou de tirage reste partielle. Libérer les résultats, erreurs comprises,
  y compris à fermeture ou expiration après une minute. Pour le numéro 0, attendre son rappel
  ou la fermeture de session afin de ne pas libérer un autre résultat.
- `getResultItems` renvoie un tableau de dictionnaires d’entiers. `item_id` représente un uint64
  converti par [String.num_uint64](https://docs.godotengine.org/en/stable/classes/class_string.html#class-string-method-num-uint64).
  `item_definition` est un int32, `quantity` et `flags` des uint16. Exclure quantité nulle,
  indicateurs de retrait (256) ou consommation (512), définitions inconnues et cosmétiques.
  Une ligne mal formée ou un doublon contradictoire invalide la lecture entière.
- **Limite de la version 4.24** — le booléen natif de `GetResultItems` n’est pas exposé.
  Un tableau vide peut aussi indiquer un échec de copie malgré un statut réussi. Avant de retirer
  la dernière rare sur un tableau vide, le service exige un changement signalé par
  `inventory_full_update`, puis une seconde lecture complète au moins aussi récente.
  Fermer la surcouche programme une vérification sans annuler une lecture en cours. Si deux lectures
  se chevauchent, la première peut porter le seul avis de changement et la seconde confirmer le vide.
  Une panne pendant la confirmation conserve la première observation pour le même compte. Sans avis
  valide, même plusieurs réponses vides laissent la collection intacte avec `fiable=false`.
  Deux erreurs de copie silencieuses malgré un avis valide restent indiscernables d’un inventaire vide.
