# Steam — ce qui reste à faire ou à prouver (Raphaël)

État au 2026-12-02 (lot 4). Le jeu démarre et se joue **sans Steam** (faux service local) ; avec Steam, il se branche
sur l'**app de test 480** de Valve. Ce qui suit ne se prouve **qu'avec Steam installé et connecté**, et pour la plupart
**qu'avec le vrai compte Steamworks du jeu** : l'app 480 appartient à Valve, on ne peut pas y charger notre schéma
d'objets ni y créer notre classement.

## Déjà prouvé sur ce poste (Steam installé et connecté, app 480)

- [x] GodotSteam 4.24 se charge dans Godot 4.7.2 et démarre Steam : `tests/steam/sonde_steam.gd`, code 0
  (classement « Quickest Win » trouvé, 5 scores lus, inventaire lu).
- [x] Le jeu lancé normalement écrit `Steam connecté (app 480) : app de test, rares tirées par le faux local.` puis
  cherche son classement `team_score` (absent de l'app 480 : rien n'est envoyé).
- [x] Sans Steam (`-- --sans-steam`), le jeu écrit `Steam absent, mode local : lancé avec --sans-steam.` et se joue.

## 1. Ouvrir le compte Steamworks (Steam Direct)

Source : <https://partner.steamgames.com/steamdirect> (lue le 2026-12-02).

- [ ] Créer le compte partenaire sur <https://partner.steamgames.com>, signer les accords numériques.
- [ ] Donner la banque (le titulaire du compte doit être le nom de la pièce d'identité), remplir le questionnaire
  fiscal, passer la vérification d'identité. Compter **15 à 30 jours** pour ces papiers.
- [ ] Payer le **droit d'entrée de 100 $ US** par jeu (non remboursable ; récupéré sur un paiement une fois que le jeu a
  fait au moins 1 000 $ US de revenus).
- [ ] Noter l'**AppID** du jeu reçu en échange. Délais ensuite : **21 jours** entre le paiement et la première sortie ;
  page « à venir » publique **au moins 2 semaines** avant la sortie ; revue de la page et du jeu en 1 à 5 jours.

## 2. Brancher le vrai AppID

- [ ] Remplacer `480` par l'AppID du jeu dans `steam_appid.txt` et dans `steam/itemdefs.json` (`"appid"`).
- [ ] Vérifier que `steam_appid.txt` n'est **pas** livré dans la version exportée (lot 7) : lancé par Steam, le jeu
  reçoit son AppID de Steam.

## 3. Inventaire Steam (rares et cosmétiques)

Sur le site Steamworks de l'app, rubrique Inventory Service :

- [ ] Activer le service d'inventaire, puis charger `steam/itemdefs.json` (format :
  <https://partner.steamgames.com/doc/features/inventory/schema>). Vérifier qu'il est accepté sans erreur.
- [ ] **Délai de 7 jours** : le schéma porte `market_tradable_restriction` et `market_marketable_restriction` = 7 (noms
  de <https://partner.steamgames.com/doc/features/inventory/economy/GetAssetClassInfo>). Cette page dit que ces valeurs
  « ne sont pas imposées » par Steam dans le cas d'un serveur d'objets à soi : vérifier, sur une rare reçue, que Steam
  affiche bien « échangeable / vendable dans 7 jours » ; sinon trouver le réglage du délai dans les options de l'app.
- [ ] Activer les échanges et le **marché de la communauté** pour l'app, et régler la commission du jeu (revenu prévu).
- [ ] Héberger les images des objets à une adresse publique (`icon_url` 200 × 200, `icon_url_large` 2048 × 2048) et les
  ajouter au schéma (aucune image d'objet n'existe encore).
- [ ] **Prix des 3 cosmétiques** : `price_category` est à `1;VLV100` (0,99 $), valeur provisoire — à décider.
- [ ] **Réglages du générateur** (itemdefid 100), provisoires — à décider : 60 minutes de jeu avant un tirage,
  **3 rares au plus par semaine**, les 30 rares à chances égales.

À prouver ensuite, jeu lancé avec le vrai AppID et Steam connecté :

- [ ] Une naissance jeu ouvert déclenche `TriggerItemDrop(100)` ; après 60 minutes de jeu, une rare arrive dans
  l'inventaire Steam **et** dans l'équipe, avec la bonne espèce et la bonne variante.
- [ ] Le plafond tient : pas plus de 3 rares en 7 jours sur un même compte.
- [ ] L'inventaire est relu au lancement (les rares du compte sont reconnues ; un cosmétique n'est pas pris pour une
  créature).
- [ ] Une rare se met en vente sur le marché et s'échange avec un ami, **après** le délai de 7 jours ; une créature
  commune n'apparaît jamais dans l'inventaire Steam.

## 4. Classement (score d'équipe)

- [ ] Créer sur Steamworks le classement **`team_score`** (Stats & Achievements > Leaderboards) : tri décroissant,
  affichage numérique, envoi par le jeu permis. Le jeu ne le crée jamais lui-même.
- [ ] À prouver : après une sauvegarde automatique, le score (somme des niveaux de l'équipe) apparaît au classement ;
  il ne repart pas plus d'une fois par 10 minutes ; il ne baisse jamais (« garder le meilleur »).

## 4 bis. Croisement des barres (équipe-fantôme des amis, lot 5)

L'équipe-fantôme est un petit fichier écrit dans Steam Cloud, partagé, puis attaché à l'entrée du joueur sur
`team_score` (`scripts/en_ligne/service_en_ligne.gd`, `publier_equipe_fantome`) ; celles des amis reviennent par les
entrées « amis » de ce classement. Sans Steam et en démo, les équipes d'exemple de `donnees/croisement.json` passent.

- [ ] Activer Steam Cloud pour l'app : page « Steam Cloud Settings » de Steamworks, régler `Byte quota per user`
  (1 Ko suffit, le fichier fait ~250 octets) et `Number of files allowed per user` (au moins 1), puis Save et Publish
  (source : <https://partner.steamgames.com/doc/features/cloud>, lue le 2026-12-02).
- [ ] À prouver avec deux comptes amis : après une sauvegarde automatique (score envoyé) puis 10 minutes, l'équipe de
  l'un traverse la bande de l'autre (30 à 60 minutes de jeu ouvert), le duel se joue, et le classement des amis montre
  les deux scores.

## 5. Pas encore dans le jeu (à prévoir)

- [ ] L'équipe ne se règle pas encore sur l'inventaire Steam : une rare vendue sur le marché reste dans l'équipe, une
  rare achetée n'y entre pas. Le service lit déjà l'inventaire (signal `inventaire_lu`).
- [ ] Les cosmétiques existent dans le schéma, pas encore dans le jeu.
- [ ] Défense contre les robots côté Steam (échanges ouverts après quelques heures de jeu, plafond d'objets
  échangeables par compte et par semaine) : le plafond du générateur en couvre une partie ; le reste est à régler sur
  Steamworks.
