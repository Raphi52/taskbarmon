# Taskbar Mon — contexte du dépôt

> Nom de travail. Jeu Steam gratuit : des créatures mignonnes vivent dans une bande posée sur la barre des tâches de
> Windows, travaillent toutes seules, font éclore des œufs, attrapent des créatures sauvages ; certaines naissent rares
> et se vendent sur le marché Steam. Conception validée le 2026-12-01 par Raphaël Vilain (conv-2259) ; fiche complète,
> avec sources : `D:\AutoWinOS\.autowin-data\autowin-os\grill\taskbar-mon.md`.

## Priorité
**Le plus vite possible** vers un jeu jouable : pas de date fixée. Règle de coupe : ce qui n'est pas prêt passe en mise à
jour ; on ne retarde pas le reste pour lui.

## Décisions (ne pas les rediscuter dans un lot ; un doute → le chef du plan)
| Sujet | Décision |
|---|---|
| But | Carton viral façon TBH: Task Bar Hero (gratuit, échanges sur le marché Steam) |
| Équipe | Les agents d'Autowin font presque tout ; Raphaël décide, joue la version du moment, valide |
| Modèle | Gratuit. Revenus : commission sur les ventes du marché Steam + cosmétiques. **Rien de payant ne rend plus fort** |
| Différence | (1) chasse aux créatures **rares échangeables** — l'idée principale ; (2) elles **travaillent** pour toi façon Palworld ; (3) ta barre **croise celle des autres** (amis Steam) |
| Boucle | Créatures au travail dans la base (mine, ferme, atelier) → ressources → couveuse → œufs qui éclosent ; créatures sauvages qui traversent la barre (toutes les 20-40 min de jeu ouvert, à régler) et que l'équipe attrape seule ; certaines naissances sont rares ; équipes des amis qui passent → duels automatiques + classement |
| Combat | **Au tour par tour, automatique, jamais de clic exigé** (Raphaël, 2026-12-26) : à chaque coup un seul Mon joue, chacun son tour ; une attaque spéciale déclenche un grand flash du Mon. Forces, durées et butin inchangés |
| Capture | Automatique par l'équipe, **sans objet lancé** (pas de « boule » : mécanique visée par les brevets de Nintendo) |
| Évolution | Niveaux gagnés en travaillant ; une évolution (2 stades). Pas d'élevage au lancement |
| Équipe d'aventure | **Un seul Mon au départ ; les places 2 et 3 s'achètent dans l'arbre du village, talent Renfort, comme dans Task Bar Hero** (Raphaël, 2026-12-25) : 2e place tôt et peu chère, 3e comme gros objectif ; la place achetée se remplit seule. Une partie déjà commencée garde ses trois places. Les tests dont le sujet n'est pas le départ partent de `tests/depart_trio.gd` |
| Compétences | **Arbre par espèce, façon TBH** (Raphaël, 2026-12-14) : 2 attaques spéciales qui partent seules en combat (la 2e au stade 2) + 3 passifs à 3 rangs ; 1 point par niveau gagné ; points placés seuls par défaut, réinitialisation gratuite ; branche peinte dans la fiche du Mon. **Consultables partout où on voit un de nos Mons** (Raphaël, 2026-12-25) : clic droit, relié par `scripts/interface/pousse.gd` ; un nouvel écran qui montre un Mon s'y relie aussi. Duels inchangés (niveau et stade) |
| Mon au village | **Un clic l'éclaire et ouvre son menu** (Raphaël, 2026-12-25) : compétences, fiche, équipement, destinations avec l'écart de production. Un clic ailleurs ou Échap le referme (`scripts/interface/menu_mon.gd`) |
| Équipement | **Bases connues, bien faites** (Raphaël, 2026-12-15) : sac à cases façon Minecraft / Diablo, 5 qualités aux couleurs habituelles, 3 pièces identiques = 1 de la qualité suivante (Archero), fabrication en nombre avec file d'attente. Un seul écran pour équiper : **Inventaire**. Aucune qualité ne s'achète, rien ne part sur le marché Steam |
| Combinateur | **3 Mons de la même espèce en donnent 1 de cette espèce, stats tirées au hasard** (Raphaël, 2026-12-16) : meilleur niveau gardé, gratuit, définitif. Jamais un rare, ni en entrée ni en sortie. Dans l'onglet **Collection**, avec un bouton qui prend les 3 plus faibles |
| Onglets | **Trois au départ, puis un à chaque étape utile, annoncé par une pancarte en bois** (Raphaël, 2026-12-23) : Aventure, Mon équipe et Réglages, puis Village, Talents (l'arbre commun à tous les Mons, sorti du Village le 2026-12-25), Collection, Expédition, Fabrication, Ressources, Inventaire. Jamais de clic exigé. Une partie déjà commencée garde tous ses onglets. Un nouvel onglet entre dans `scripts/jeu/onglets.gd` avec son étape |
| Nurserie | **Dans l'onglet Collection**, à côté du combinateur (Raphaël, 2026-12-16) : deux clics dans la grille choisissent les parents A et B, le bébé prend l'espèce de A. Pas d'onglet à part |
| Économie | **Mix équilibré : Paliers + Drops de biome + Carburant auto + Maîtrise** (Raphaël, 2026-12-18, conv-2773) : (1) bâtiments niv 1→10 avec plafond de stock évolutif, 24 équipements en 3 paliers T1–T3 (cartes 1–3, 4–7, 8–10) et fusion 3→1 payante ; (2) 3 Essences de biome (Souterrains, Rivages, Hauteurs) + drops directs d'équipement sur les boss, **liés au compte** (jamais sur le marché Steam), + affûtage d'équipement (+1 à +15) ; (3) carburant auto ON/OFF : Festin (plats → XP/vitesse d'aventure) et Surchauffe Couveuse (éclosion ×3 + 2e œuf déblocable) ; (4) trop-plein auto (>80 % du stock) vers la **Maîtrise du Village** (rang infini, +1 % rendement/XP global) |
| Créatures | 40 espèces, chacune avec des variantes rares (changements de couleurs). **Redessinées et renommées en anglais le 2026-12-26** : [art/bible-des-mons.md](art/bible-des-mons.md). Les identifiants ne changent jamais |
| Ton | **Mignon, avec une pointe de décalé** : créatures adorables qui font des métiers absurdes (une boule de poils qui conduit une pelleteuse). Jamais inquiétant |
| Dessin | **100 % IA, retouché par les agents** ; la page Steam portera la mention IA. Depuis le 2026-12-26 : images faites par **ChatGPT** (`image-chatgpt.mjs`) d'après les images cibles, puis nettoyées par script |
| Style | **3D cartoon à contour noir, partout** (Raphaël, 2026-12-26) : façon Borderlands en bien plus doux, seulement les contours. **Zéro pixel**, zéro hachure. Règles et images cibles : [art/direction-artistique.md](art/direction-artistique.md). L'interface claire du 25 décembre reste (cartes blanches, rail sombre, police ronde). Remplace le dessin cartoon plat en SVG |
| Marché | **Seules les créatures rares + quelques cosmétiques** s'échangent/se vendent ; communes et ressources restent sur le compte |
| Public | Les gens qui passent leurs journées sur PC, monde entier |
| Langues | Anglais, chinois simplifié, français dès la sortie |

## Réglages techniques par défaut
- **Moteur** : Godot **4.7.2**, GDScript typé. Exécutable portable dans `.outils/godot/` (ignoré par git) :
  `.outils/godot/Godot_v4.7.2-stable_win64_console.exe` (console : `--headless` pour les tests et les exports).
- **Fenêtre** : bande sans bordure, fond transparent, toujours au-dessus, posée juste au-dessus de la barre des tâches de
  l'écran principal, sur toute sa largeur ; les clics traversent la bande sauf sur les créatures et l'interface ; masquée
  quand une application est en plein écran.
- **Légèreté** : moins de 1 % de processeur et 150 Mo de mémoire en tâche de fond (images par seconde basses, mode
  faible consommation de Godot).
- **Clics** : aucun clic obligatoire ; un clic donne un petit coup de pouce (récolter, caresser).
- **Hors ligne** : le jeu avance hors ligne, plafonné à 8 h ; les créatures rares ne tombent que jeu ouvert.
- **Sauvegarde** : locale (user://), puis Steam Cloud.
- **Images** : ChatGPT avec `node D:\AutoWinOS\scripts\image-chatgpt.mjs --prompt "<texte>" --sortie <png>
  [--fond transparent] [--reference <png>]` (gratuit sur le compte ChatGPT ; `generer-image.mjs` est payant : interdit
  sans demande de Raphaël), avec le texte de rendu et une image cible de `art/direction-artistique.md`. Puis nettoyage par
  script : fond transparent, même cadrage, même taille. Le jeu réduit **avec lissage** (linéaire + mipmaps, jamais Nearest).
  Les variantes rares = changements de teinte faits par script.
- **Animations** : faites par le code (rebond, étirement, balancement, outil qui bouge), pas image par image.
- **Ressemblance** : jamais de nom de Pokémon / Palworld / Digimon dans les demandes à l'IA ; chaque créature comparée aux
  créatures officielles avant d'entrer dans le jeu ; une créature douteuse est refaite.
- **Steam** : GodotSteam (GDExtension, Godot 4). En développement : AppID de test **480** (Spacewar). Inventaire Steam :
  objets « vendables » seulement pour les rares et les cosmétiques ; **le tirage des rares est fait par Steam** (objets
  donnés au temps de jeu), jamais par le jeu sur le PC ; revente 7 jours après obtention. Classement Steam.
- **Robots** : défense dans le code, sans modération à la main (plafond d'objets échangeables par compte et par semaine,
  échanges ouverts après quelques heures de jeu, aucun bannissement sans preuve).
- **Croisement des barres, v1** : sans serveur à soi — classement Steam + rencontres avec les amis connectés par le réseau
  Steam.

## Règles du dépôt
- Dépôt git **privé** (jamais public : le code montrerait aux robots les règles du marché). Aucune clé ni secret commité.
- Plusieurs agents travaillent ici en même temps : commit de ses seuls chemins (`git commit -- <chemins>`), jamais de
  `git add -A`, de `reset --hard`, de `stash` ni de `checkout --` sur le travail des autres.
- **Deux machines** développent ce jeu et ne se voient que par GitHub. Avant un gros lot : `git fetch`, puis partir de
  `origin/main` ; à la fin, envoyer tout de suite. Un commit entré dans le `main` d'un poste sans partir en ligne bloque
  ensuite tous les envois de ce poste : réunir les deux versions dans une copie séparée, tester, refaire `git fetch`,
  puis pousser sans `--force`.
- Chaque fonctionnalité a un test qui tourne sans écran (`--headless`) ; une modification d'écran se prouve par une
  capture lue.
- La suite entière (`lancer-tests.ps1` sans `-Cible`) attend son tour : une à la fois sur le poste, le contrôle d'envoi
  (`npm test`) d'abord. Pendant le travail, jouer `-Cible <test>`, qui part tout de suite.
- `build\windows` est la version que Raphaël lance (ignorée par git, donc jamais à jour toute seule). Une fois le
  travail réuni sur main et testé, le dernier à finir (le chef, pour un plan de lots) la refait depuis
  `D:\TaskbarMon` avec `exporter.ps1`, puis la contrôle avec
  `tests\verifier-export.ps1 -Distribution .\build\windows`.
- Séparation avec Autowin OS : ne jamais nommer ce jeu dans un fichier suivi par git de `D:\AutoWinOS` (motif gardé dans
  `D:\AutoWinOS\entreprise\usinejeux\identite.json`). Les outils propres au jeu restent ici.
