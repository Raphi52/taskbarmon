# Taskbar Mon (nom de travail)

Jeu gratuit pour Windows. Les Mons vivent dans une bande transparente au-dessus de la barre des tâches.
L'aventure se termine **sans clic, sans achat et sans Steam**. Le marché Steam reste à valider sur le véritable
AppID du jeu.

## Jouer

Depuis les sources, placer Godot 4.7.2 portable dans `.outils/godot/`, puis lancer
`powershell -NoProfile -ExecutionPolicy Bypass -File lancer.ps1`. Ajouter `-Demo` pour une partie accélérée
isolée sans sauvegarde. Sur l'export Windows, `TaskbarMon.exe -- --sans-steam` force le mode local.

- **Aventure** — Bricolin part seul pendant que Bouloche et Patatou travaillent. Chaque niveau alterne
  deux combats et deux récoltes avant le boss. La première victoire capture ce boss et améliore son métier.
  Après une défaite, l'équipe s'entraîne au niveau précédent puis revient. Rejouer rapporte de l'expérience et
  des ressources, sans doubler le boss local ni son bonus. Après le dixième boss, le dernier niveau se répète.
- **Village et Fabrication** — Ouvrir la patte pour déplacer un Mon, comparer deux fiches, améliorer un bâtiment
  ou commander un équipement. Un à trois aventuriers, un seul rôle par Mon et toujours un travailleur au village.
  Six recettes, cinq commandes en attente au maximum, une pièce par porteur. Les stocks sont plafonnés à
  9 999 par ressource. Un ancien excédent reste disponible jusqu'à sa dépense.
- **Couveuse et Nurserie** — La couveuse consomme automatiquement du minerai, des récoltes et des outils.
  La nurserie réserve deux parents disponibles pendant 120 s contre deux plats. Le bébé commun prend l'espèce
  du premier parent. Pour chaque potentiel, il hérite de l'un des deux parents au hasard et gagne cinq points,
  jusqu'à 100. Les sauvages sont attrapées automatiquement par l'équipe quand le jeu est ouvert.
- **Retour** — Sauvegarde locale toutes les 30 s, lors des actions du panneau, des victoires de boss,
  des naissances de la nurserie et à la fermeture. Le village, les œufs et la fabrication avancent pendant
  huit heures d'absence au maximum. Le combat attend le retour. Aucune sauvage ni tirage de rare pendant l'absence.
  Dans Réglages, « Masquer la bande » laisse uniquement la patte et le jeu continue.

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
Le [contrôle du panneau](tests/interface/test_parcours_panneau.gd) couvre les clics, les deux extrémités de
la liste et les trois langues. Les règles de travail se trouvent dans [AGENTS.md](AGENTS.md).
