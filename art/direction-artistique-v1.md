# Direction artistique — refonte du 25 décembre 2026

Décision de Raphaël : le style cartoon des 30 Mons des Souterrains, Rivages et Hauteurs s'applique **à tout le jeu**, avec
une interface claire et très moderne, dans l'esprit d'Aniimo. On reprend la clarté d'Aniimo, jamais ses logos, icônes,
textes ou personnages.

## Images cibles
| Fichier | Ce qu'il fixe |
|---|---|
| [cible/collection.png](cible/collection.png) ([source](cible/collection.html)) | Panneau, rail d'onglets, cartes de Mon, fiche, barres, boutons |
| [cible/aventure.png](cible/aventure.png) ([source](cible/aventure.html)) | Scène, cartes d'information posées sur un paysage, barres de vie |
| [cible/famille.png](cible/famille.png) | Un Mon redessiné (3e) à côté de trois Mons de référence, en grand et à 48 px |
| [cible/bouloche-stade1.svg](cible/bouloche-stade1.svg) | Modèle de trait à suivre pour tout dessin |

Mise en page, couleurs, formes et police se suivent. Les Mons d'exemple changent selon la partie. Le paysage d'Aventure
est une esquisse : le vrai doit être plus riche, dans le même trait.

## Interface
| Élément | Règle |
|---|---|
| Police | **Nunito** (OFL, `cible/Nunito.ttf`), embarquée dans `assets/polices/`. Repli Noto Sans SC pour le chinois. Plus de Georgia. Titres 800, libellés 700, texte 600, rien sous 11 px |
| Encre | `#2f3142`. Texte secondaire `#666b85` sur blanc. Blanc sur fond bleu ou rail |
| Fond du panneau | Dégradé vertical `#7197ea` → `#a5b1f3` (52 %) → `#dcd8f9`, coins de 26 px |
| Carte | Blanc → `#f3f5ff`, rayon 20 px, **aucun bord sombre, aucun filet doré** |
| Rail d'onglets | **Capsule fine façon Aniimo** (Raphaël, 2026-12-26 ; remplace le rail des images cibles) : `#34364a` à 85 %, 60 px de large, bouts ronds. Icônes blanches **pleines**, sans libellé, séparées d'un court trait. Onglet ouvert : ovale vert vif `#b4f445`, icône encre. Nom à côté de l'icône au survol ou au clavier. Onglet nouveau : repère vert ; sauvegarde à regarder : point rouge sur Réglages |
| Bouton principal | Jaune `#ffd93d`, encre, rayon 16 px. Un seul par zone |
| Bouton secondaire | Blanc ou `#eceffb`, encre, rayon 14 px |
| Choix entre vues | Capsule sombre `#34364a`, vue active en pastille blanche |
| Sélection | Anneau jaune `#ffd93d` de 4 px |
| Barre | 8 px, ronde, rail `#e6e9f7`. Vie : 18 px avec le chiffre dedans, vert `#2fbf7c` ou corail `#ff5f6d` |
| États | Réussite `#2fbf7c`, manque ou danger `#ff5f6d`, information `#4c7dff` |
| Métiers | Mine `#8b5cf6` / `#efe8ff`, Ferme `#2fae66` / `#e2f8ea`, Atelier `#f58a1f` / `#ffeedc`, Cuisine `#ef5a93` / `#ffe6ef` (vif : puce et barre ; pâle : fond de carte) |
| Qualités | Les 5 couleurs habituelles, éclaircies pour des cases blanches |
| Socle d'un Mon | Ovale blanc translucide et deux anneaux fins, plus l'îlot d'herbe |

Les couleurs, polices et formes vivent dans `scripts/interface/style.gd`. Aucun autre script n'écrit une couleur
d'habillage en dur. Le contraste d'un texte reste d'au moins 4,5:1. Mouvements courts (120 à 200 ms), sans horloge
permanente : la bande reste sous 1 % de processeur et 150 Mo.

## Dessins
- **SVG écrit à la main**, repère de 512 × 512, source dans `art/sources/`, rendu PNG par script. Le jeu lit le PNG.
- Trait extérieur `#2b2033` de 10 px, trait intérieur de 5 à 8 px, bouts et angles ronds.
- Par couleur : un aplat, **une** ombre plus foncée, **un** reflet. Ni dégradé, ni lueur, ni mèche de poil, ni filigrane.
- Mon : tête énorme, yeux noirs brillants à reflet blanc, joues roses, bouche souriante, pattes courtes, trois quarts
  tourné vers la **droite**, fond transparent, pieds sur la ligne de base.
- Une espèce redessinée garde ses couleurs, son métier et son signe distinctif, mais perd ses petits détails.
- Preuve : le dessin posé à côté de trois Mons de référence (blairelle, volin, tamisou), en grand **et** à 48 px. S'il se
  distingue des autres au premier coup d'œil, il est à refaire.
- Ressemblance : règles de [ressemblance.md](ressemblance.md), inchangées.
