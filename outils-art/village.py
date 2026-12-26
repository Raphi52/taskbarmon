"""Images de la page Village : dessins bruts de ChatGPT (art/direction-artistique.md) -> assets/village/.

Commandes (depuis la racine du dépôt) :
  python outils-art/village.py nettoyer <dossier des bruts> [nom...]   détoure, recadre et réduit chaque dessin
  python outils-art/village.py facades                                 les bâtiments en petit pour la bande
  python outils-art/village.py planche <fichier>                       tout ce qui est posé, pour le relire

Un bâtiment et ses trois paliers (mine1, mine2, mine3...) sont posés sur la même ligne de sol, au centre d'un carré :
la page les échange sans rien déplacer. Le palier 1 reste plus petit que le 3 dans son cadre.
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

RACINE = Path(__file__).resolve().parent.parent
IMAGES = RACINE / "assets" / "village"
COTE = 512
# Largeur occupée dans le carré, par palier : le bâtiment grandit quand on l'améliore.
PALIERS = {"1": 0.74, "2": 0.87, "3": 0.98}
BATIMENTS = ["mine", "ferme", "atelier", "cuisine"]
# Pièces posées par-dessus ou à part : centrées, et réduites à la taille où elles servent.
PIECES = {"ailes": 384, "roue": 256, "couveuse": 256, "couveuse-doree": 256}
# La marmite du palier 2 déborde de sa maison : à la même largeur, elle paraîtrait plus riche que le palier 3.
RETOUCHES = {"cuisine2": 0.80}
# Sur la bande rien ne tourne : ailes et roue sont peintes sur la façade, au repère de VIE (paysage_village.gd).
FACADE = 192
POSEES = {"ferme1": ("ailes", 0.5, 0.644, 0.5), "ferme2": ("ailes", 0.561, 0.406, 0.54), "ferme3": ("ailes", 0.5, 0.392, 0.56),
          "atelier1": ("roue", 0.342, 0.644, 0.2), "atelier2": ("roue", 0.317, 0.736, 0.27), "atelier3": ("roue", 0.386, 0.444, 0.3)}
FOND = (1800, 903)
# Le ciel et les montagnes, étirés vers le haut : les places descendent sous l'en-tête de la page.
HORIZON, ETIREMENT = 230, 1.22


def detourer(image: Image.Image) -> Image.Image:
    """Retire le liseré coloré du détourage et les miettes : le trait noir redevient le bord du dessin."""
    pixels = np.asarray(image.convert("RGBA")).copy()
    plein = pixels[..., 3] > 200
    morceaux, nombre = ndimage.label(plein)
    tailles = ndimage.sum(plein, morceaux, range(1, nombre + 1))
    plein = np.isin(morceaux, 1 + np.flatnonzero(tailles > 0.002 * plein.size))
    coeur = ndimage.binary_erosion(plein, iterations=3)
    # Chaque point du bord reprend la couleur du dessin la plus proche, puis le bord est relissé.
    _, (y, x) = ndimage.distance_transform_edt(~coeur, return_indices=True)
    pixels[..., :3] = pixels[y, x, :3]
    bord = ndimage.gaussian_filter(ndimage.binary_erosion(plein, iterations=1).astype(float), 1.1)
    pixels[..., 3] = np.round(np.clip(bord, 0, 1) * 255).astype(np.uint8)
    return Image.fromarray(pixels)


def poser(dessin: Image.Image, cote: int, part: float, au_sol: bool) -> Image.Image:
    dessin = dessin.crop(dessin.getchannel("A").point(lambda a: 255 if a > 20 else 0).getbbox())
    echelle = min(cote * part / dessin.width, cote * part / dessin.height)
    taille = (round(dessin.width * echelle), round(dessin.height * echelle))
    # Réduire en alpha prémultiplié, sinon le bord prend la couleur des points transparents.
    dessin = dessin.convert("RGBa").resize(taille, Image.LANCZOS).convert("RGBA")
    cadre = Image.new("RGBA", (cote, cote))
    haut = max(0, round(cote * 0.99) - taille[1]) if au_sol else (cote - taille[1]) // 2
    cadre.paste(dessin, ((cote - taille[0]) // 2, haut))
    return cadre


def fond(image: Image.Image) -> Image.Image:
    """Le panneau est deux fois plus large que haut, avec des coins ronds de 24 points pour 1200."""
    haut = round(image.width * FOND[1] / FOND[0])
    image = image.convert("RGB")
    bas = round(HORIZON * ETIREMENT)
    toile = Image.new("RGB", (image.width, haut))
    toile.paste(image.crop((0, 0, image.width, HORIZON)).resize((image.width, bas), Image.LANCZOS))
    toile.paste(image.crop((0, HORIZON, image.width, HORIZON + haut - bas)), (0, bas))
    image = toile.resize(FOND, Image.LANCZOS)
    grand = Image.new("L", (FOND[0] * 2, FOND[1] * 2))
    ImageDraw.Draw(grand).rounded_rectangle((0, 0, grand.width - 1, grand.height - 1), 72, fill=255)
    image.putalpha(grand.resize(FOND, Image.LANCZOS))
    return image


def nettoyer(bruts: Path, noms: list[str]) -> int:
    IMAGES.mkdir(parents=True, exist_ok=True)
    tous = [b + p for b in BATIMENTS for p in PALIERS] + [*PIECES, "fond"]
    for nom in noms or tous:
        image = Image.open(bruts / f"{nom}.png")
        if nom == "fond":
            image = fond(image)
        elif nom in PIECES:
            image = poser(detourer(image), PIECES[nom], 0.98, False)
            if nom.startswith("couveuse"):
                image = image.crop(image.getbbox())
        else:
            image = poser(detourer(image), COTE, RETOUCHES.get(nom, PALIERS[nom[-1]]), True)
        image.save(IMAGES / f"{nom}.png", optimize=True)
    return 0


def facades() -> int:
    for nom in [b + p for b in BATIMENTS for p in PALIERS]:
        image = Image.open(IMAGES / f"{nom}.png").convert("RGBA")
        if nom in POSEES:
            piece, x, y, part = POSEES[nom]
            cote = round(part * COTE)
            dessin = Image.open(IMAGES / f"{piece}.png").convert("RGBa").rotate(20, Image.BICUBIC).resize((cote, cote), Image.LANCZOS)
            calque = Image.new("RGBA", image.size)
            calque.paste(dessin.convert("RGBA"), (round(x * COTE - cote / 2), round(y * COTE - cote / 2)))
            image = Image.alpha_composite(image, calque)
        poser(image, FACADE, 1.0, True).save(IMAGES / f"facade-{nom}.png", optimize=True)
    return 0


def planche(sortie: Path) -> int:
    c = 360
    feuille = Image.new("RGB", (5 * c, 5 * c), "#8fc46a")
    rangees = [[b + p for p in PALIERS] for b in BATIMENTS] + [list(PIECES)]
    for j, rangee in enumerate(rangees):
        for i, nom in enumerate(rangee):
            image = Image.open(IMAGES / f"{nom}.png").convert("RGBA").resize((c, c), Image.LANCZOS)
            feuille.paste(image, (i * c, j * c), image)
    # À droite, les trois paliers à la taille où la page les montre.
    for j, b in enumerate(BATIMENTS):
        for i, p in enumerate(PALIERS):
            image = Image.open(IMAGES / f"{b}{p}.png").convert("RGBA").resize((200, 200), Image.LANCZOS)
            feuille.paste(image, (3 * c + 20 + i * 220, j * c + 140), image)
    feuille.save(sortie)
    return 0


if __name__ == "__main__":
    if len(sys.argv) >= 3 and sys.argv[1] == "nettoyer":
        sys.exit(nettoyer(Path(sys.argv[2]), sys.argv[3:]))
    if len(sys.argv) == 2 and sys.argv[1] == "facades":
        sys.exit(facades())
    if len(sys.argv) == 3 and sys.argv[1] == "planche":
        sys.exit(planche(Path(sys.argv[2])))
    print(__doc__)
    sys.exit(2)
