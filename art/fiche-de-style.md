# Fiche de style des créatures

Une seule fiche pour toutes les créatures du jeu. Elle sert deux fois :
- le **texte commun** ci-dessous part tel quel dans chaque demande d'image à ChatGPT (`outils-art/chaine.py generer` le lit
  ici, entre les deux balises) ;
- les **règles du rendu final** sont appliquées par le script de nettoyage (`outils-art/chaine.py nettoyer`), pas à la
  main.

## Ce qu'on veut voir
- **Mignon, avec une pointe de décalé** : une créature adorable qui fait un métier absurde (une boule de poils au volant
  d'une pelleteuse). Jamais inquiétant : pas de dents pointues, pas d'arme, pas de regard méchant.
- **Formes rondes** : corps potelé, grosse tête, pattes courtes. Une silhouette simple, lisible en 32 pixels.
- **Gros yeux** : ronds, brillants, au moins un quart de la hauteur de la tête.
- **Contour** : un trait sombre uniforme (couleur `contour` de la palette) tout autour de la silhouette.
- **Vue de profil, tournée vers la droite** : la créature regarde le bord droit de l'écran (le jeu la retourne quand
  elle marche vers la gauche).
- **Fond transparent** : rien autour de la créature, ni sol, ni ombre portée, ni décor, ni texte.
- **Deux stades** : le stade 1 (bébé) et le stade 2 (après évolution) gardent les mêmes couleurs et les mêmes marques ;
  le stade 2 est plus grand et porte plus d'équipement de son métier.
- **Ressemblance** : jamais de nom de Pokémon, Palworld ou Digimon dans une demande ; chaque créature passe le contrôle
  écrit de `art/ressemblance.md` avant d'entrer dans le jeu.

## Rendu final (fait par le script)
| Règle | Valeur |
|---|---|
| Taille | stade 1 : **32 × 32** px ; stade 2 : **40 × 40** px |
| Placement | pieds sur la dernière ligne, centrée en largeur |
| Contour | 1 px, couleur `contour`, posé par le script autour de la silhouette |
| Couleurs | uniquement les **24 couleurs** de la palette ci-dessous (`art/palette.png`) |
| Transparence | tout ou rien (pas de demi-transparence) |
| Variantes rares | 3 par espèce, par changement de palette : 2 teintes rares + 1 **brillante** (dorée, contour brun) |

## Palette commune (24 couleurs)
Rangées par familles ; une famille = ombre, base, clair. Les variantes rares changent de famille la couleur dominante du
corps ; contour, blanc et gris ne changent jamais (yeux, métal). L'image de référence est `art/palette.png`, écrite par
`python outils-art/chaine.py palette`.

| # | Nom | Hex | | # | Nom | Hex |
|---|---|---|---|---|---|---|
| 0 | contour | `#2b2033` | | 12 | jaune-clair | `#fff2a0` |
| 1 | blanc | `#fff9f0` | | 13 | vert-ombre | `#2f7d4a` |
| 2 | gris-clair | `#c8c4d8` | | 14 | vert | `#62c25a` |
| 3 | gris | `#8a87a3` | | 15 | vert-clair | `#b6ec8c` |
| 4 | rose-ombre | `#a03a5a` | | 16 | bleu-ombre | `#2e5ca0` |
| 5 | rose | `#e8637d` | | 17 | bleu | `#4fa0e3` |
| 6 | rose-clair | `#ffadc0` | | 18 | bleu-clair | `#a8dcff` |
| 7 | orange-ombre | `#b0521f` | | 19 | violet-ombre | `#5f3c91` |
| 8 | orange | `#f08a3a` | | 20 | violet | `#9c6ad3` |
| 9 | orange-clair | `#ffc98a` | | 21 | violet-clair | `#d6b8ff` |
| 10 | jaune-ombre | `#c08f1e` | | 22 | brun-ombre | `#5e3b2a` |
| 11 | jaune | `#f5cb45` | | 23 | brun | `#94603c` |

## Texte commun des demandes
Envoyé en anglais (l'outil d'image le suit mieux), avant la description propre à l'espèce.

<!-- debut-texte-commun -->
Original cute creature character for a tiny desktop pet game. Style rules, follow all of them:
- Chubby, round, soft shapes; oversized head; short stubby legs; adorable and friendly, never scary (no sharp teeth, no weapons, no angry eyes).
- Very big round shiny eyes.
- Flat cartoon cel colors with at most one simple shadow tone per color; no gradients, no texture, no glow, no blur.
- Thick uniform dark plum outline (#2b2033) around the whole silhouette and around every part.
- Limited palette: plum outline, warm white, light grey, grey, and pink, orange, yellow, green, blue, purple, brown tones.
- Full body, side profile view, facing RIGHT (looking toward the right edge of the picture).
- Fully transparent background: no ground, no cast shadow, no scenery, no frame, no text, no labels.
- A simple bold silhouette that stays readable when shrunk to 32 pixels tall.
Draw TWO separate characters of the SAME species side by side on one transparent canvas, with a wide empty gap between them:
- LEFT: the baby stage, smaller.
- RIGHT: the evolved stage, about 1.4 times taller, same colors and markings, with more gear for its job.
Both face right. Nothing else in the picture.
<!-- fin-texte-commun -->
