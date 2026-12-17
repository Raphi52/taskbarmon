# Fiche de style des créatures

Une seule fiche pour toutes les créatures du jeu. **Zéro pixel art** (choix de Raphaël, 2026-12-02) : dessin lisse
façon anime / cartoon. Elle sert deux fois :
- le **texte commun** ci-dessous part tel quel dans chaque demande d'image à ChatGPT (`outils-art/chaine.py generer` le lit
  ici, entre les deux balises) ;
- les **règles du rendu final** sont appliquées par le script de nettoyage (`outils-art/chaine.py nettoyer`), pas à la
  main.

## Ce qu'on veut voir
- **Mignon, avec une pointe de décalé** : une créature adorable qui fait un métier absurde (une boule de poils au volant
  d'une pelleteuse). Jamais inquiétant : pas de dents pointues, pas d'arme, pas de regard méchant.
- **Dessin lisse anime / cartoon** : traits nets, aplats de couleur avec une ombre douce et un reflet par couleur, comme
  une mascotte de jeu mobile ou un autocollant. Ni pixels, ni rendu 3D, ni texture bruitée.
- **Formes rondes** : corps potelé, grosse tête, pattes courtes.
- **Gros yeux** : ronds, brillants, avec un reflet blanc ; au moins un quart de la hauteur de la tête.
- **Contour épais** : un trait sombre (prune `#2b2033`) gras et régulier tout autour de la silhouette, plus fin à
  l'intérieur.
- **Couleurs vives** : 2 ou 3 couleurs principales franches par créature, gaies et saturées.
- **Deux lectures** :
  - **sur la barre (~48 px, la taille d'un emoji)** : une grande silhouette simple, grandes formes, 2-3 couleurs ; aucun
    détail fin dont dépendrait la lecture (une antenne d'un trait, un outil minuscule disparaissent) ;
  - **en grand** (collection, éclosion, apparition d'une rare) : détaillée — touffes de poils, reflets des yeux,
    coutures, rayures —, des détails en bonus qui ne changent pas la silhouette.
- **Vue de trois quarts, tournée vers la droite** : les deux yeux visibles (lecture d'emoji), le corps tourné vers le
  bord droit de l'écran (le jeu la retourne quand elle marche vers la gauche).
- **Fond transparent** : rien autour de la créature, ni sol, ni ombre portée, ni décor, ni texte.
- **Deux stades** : le stade 1 (bébé) et le stade 2 (après évolution) gardent les mêmes couleurs et les mêmes marques ;
  le stade 2 est plus grand et porte plus d'équipement de son métier.
- **Ressemblance** : jamais de nom de Pokémon, Palworld ou Digimon dans une demande ; chaque créature passe le contrôle
  écrit de `art/ressemblance.md` avant d'entrer dans le jeu.

## Référence de rendu (décors, menus)
Captures d'Idle Pixel:Champion dans `C:\Users\raphael.vilain\Documents\Autowin\taskbar-mon\idle-champion\` : on y prend
la façon de peindre les **décors** et les **menus brillants**, jamais les personnages (ils copient Pokémon). Ces images
ne partent **jamais** en `--reference` à l'outil d'image.

## Rendu final (fait par le script)
| Règle | Valeur |
|---|---|
| Format | PNG RGBA **512 × 512**, bords lissés (transparence douce) |
| Cadrage | marge de 8 px ; stade 1 dans 80 % de la case, stade 2 dans toute la case : le stade 2 paraît plus grand |
| Placement | pieds sur la ligne de base (8 px au-dessus du bas), centrée en largeur |
| Couleurs | celles du dessin, sans réduction ni grille de pixels |
| Variantes rares | 3 par espèce, par **changement de teinte** de l'image lisse (voir ci-dessous) |
| Affichage dans Godot | réduction **lissée** : filtre linéaire + mipmaps (`project.godot`), jamais Nearest |

### Variantes rares
Le script trouve la couleur du corps (celle qui couvre le plus de la créature, contour et yeux mis à part) et ne change
qu'elle ; le contour, les yeux et le métal gris ne bougent pas.

| Corps | rare 1 | rare 2 | brillante |
|---|---|---|---|
| coloré | teinte + 120° | teinte + 240° | **or**, contour brun |
| déjà doré (teinte 30-60°), ou dont une rare tombe dans ce jaune | teinte + 120° | teinte + 240° | **platine** (argent bleuté) |
| blanc ou gris clair | teinté **bleu** | teinté **rose** | **or**, contour brun |

Le nom de la teinte obtenue (rouge, orange, jaune, vert, turquoise, bleu, violet, rose, or, platine) est écrit dans
`donnees/especes.json`.

## Texte commun des demandes
Envoyé en anglais (l'outil d'image le suit mieux), avant la description propre à l'espèce.

<!-- debut-texte-commun -->
Original cute creature character for a cozy desktop pet game. Style rules, follow all of them:
- Smooth, clean 2D cartoon / anime illustration, like a polished mobile game mascot or a die-cut sticker. NOT pixel art (no visible pixels), not a 3D render.
- Chubby, round, soft shapes; oversized head; short stubby limbs; adorable and friendly, never scary (no sharp teeth, no weapons, no angry eyes).
- Very big round shiny eyes with a white highlight.
- Bright, saturated, cheerful colors: 2 or 3 main colors per character. Clean cel shading: one soft shadow tone and one highlight per color; no noisy texture, no heavy gradient, no glow, no blur.
- Thick, bold, uniform dark plum outline (#2b2033) around the whole silhouette; thinner lines inside.
- It must still read like an emoji when shrunk to 48 pixels tall: one big simple silhouette, big shapes, no thin part or tiny prop the reading depends on. Small details (fur tufts, eye shine, stitches, stripes) are welcome for the large view, as long as they do not change the silhouette.
- Full body, three-quarter view turned toward the RIGHT, both eyes visible, facing RIGHT (toward the right edge of the picture).
- Fully transparent background: no ground, no cast shadow, no scenery, no frame, no text, no labels, no signature.
Draw TWO separate characters of the SAME species side by side on one transparent canvas, with a wide empty gap between them:
- LEFT: the baby stage, smaller.
- RIGHT: the evolved stage, about 1.25 times taller, same colors and markings, with more gear for its job.
Both face right. Nothing else in the picture.
<!-- fin-texte-commun -->

# Icônes des compétences

Une icône par compétence (`donnees/competences.json`, 5 par espèce), même façon de dessiner que les créatures : dessin
lisse anime / cartoon, contour épais prune, couleurs vives, **zéro pixel art**. Elle se lit à **40 px** dans la fiche
du Mon et reste propre à 128 px.

- **Attaque** (a1, a2) : l'**outil ou le geste du métier absurde** de l'espèce, pris en pleine action, découpé comme un
  autocollant, **sans disque de fond** ; un élan ou un petit éclat reste collé à l'objet.
- **Passif** (p1, p2, p3) : un **objet symbole sur un disque rond** cerné de prune. La couleur du disque dit l'effet :
  force **rouge**, récolte **vert**, riposte réduite **bleu ciel**, XP **violet**, métier au village **jaune or**.
- Les couleurs de l'espèce reviennent dans ses objets (le violet et le jaune de Bouloche, le rose de Poelpe…).
- Ni texte, ni lettre, ni chiffre ; jamais d'arme, de sang ni de feu.

Une demande par espèce : texte commun ci-dessous + description des 5 icônes (`art/demandes.json`, clé `competences`).
L'outil dessine les 5 sur une planche 3:2 (≈ 512 px par icône) gardée dans `art/sources/competences/<espèce>.png` ;
une icône refaite seule va dans `art/sources/competences/<id>.png` et passe devant la planche.
`python outils-art/chaine.py nettoyer-icones` découpe, détoure et cadre chaque icône au centre d'un carré (même marge,
même taille) vers `assets/competences/<id>.png`, **128 × 128 RGBA** ; Godot l'importe en filtre linéaire + mipmaps.
`python outils-art/chaine.py planche-icones <png>` montre les 50 à 40 et 128 px.

<!-- debut-texte-icones -->
Set of skill icons for a cute, cozy desktop pet game where chubby creatures do absurd jobs (a fluffy cat driving a toy excavator, a potato driving a tractor). Style rules, follow all of them:
- Smooth, clean 2D cartoon / anime illustration, like polished mobile game skill icons or die-cut stickers. NOT pixel art (no visible pixels), not a 3D render, not a photo.
- Chunky, round, soft shapes; bright, saturated, cheerful colors, 2 or 3 main colors per icon. Clean cel shading: one soft shadow tone and one highlight per color; no noisy texture, no heavy gradient, no glow, no blur.
- Thick, bold, uniform dark plum outline (#2b2033) around each icon's whole silhouette; thinner lines inside.
- Each icon must stay readable when shrunk to 40 pixels: ONE big simple object filling the icon, no thin part, no tiny prop the reading depends on. Small details are welcome for the large view as long as they do not change the silhouette.
- Cute and friendly, never scary: no weapon, no blood, no fire, no sharp teeth.
- No text, no letters, no numbers anywhere.
- Fully transparent background around the icons: no scenery, no square tile, no frame, no labels, no signature.
Two kinds of icons:
- ACTIVE skill: the tool or the gesture of the creature's job, caught in action, drawn as a free die-cut sticker shape with NO background disc; one or two bold swooshes or a chunky burst may touch the object to show the action, inside the same outline.
- PASSIVE skill: one symbol object on a ROUND colored disc (a flat circle badge with its own thick plum outline); the object stays mostly inside the disc. Disc color by effect: combat power = warm red; gathering = leaf green; less counterattack damage = sky blue; adventure XP = violet; job output at home = golden yellow.
Layout: exactly FIVE separate icons on one transparent canvas, all about the same size, with a wide empty gap between neighbours, none touching another icon or the canvas edge:
- TOP ROW: icon 1 on the left, icon 2 on the right (the two ACTIVE skills).
- BOTTOM ROW: icons 3, 4 and 5, left to right (the three PASSIVE round badges).
Nothing else in the picture.
<!-- fin-texte-icones -->
