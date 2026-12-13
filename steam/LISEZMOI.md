# Steam — inventaire des boss et réglages avant activation

**État du dépôt** — l’AppID de développement est `480` (Spacewar). Aucun marché actif n’est
déduit du banc local. Le jeu passe par [ServiceEnLigne](../scripts/en_ligne/service_en_ligne.gd).
[InventaireSteam](../scripts/en_ligne/inventaire_steam.gd) décode les objets, sans accès au client.

## Catalogue et tirage commun

[Le schéma Valve](https://partner.steamgames.com/doc/features/inventory/schema) décrit le fichier
`{ "appid": 480, "items": [...] }`, ses propriétés et la grammaire des générateurs.
[Le catalogue](itemdefs.json) contient 33 objets possédables et dix `playtimegenerator`.
Les champs propres au jeu sont `boss` sur les générateurs, `espece` et `variante` sur les rares,
`cosmetique` sur les accessoires. Les noms utilisent l’anglais par défaut, puis les suffixes
`_french` et `_schinese`. L’ordre des niveaux et celui des lignes du fichier ne changent aucun identifiant.

| Boss | Générateur | `bundle` des trois variantes I, II et III |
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

Chaque variante a le même poids (1 par défaut). Le générateur **100** est réaffecté à Bouloche.
L’ancien tirage couvrant toutes les espèces disparaît. Les dix générateurs ont `tradable` et
`marketable` à `false`. Les 30 variantes et les cosmétiques 5001 (casque), 5002 (écharpe) et
5003 (couveuse) conservent leurs identifiants et les deux indicateurs à `true`. Aucun prix
direct sur les rares. Aucune créature commune, ressource ou progression personnelle dans le catalogue.

Dans **Community → Inventory Service → Playtime Item Grants**, régler sur l’application du jeu
un intervalle de **60 minutes de jeu** et une fenêtre activée de **10 080 minutes** avec **3 gains
au maximum par compte**, tous boss confondus. Ces valeurs sont des cibles à vérifier sur Steamworks.
La section [Playtime Item Drops](https://partner.steamgames.com/doc/features/inventory/schema#PlaytimeDrops)
précise que la seule présence de `drop_interval`, `use_drop_window`, `drop_window` ou
`drop_max_per_window` crée un compteur indépendant pour le générateur. **Omettre les quatre clés**,
même vides ou à faux, y compris sur le 100.

[Steam Inventory Service](https://partner.steamgames.com/doc/features/inventory) explique le partage
des responsabilités. Le client demande l’évaluation lors de la capture d’un boss, jeu ouvert.
Steam compte le temps, applique ses règles de fréquence et peut ne rien donner. **Sans serveur de
confiance, Steam ne certifie ni la victoire ni le choix du boss.** Un client modifié peut demander
un générateur de son choix. Les vérifications locales de progression restent utiles pour le jeu,
sans constituer une preuve pour Steam.

## Contrat de ServiceEnLigne pour le lot 6

Le service compare `getAppID()` à l’AppID du **catalogue livré avec le jeu**. L’identifiant passé
à `steamInitEx` doit aussi correspondre s’il est non nul. Il vient de `steam_appid.txt` en
développement, ou vaut 0 en son absence dans l’export. Un identifiant quelconque différent de 480
ne suffit jamais. Le faux Steam injecte son propre catalogue en mémoire.

| `etat_inventaire().etat` | Sens |
|---|---|
| `local` | Démo, `--sans-steam`, banc ou sonde. Ancien tirage local des naissances pour compatibilité, sans objet Steam. |
| `test_480` | Spacewar. Aucun inventaire du jeu, tirage, envoi de score ou publication d’équipe. |
| `indisponible` | Module ou connexion absent, initialisation refusée, compte invalide ou changé. |
| `app_inattendue` | AppID nul ou incohérent. Aucune propriété reconnue. |
| `jeu` | AppID réel attendu, compte connecté et identique à celui du démarrage. La lecture peut encore être en attente ou en échec. |

1. S’abonner à `inventaire_lu(rares: Array[Dictionary])` et `inventaire_indisponible()`, puis appeler
   `etat_inventaire() -> Dictionary`. Cette copie contient `etat`, `compte` (texte), `charge` (booléen),
   `fiable` (booléen) et `rares`. N’appliquer une collection que dans l’état `jeu` avec `charge` et
   `fiable` vrais. Une erreur conserve la dernière lecture du même compte avec `fiable=false`.
   Une session différente n’accède pas à cette copie. La fermeture de la session efface les
   exemplaires et les annonces du compte précédent. L’indisponibilité ne signifie jamais une vente.
2. Chaque entrée a la forme `{"objet":"9007199254740993","definition":1011,"espece":"bouloche","variante":1,"quantite":1}`.
   Identifier l’exemplaire par `objet` et séparer les sauvegardes par compte. Garder les deux
   identifiants en **chaînes décimales**, y compris en JSON. Deux objets de même définition restent
   distincts. L’empilement automatique est désactivé par défaut. Une pile éventuelle reste une
   instance avec sa quantité. Seule la collection complète établit la propriété. Le lot 6 doit
   encore exiger la victoire personnelle pour jouer le boss acquis, sans transférer XP, équipement,
   ascendance, ressources ou bébés.
3. À la capture, appeler une fois `demander_tirage_boss(espece: String, jeu_ouvert: bool) -> bool`.
   Faux signifie refus immédiat (hors ligne, espèce inconnue, session non vérifiée, autre tirage
   en cours ou requête invalide). Aucun rappel dans ce cas. Une demande acceptée reçoit
   `tirage_boss_termine(espece: String, succes: bool, objet: Dictionary)`. Succès avec `{}` signifie
   zéro gain. Succès avec objet indique l’instance exacte, au format ci-dessus. Échec avec `{}`
   signifie résultat inexploitable. Ce signal sert à l’annonce. **Ne pas ajouter une créature sur
   ce signal**, ni sur `rare_obtenue` pour Steam. Réconcilier la collection par identifiant sur
   `inventaire_lu`. Aucun tirage de rattrapage hors ligne.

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
  destruction. Écarter 0 (valeur implicite de l’extension) et −1 (invalide). Le contrôle du
  propriétaire prend **le SteamID en premier** dans GodotSteam, ordre inverse de la fonction Valve.
- [`inventory_full_update`](https://partner.steamgames.com/doc/api/ISteamInventory#SteamInventoryFullUpdate_t)
  est facultatif. Steam ne le répète pas quand le contenu reste identique. Seul
  `inventory_result_ready` termine une demande. Exiger le code 1 à la fois sur le rappel et sur
  `getResultStatus`, vérifier le compte et l’horodatage serveur (secondes Unix).
  Seule la dernière demande de lecture peut publier la collection. Le service numérote les demandes
  pour écarter les réponses arrivées après une réponse plus récente, même à la même seconde.
  Un achat ou un gain confirmé invalide les lectures lancées avant lui.
  Une réponse d’achat ou de tirage reste partielle. Libérer les résultats, erreurs comprises,
  ainsi que ceux encore attendus à la fermeture ou après une minute sans réponse.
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

## Contrôles avant activation sur le vrai AppID

- [ ] Préparer le catalogue avec le véritable AppID et les icônes accessibles. Livrer le même AppID
  dans le catalogue lu par le jeu. Exclure `steam_appid.txt` de l’export. Vérifier la connexion
  via Steam et l’identité de l’application et du compte.
- [ ] Vérifier les définitions effectivement enregistrées dans Steamworks, notamment le remplacement
  du 100 et l’effacement de ses quatre anciennes valeurs. Contrôler le plafond d’application avec
  plusieurs boss différents sur un même compte, y compris le refus du quatrième gain dans la fenêtre.
- [ ] Vérifier les droits d’échange, l’accès au marché de la communauté, les prix des cosmétiques
  et la commission. **Sept jours avant échange et revente restent une cible à confirmer** sur
  des objets reçus et achetés. Les anciens champs personnalisés `market_tradable_restriction` et
  `market_marketable_restriction` ont été retirés. Le schéma ItemDef ne garantit aucun délai par ces champs.
- [ ] Prouver sur le vrai jeu le tirage vide, le gain du bon boss, l’achat, la vente d’un seul
  exemplaire, la reprise après déconnexion et le verrou de victoire. Vérifier séparément
  `team_score` et les équipes d’amis. Une rare n’ajoute aucun point au classement.

**Preuve locale reproductible** — lancer `powershell -NoProfile -ExecutionPolicy Bypass -File .\lancer-tests.ps1`
à la racine. Les scénarios de `tests/steam/test_*.gd` utilisent le faux Steam et l’introspection
de l’extension, sans connexion réelle, achat, écriture distante ni publication.
