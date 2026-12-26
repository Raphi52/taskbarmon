# Direction artistique v2 — 3D cartoon à contour noir (26 décembre 2026)

Demande de Raphaël (conv-3229) : partir de ce que réussit Pixel Idle: Champion (combat au tour par tour, grand flash du
Mon qui joue) et faire **beaucoup mieux**, sans le copier. **Rien de pixelisé.** Rendu **3D cartoon à bord noir**, façon
Borderlands en bien plus doux : **seulement les contours**. Des créatures au dessin plus fort que tout ce qui existe.
Remplace la v1 ([direction-artistique-v1.md](direction-artistique-v1.md)) pour les Mons, objets, bâtiments et décors.
De la v1 on garde la mise en page, la police Nunito et les composants de `scripts/interface/style.gd`.

## Images cibles (`art/cible/v2/`) : le niveau minimum
| Fichier | Ce qu'il fixe |
|---|---|
| `geolynx.png`, `cervest.png`, `wokraken.png`, `kilnossus.png` | Rendu et force d'un adulte |
| `amewthyst.png` | Rendu et charme d'un bébé |
| `combat.html` (à ouvrir : animé), `combat-repos.png`, `combat-flash.png`, `combat-impact.png` | Combat, flash, impact |
| `decor-combat.png` | Décor : le bas de l'image reste vide et calme |
| `village.png` | Accueil et objets du monde |

## Rendu
- Volumes sculptés, formes simples de jouet, grosses mèches, ombres douces en 2 ou 3 paliers, lumière de bord.
- Contour noir net sur la silhouette et les grandes formes. **Jamais** de hachures, griffures, crasse, texture de croquis,
  fourrure réaliste, dessin plat ni pixels.
- Trois couleurs dominantes par Mon. Lisible à **40 px** : on reconnaît sa silhouette sur la barre.
- Décors : même rendu, contour plus fin, plus clair au loin, sans personnage ni texte.

Texte de rendu à reprendre tel quel dans chaque demande d'image, avec une image cible en `--reference` :

> High-end stylised cartoon 3D character render, clearly sculpted three-dimensional volumes, smooth clean toy-like shapes,
> chunky simplified fur clumps, big appealing eyes, soft cel shading in two or three broad light steps, gentle rim light,
> saturated colours, and a clean bold black ink outline around the silhouette and the main shapes only (toon-shaded 3D
> look). Absolutely no hatching, no scratches, no grime, no sketch texture, no pixel art, not a flat 2D drawing, not
> realistic fur. No text, no ground, no shadow, transparent background, whole creature visible with a generous empty
> margin on every side.

## Règles de création d'un Mon
1. **L'outil pousse dans le corps.** Le métier n'est jamais un accessoire tenu : queue-pioche, bois-faux, tête-wok.
2. **Une seule idée inoubliable**, visible en silhouette noire. Une idée de trop s'enlève.
3. **Bébé et adulte racontent une histoire** : le bébé porte la même idée, trop grande ou trop lourde pour lui.
4. **Une attitude** : fier, farceur, têtu, rêveur. Jamais inquiétant.
5. Noms **anglais**, en jeu de mots, identiques dans toutes les langues. Voir [bible-des-mons.md](bible-des-mons.md).
6. Ressemblance : [ressemblance.md](ressemblance.md) reste obligatoire. Un Mon douteux est refait. Jamais de nom de
   licence dans une demande d'image.

## Combat
- Au tour par tour : à chaque coup, **un seul** Mon joue, chacun son tour, puis l'ennemi riposte. Les règles de force, de
  durée et de butin ne changent pas : le coup de l'équipe est porté par le Mon dont c'est le tour.
- **Flash** quand une attaque spéciale part : la scène s'assombrit, une bande oblique aux couleurs du Mon traverse l'écran,
  le Mon surgit en très grand et déborde de la bande, son nom et celui de l'attaque claquent. Puis l'attaque, l'impact
  (éclair blanc, secousse, éclats) et les dégâts en gros chiffres. Coup normal : élan court, sans flash.
- Toujours automatique, aucun clic exigé. Un réglage coupe les flashs et les secousses.

## Contraintes
Moins de 1 % de processeur et 150 Mo (`mesurer-legerete.ps1`). Les grandes images se chargent au besoin et se libèrent.
Aucune animation quand la fenêtre est cachée.

## Interface (26 décembre 2026)

Composants dans `scripts/interface/style.gd`, repris par toutes les pages.

- **Le Mon est la vedette** : en grand sur la couleur de son métier (`Style.Vedette`), rayons derrière lui, ombre au sol ;
  oreilles, cornes et outils débordent du cadre.
- **Le cadre dit la rareté** : blanc pour un commun, or pour une Shiny I, glace pour une II, arc-en-ciel pour une III, avec
  une étoile numérotée (`Style.Medaille`). Une espèce inconnue reste grise.
- **Boutons épais** à contour noir, qui descendent sur leur tranche (`Style.relief`). Le jaune reste à l'action principale.
- **Icônes d'onglets et de métiers** en 3D cartoon et en couleurs, jamais teintées (`outils-art/icones_interface.gd`).
- Mouvements courts (0,2 s au plus), jamais en boucle.
