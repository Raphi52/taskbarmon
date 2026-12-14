# Taskbar Mon (nom de travail)

Jeu gratuit pour Windows. Les Mons vivent dans un espace libre de la barre des tâches.
Si le jeu ne peut pas vérifier la place disponible, la bande reste juste au-dessus.
L'aventure se termine **sans clic, sans achat et sans Steam**. Le marché Steam reste à valider sur le véritable
AppID du jeu.

## Jouer

Depuis les sources, placer Godot 4.7.2 portable dans `.outils/godot/`, puis lancer
`powershell -NoProfile -ExecutionPolicy Bypass -File lancer.ps1`. Ajouter `-Demo` pour une partie accélérée
isolée sans sauvegarde. Sur Windows, garder les cinq fichiers de l’export ensemble et lancer
`.\TaskbarMon.exe -- --sans-steam` depuis ce dossier dans PowerShell. Le mode local conserve la partie.

### Premiers gestes

Le jeu démarre en anglais. Pour changer de langue, ouvrir la patte **Team → Settings → Language**.

1. **Placer la bande** — Glisser la poignée gauche pour la déplacer, la droite pour régler sa largeur.
   La molette alterne entre aventure et village. La position et la largeur sont conservées au retour.
   Si seule la patte reste visible, cliquer dessus puis décocher **Settings → Hide the game strip**.
2. **Choisir l’équipe** — **Team** ouvre **Adventure**. Passer à **Expedition**. Au départ, Amewthyst,
   Spudbud et Gearbil partent ensemble. Pour remplacer un Mon, le sélectionner puis choisir son remplaçant.
   Choisir **Fight** ou **Gather** pour chacun, puis **Apply changes**. Les trois combattent et récoltent.
   Le village reçoit leur butin même sans résident.
3. **Cibler une carte** — Dans **Expedition**, choisir le bâtiment, comparer les cartes avec les flèches,
   puis **Repeat map → Apply changes**. Le rendement par minute inclut le repos et dépend des aptitudes
   de l’équipe et de la richesse de la carte. Pour repartir, choisir **Resume map** avec le numéro
   proposé, puis **Apply changes**.
   **Replay** sur la bande ne rejoue la carte qu’une fois.
4. **Améliorer le village** — Quand la mine affiche **Ready**, ouvrir **Expedition → Upgrade · Mine → Pay 12 Ore**.
   **Mine → 3** indique le prochain niveau visé. **Got** indique le dernier gain reçu, pas le stock.

### Les 30 tampons du carnet

1. Ouvrir **Team → Adventure → Travel journal** en bas à droite, ou le marque-page **Open journal →**
   dans **Expedition**. **Next stamp** indique le prochain boss à capturer, puis un défi manquant.
   Feuilleter les dix cartes laisse l’équipe en route. **← Back** ou Échap ramène à la préparation.
2. Comparer **Target** (objectif), **Best** (record) et **Run forecast** (prévision du trio). Chaque carte
   rapporte trois tampons permanents, indépendants des étoiles des rares. Capturer le **Boss**, finir dans
   le temps indiqué (**Time**, hors repos et absence) et récolter au moins la quantité indiquée (**Haul**,
   les deux gisements même à stock plein). Seuls les tours gagnés comptent. Les deux records peuvent
   venir de tours différents.
3. Pour retenter la première carte, choisir **Set up a repeat · Map 1**. Si un autre choix est en attente,
   confirmer avec **Switch to map 1**. Régler **Fight** ou **Gather** pour chaque Mon, puis cliquer sur
   **Apply changes** dans **Expedition**. Seules les cartes débloquées peuvent être lancées.

**Vérifier en jeu.** Sur une partie neuve, laisser le trio de départ capturer Knitpaca sans intervenir.
Le carnet passe à **1/30** et propose **Firefly Forge**. Sélectionner **Honey Mine** pour lire
**Caught**, **36 s** et **26** dans la colonne **Best**. Les records restent visibles après avoir
quitté puis relancé le jeu. Une fois les dix boss capturés, le carnet propose de refaire Honey Mine
en **21 s** ou moins. Le bouton **Resume map 10** suivi de **Apply changes** ramène le trio à **Star Peak**.

### Progression

