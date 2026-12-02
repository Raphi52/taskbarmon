# Steam — schéma d'inventaire et réglages

Ce que Steam doit connaître du jeu. Le code qui s'en sert : `scripts/en_ligne/service_en_ligne.gd` (seul à parler à
Steam). Ce qui reste à prouver ou à faire sur le compte Steamworks : [`A-FAIRE-PAR-RAPHAEL.md`](A-FAIRE-PAR-RAPHAEL.md).

## `itemdefs.json` — les objets d'inventaire (format ItemDef de Steamworks)

**Source du format** : « Steam Inventory Schema », documentation Steamworks,
<https://partner.steamgames.com/doc/features/inventory/schema> (lue le 2026-12-02). Le fichier suit son « ItemDef Schema
Example » : un objet `{ "appid", "items": [...] }`, une définition par objet, propriétés du tableau « ItemDef
Properties » (`itemdefid`, `type`, `bundle`, `name`, `name_<langue>`, `description`, `display_type`, `name_color`,
`background_color`, `price_category`, `tradable`, `marketable`, `drop_interval`, `use_drop_window`, `drop_window`,
`drop_max_per_window`). Les booléens et les réglages de tirage sont écrits comme dans les exemples de cette page
(`"tradable": true`, `"drop_interval": 30`, `"use_drop_window": "true"`, `"drop_window": "1440"`).
`tests/steam/test_schema_steam.gd` refuse toute propriété hors de cette liste.

| itemdefid | Quoi | Échangeable / vendable |
|---|---|---|
| `100` | **Générateur au temps de jeu** (`playtimegenerator`) : appelé par `TriggerItemDrop`, il donne une des rares | non |
| `1000 + 10 × n + v` | **Variante rare** `v` (1 à 3) de l'espèce n° `n` (ordre de `donnees/especes.json` le 2026-12-02 : `1011` = Bouloche rare I ... `1103` = Poêlpe rare III) | oui, délai de 7 jours |
| `5001`, `5002`, `5003` | **Cosmétiques** : mini casque de chantier, écharpe arc-en-ciel, couveuse dorée (ne rendent rien plus fort) | oui, délai de 7 jours |

- **Aucune créature commune** ni ressource : elles restent sur le compte du joueur (AGENTS.md, Marché).
- **Générateur** : `bundle` = toutes les rares, à poids égal (grammaire officielle : recettes séparées par `;`).
  **Intervalle** : `drop_interval` = 60 minutes de jeu avant un tirage. **Plafond** : 3 rares au plus par fenêtre de
  7 jours (`use_drop_window` `"true"`, `drop_window` `"10080"` minutes, `drop_max_per_window` `"3"` ; Steam plafonne à
  10). C'est Steam qui tient le compte du temps de jeu et du plafond, jamais le PC du joueur.
- **Délai de 7 jours avant échange et revente** : `market_tradable_restriction` et `market_marketable_restriction` = 7.
  Ces deux noms ne sont pas dans la page du schéma : ils viennent de
  <https://partner.steamgames.com/doc/features/inventory/economy/GetAssetClassInfo> (« The number of days the item will
  be untradable after purchase [...] Valve games use a value of 7 ») et entrent ici par l'« Extended Schema » de la page
  du schéma (« You can also define any additional properties that you need that are specific to your game »). Que Steam
  les applique bien à un objet obtenu par le générateur reste à vérifier sur le compte Steamworks (voir le fichier à faire).
- **Propriétés propres au jeu** (« Extended Schema ») : `espece` + `variante` sur chaque rare (la correspondance objet ->
  espèce/variante que lit le service), `cosmetique` sur chaque cosmétique.
- **Langues** : `name`, `description`, `display_type` en anglais ; `_french` et `_schinese` (noms de langue de l'API
  Steam) pour le français et le chinois simplifié, repris de `donnees/especes.json`.
- **Pas encore d'images** (`icon_url`, `icon_url_large`) : il faut des adresses publiques, 200 × 200 et 2048 × 2048
  recommandés.
- **`appid` = 480** pour le développement ; à remplacer par l'AppID du jeu avant l'envoi sur Steamworks (on ne peut
  pas charger de schéma sur l'app 480, qui est à Valve).

**Ajouter une espèce** : ajouter ses 3 rares avec le numéro suivant (n = 11, 12...) et leurs itemdefid dans le `bundle`
du générateur ; ne jamais renuméroter un objet existant (les joueurs les possèdent). Le banc de tests dit ce qui manque.

## `../steam_appid.txt` — AppID de développement

`480` : l'app de test de Valve (Spacewar), le temps d'avoir l'AppID du jeu. Le service le lit pour démarrer Steam
depuis les sources. **Ne pas le livrer** dans la version exportée : lancé par Steam, le jeu reçoit son AppID de Steam.
Sur l'app 480, notre schéma n'existe pas : les rares y sont tirées par le faux local ; seuls l'inventaire et le
classement y sont lus.

## Comment le service choisit (journal du jeu, une ligne)

| Situation | Mode | Ligne du journal |
|---|---|---|
| Client Steam lancé, AppID du jeu | Steam : `TriggerItemDrop(100)`, inventaire lu, score d'équipe envoyé | `Steam connecté (app N) : rares tirées par Steam.` |
| Client Steam lancé, app de test 480 | Steam, rares par le faux local | `Steam connecté (app 480) : app de test, rares tirées par le faux local.` |
| Client fermé ou absent, sans AppID | local | `Steam absent, mode local : Steam ne démarre pas (code ...).` |
| Extension non chargée | local | `Steam absent, mode local : module GodotSteam non chargé (addons/godotsteam).` |
| `-- --sans-steam` | local | `Steam absent, mode local : lancé avec --sans-steam.` |
| `-- --demo` | local (rien ne part sur Steam) | `Steam laissé de côté, mode local : mode démo (rien ne part sur Steam).` |
| Banc de tests, sonde | local | `Steam absent, mode local : Steam laissé au banc de tests ou à la sonde (taskbar_mon/sans_steam).` |

Classement : `team_score`, la somme des niveaux de l'équipe (une rare compte comme une commune), envoyé à la
sauvegarde automatique s'il a monté, au plus une fois par 10 minutes (Steam : 10 envois par 10 minutes). Le jeu ne
crée jamais le classement : il le cherche, et n'envoie rien s'il n'existe pas.
