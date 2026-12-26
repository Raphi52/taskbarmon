# Fiche de style des icônes

**La direction du jeu est dans [direction-artistique.md](direction-artistique.md)** : elle tranche en cas de doute. Les
Mons se dessinent avec [outils-art/LISEZMOI.md](../outils-art/LISEZMOI.md).

# Icônes des compétences

Une icône par compétence (`donnees/competences.json`, 5 par espèce), dessin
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