- **Aventure** — Chaque niveau alterne
  deux combats et deux récoltes avant le boss. La première victoire capture ce boss et améliore son métier.
  Après une défaite, l'équipe s'entraîne au niveau précédent puis revient. Rejouer rapporte de l'expérience et
  des ressources, sans doubler le boss local ni son bonus. Après le dixième boss, le dernier niveau se répète.
- **Village et Fabrication** — Ouvrir la patte pour déplacer un Mon, comparer deux fiches, améliorer un bâtiment
  ou commander un équipement. Les résidents produisent en plus de l’équipe en expédition.
  Six recettes, cinq commandes en attente au maximum, une pièce par porteur. Les stocks sont plafonnés à
  9 999 par ressource. Un ancien excédent reste disponible jusqu'à sa dépense.
- **Couveuse et Nurserie** — La couveuse consomme automatiquement du minerai, des récoltes et des outils.
  La nurserie réserve deux parents disponibles pendant 120 s contre deux plats. Le bébé commun prend l'espèce
  du premier parent. Pour chaque potentiel, il hérite de l'un des deux parents au hasard et gagne cinq points,
  jusqu'à 100. Les sauvages sont attrapées automatiquement par l'équipe quand le jeu est ouvert.
- **Retour** — Sauvegarde locale toutes les 30 s, lors des actions du panneau, des victoires de boss,
  des naissances de la nurserie et à la fermeture. Le village, les œufs et la fabrication avancent pendant
  huit heures d'absence au maximum. Le combat attend le retour. Aucune sauvage ni tirage de rare pendant l'absence.
  Après une absence, **Resources → While you were away** conserve pendant la session le temps crédité,
  les éclosions et les variations de stock après les dépenses de la couveuse.

## Amis, variantes et Steam

Sans Steam, les passages, duels automatiques et classements utilisent des équipes d'exemple. Avec le service
du jeu, les rencontres reposent sur les équipes enregistrées des amis. Le classement additionne les niveaux.
Chaque boss capturé et ses variantes partagent **une seule place**, au meilleur niveau acquis sur ce compte.
Les cinq meilleurs Mons disponibles participent au duel. Seuls le niveau et le stade influencent sa force.

Les dix espèces ont chacune trois variantes rares. En jeu ouvert, une victoire de boss peut déclencher une
demande de tirage à Steam. Seul l'inventaire confirmé établit la propriété. Un objet reçu reste bloqué tant
que son propriétaire n'a pas vaincu ce boss. Les garanties de combat et de métier sont respectivement
100/90, 95/95 et 90/100. L'élevage gratuit permet d'atteindre 100/100. Seuls l'espèce, la variante et ses
garanties suivent l'objet. Expérience, équipement, ascendance, ressources et bébés restent locaux.

L'AppID de développement **480** ne permet ni tirage réel dans ce jeu ni accès au marché depuis la fiche.
Les essais avec le faux service ne valident ni la distribution ni les échanges sur Steam.
Voir le [catalogue](steam/CATALOGUE.md) et les [contrôles Steam](steam/A-FAIRE-PAR-RAPHAEL.md).

## Rejouer les mesures

`powershell -NoProfile -ExecutionPolicy Bypass -File lancer-tests.ps1` joue le banc sans écran.
Le [parcours complet](tests/jeu/test_parcours_complet.gd) monte `scenes/bande.tscn` avec une sauvegarde de
test neuve puis une v1. Les lignes `PARCOURS`, `BOSS`, `TEMPS`, `HERITAGE` et `REJEU` donnent les relevés.

Pour vérifier le [carnet](tests/interface/test_parcours_carnet.gd), chercher les lignes `VOYAGE` dans
la sortie du même banc. Sur une partie de test neuve sans Steam, le trio atteint **10/30** sans clic
en 573 s de jeu. Il rejoue les dix cartes avec un panier et deux brassards (**20/30**), puis trois
paniers et trois priorités **Gather**. La ligne `VOYAGE complet` doit confirmer **30/30** après
rechargement et le banc doit sortir avec le code 0.

Le [contrôle du panneau](tests/interface/test_parcours_panneau.gd) couvre les clics, les deux extrémités de
la liste et les trois langues. Les règles de travail se trouvent dans [AGENTS.md](AGENTS.md).
