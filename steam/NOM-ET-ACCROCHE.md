# Nom et accroche — à trancher avant la page Steam

Relevé du **25 décembre 2026**, noms recontrôlés le **26**. Rien n’est renommé : **le choix revient à Raphaël**.

## Pourquoi changer de nom

| Jeu de la barre des tâches | État | Marché Steam | Amis | Mons qui travaillent au village |
|---|---|---|---|---|
| [TASMON: Taskbar Monsters](https://store.steampowered.com/app/4985540) | sorti le 11 août 2026, gratuit, 116 avis, 63 % positifs | non cité | non cité | non cité |
| [Traymon World: Taskbar Monster RPG](https://store.steampowered.com/app/5045040) | sorti le 25 novembre 2026, gratuit, 352 avis, 42 % positifs | **oui** : monstres, équipement, œufs | non cité | non cité |
| [Taskbar Tamers](https://store.steampowered.com/app/5415920) | annoncé, gratuit | **oui** : rares et brillants | **oui** : combats et visites | non cité |

- « Taskbar Mon » se confond avec les trois. Éviter `Taskbar`, `Tray` et la terminaison `-mon`.
- **Les rares échangeables ne distinguent plus le jeu**, les visites d’amis bientôt plus. Restent propres au jeu,
  d’après ces pages : les Mons qui **font tourner un village** avec des métiers absurdes, et le **boss de la semaine
  battu à plusieurs amis**. L’accroche commence donc par le travail.

## Huit noms

Cherchés dans la boutique et la communauté Steam, sur itch.io (par recherche web) et l’App Store : aucun jeu du même nom
trouvé. Ces recherches retrouvent bien les noms déjà pris (*TASMON*, *Whisker Works*, *Barlings*). Un nom peut échapper
à une recherche : refaire celle du nom retenu juste avant de créer la page.
**Aucune recherche de marque déposée n’a été faite** : la faire (INPI, EUIPO, USPTO) sur le nom retenu, avant tout achat.

| Nom | Ce qu’il évoque | Domaine .com |
|---|---|---|
| **Joblings** (conseillé) | petites créatures avec un métier ; court, se retient | pris |
| **Oddjoblings** | métiers absurdes, plus unique mais plus long | libre |
| **Hardhatlings** | casques de chantier ; difficile à dire hors anglais | libre |
| **Workimals** | animaux au travail, compris tout de suite | pris |
| **Shiftimals** | animaux qui prennent leur service | libre |
| **Critterworks** | l’atelier des bestioles | pris |
| **Fluffworks** | l’usine à boules de poils | pris |
| **Barfolk** | le petit peuple de la barre ; « bar » évoque aussi un café | pris |

Voisins à connaître : [Jarlings](https://cedardesktools.itch.io/jarlings) (petites créatures en bocal, prototype sur
itch.io) sonne comme *Joblings* ; [Critter Corps](https://crittercorps.itch.io/critter-corps) ressemble à *Critterworks* ;
[Fluff Factory](https://simpleghost.itch.io/fluff-factory) ressemble à *Fluffworks*.

Écartés : *Barlings* ([déjà un jeu de créatures](https://umaylabs.itch.io/barlings) sur la Touch Bar des Mac), *Whiskerworks*
(déjà sur Steam et itch.io), *Shiftlings* (jeu sorti sur consoles et PC), *Edgelings*
(déjà sur l’App Store), *Traylings* (trop proche de Traymon).

## Accroche

Phrase courte : **« Ils bossent dans ta barre des tâches. Toi, tu peux continuer. »**

Description courte de la page (300 caractères au plus chez Steam) :

- **EN** — Tiny Mons with ridiculous jobs run a village on your taskbar while you work. They mine, cook, hatch eggs and catch wild Mons on their own. Hunt rare ones to trade, and cross bars with your friends to beat the weekly boss together.
- **FR** — De petits Mons aux métiers absurdes font tourner un village sur ta barre des tâches pendant que tu travailles. Ils minent, cuisinent, couvent et capturent tout seuls. Trouve des rares à échanger et croise la barre de tes amis pour battre le boss de la semaine.
- **ZH** — 一群做着奇葩工作的小伙伴，在你的任务栏上经营村庄。你忙你的，它们自己挖矿、做饭、孵蛋、捕捉野生伙伴。收集可交易的稀有伙伴，与好友的任务栏相遇，一起击败每周首领。

Les mots « à échanger », « to trade » et « 可交易的 » n’entrent sur la page qu’une fois l’échange testé sur
l’application Steam du jeu ([règle du dépôt](A-FAIRE-PAR-RAPHAEL.md)).

## Une fois le nom choisi

1. **Protéger les parties d’abord.** `config/name` de `project.godot` donne son nom au dossier des sauvegardes
   (`%APPDATA%\Godot\app_userdata\Taskbar Mon\`). Le changer seul ferait repartir tous les joueurs de zéro : garder ce
   dossier ou recopier les parties, avec un test.
2. Puis `scripts/interface/interface.gd` (titre de la fenêtre), `scripts/jeu/jeu.gd` (messages), `export_presets.cfg`
   (nom du produit et du fichier), `exporter.ps1`, `tests/verifier-export.ps1`, `README.md` et `AGENTS.md`.
