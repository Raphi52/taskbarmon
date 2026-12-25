"""Accessoires décoratifs (donnees/cosmetiques.json) : images, ancrages des 40 espèces, planches de contrôle.

Commandes (depuis la racine du dépôt) :
  python outils-art/accessoires.py generer [id...]   demande les images à ChatGPT -> art/sources/cosmetiques/<id>.png
  python outils-art/accessoires.py images            dessins vectoriels et couveuse redorée -> assets/cosmetiques/
                                                     (une image de art/sources/cosmetiques/ passe devant)
  python outils-art/accessoires.py ancrages          calcule tête et cou depuis les PNG, applique CORRECTIONS
  python outils-art/accessoires.py planche <dossier> [id...]  peint chaque accessoire sur les espèces, aux deux stades

Un ancrage est [x, y, largeur, angle] : x, y et largeur en parts de l'image carrée, angle en degrés.
Tête : milieu du bord bas du casque. Cou : milieu du col de l'écharpe.
Le calcul cherche les yeux (pupille sombre portant un reflet blanc) et en déduit l'échelle du visage. Une
espèce mal lue se corrige dans CORRECTIONS, après relecture de la planche, jamais dans le JSON.
"""
from __future__ import annotations

import json
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

import chaine

RACINE = chaine.RACINE
DONNEES = RACINE / "donnees" / "cosmetiques.json"
IMAGES = RACINE / "assets" / "cosmetiques"
SOURCES = RACINE / "art" / "sources" / "cosmetiques"
DESSINS = RACINE / "art" / "cosmetiques"
CHROME = Path(r"C:\Program Files\Google\Chrome\Application\chrome.exe")
COTE = 512

STYLE = (
    "Smooth clean 2D cartoon/anime illustration like a polished mobile game item, bold uniform dark plum outline "
    "(#2b2033), clean cel shading with one shadow tone and one glossy highlight per color, bright saturated cheerful "
    "colors, NOT pixel art, NOT a 3D render. Must stay readable when shrunk to 20 pixels. Single object centered, fully "
    "transparent background, no ground, no cast shadow, no text, no character."
)
DEMANDES = {
    "casque_chantier": ("casque", "1:1",
        "A tiny cute construction hard hat to be worn on a small mascot's head. Same drawing style as the reference helmet, "
        "but clearly another object: bright ORANGE safety helmet, smooth round dome with three raised ribs, one wide white "
        "reflective stripe, short brim pointing to the RIGHT, NO lamp, NO strap, NO buckle. Turned to the RIGHT, seen level "
        "from the side so the bottom edge is one gently curved line; the inside is NOT visible."),
    "echarpe_arc_en_ciel": ("casque", "1:1",
        "A chunky rainbow knitted scarf wrapped around an invisible small neck, seen from the front. Only the FRONT half of "
        "the loop: one thick horizontal band curving downward like a smile, about three times wider than tall, rounded ends; "
        "the back of the loop and the hole are NOT visible. On the LEFT part, a small knot with one short hanging tail with a "
        "fringe. Clean lengthwise stripes red, orange, yellow, green, blue, purple. The reference only gives the drawing "
        "style; do not draw a helmet."),
    "couveuse_doree": ("socle", "3:2",
        "Redraw this exact egg incubator pedestal as its GOLDEN edition. Keep exactly the same oval silhouette, viewing angle, "
        "proportions and framing. The rock base becomes polished gold with sculpted scallops, the rim a thick glossy gold ring "
        "with small red and blue gems, the grass top a plush cream and golden velvet cushion with tiny white daisies along the "
        "edge. The top stays flat and EMPTY: no egg. No sparkles outside the silhouette."),
}

# Relecture de la planche : espèce -> {"tete" ou "cou": [stade 1, stade 2]}, None garde le calcul.
CORRECTIONS: dict[str, dict[str, list]] = {
    "bouloche": {"tete": [[0.655, 0.548, 0.420, -2], [0.402, 0.398, 0.440, -2]],
        "cou": [[0.655, 0.780, 0.300, 0], [0.425, 0.605, 0.265, 0]]},
    "escarwagon": {"tete": [[0.700, 0.455, 0.340, -3], [0.765, 0.375, 0.370, -3]],
        "cou": [[0.720, 0.745, 0.270, 0], [0.765, 0.690, 0.260, 0]]},
    "capioche": {"tete": [[0.550, 0.508, 0.400, -8], [0.540, 0.330, 0.430, -8]],
        "cou": [[0.570, 0.770, 0.340, -3], [0.560, 0.600, 0.330, -3]]},
    "patatou": {"tete": [[0.545, 0.555, 0.420, 0], [0.395, 0.345, 0.430, 0]],
        "cou": [[0.565, 0.835, 0.330, -2], [0.415, 0.580, 0.320, 0]]},
    "ornisoc": {"tete": [[0.535, 0.450, 0.340, -4], [0.620, 0.255, 0.360, -4]],
        "cou": [[0.565, 0.760, 0.290, 0], [0.625, 0.510, 0.290, 0]]},
    "ratelou": {"tete": [[0.612, 0.425, 0.400, -3], [0.645, 0.345, 0.460, 0]],
        "cou": [[0.625, 0.768, 0.290, -2], [0.645, 0.720, 0.290, -2]]},
    "tricopaga": {"tete": [[0.575, 0.470, 0.400, -2], [0.615, 0.350, 0.440, -2]],
        "cou": [[0.590, 0.765, 0.280, 0], [0.605, 0.635, 0.340, -2]]},
    "bricolin": {"tete": [[0.590, 0.440, 0.440, -2], [0.665, 0.300, 0.460, 2]],
        "cou": [[0.590, 0.750, 0.300, -2], [0.625, 0.680, 0.360, -2]]},
    "baobo": {"tete": [[0.475, 0.430, 0.460, -2], [0.375, 0.430, 0.500, -2]],
        "cou": [[0.460, 0.830, 0.310, -2], [0.375, 0.805, 0.320, -2]]},
    "poelpe": {"tete": [[0.420, 0.480, 0.440, -3], [0.470, 0.360, 0.480, -2]],
        "cou": [[0.420, 0.800, 0.360, -2], [0.475, 0.750, 0.340, -2]]},
    "mirelou": {"tete": [None, [0.378, 0.253, 0.258, 0]],
        "cou": [[0.600, 0.618, 0.249, -5], [0.400, 0.538, 0.276, 8]]},
    "geobon": {"cou": [None, [0.556, 0.529, 0.222, 0]]},
    "boulot": {"tete": [None, [0.569, 0.218, 0.249, 5]],
        "cou": [None, [0.569, 0.462, 0.240, 0]]},
    "goutyl": {"cou": [[0.613, 0.818, 0.222, 3], [0.569, 0.556, 0.222, 0]]},
    "vrilli": {"tete": [[0.569, 0.476, 0.204, 8], None],
        "cou": [[0.489, 0.720, 0.213, 0], [0.480, 0.587, 0.213, -5]]},
    "cricuit": {"cou": [None, [0.604, 0.587, 0.249, 10]]},
    "raizo": {"cou": [[0.578, 0.867, 0.222, 0], [0.600, 0.800, 0.258, 0]]},
    "loutis": {"tete": [None, [0.436, 0.213, 0.373, 5]],
        "cou": [None, [0.467, 0.507, 0.320, -5]]},
    "heriz": {"cou": [[0.542, 0.600, 0.151, 0], [0.569, 0.409, 0.151, 0]]},
    "nacline": {"cou": [None, [0.533, 0.689, 0.240, 0]]},
    "craboc": {"tete": [[0.453, 0.396, 0.267, 5], [0.382, 0.307, 0.276, 0]],
        "cou": [[0.458, 0.751, 0.311, 0], [0.409, 0.609, 0.311, 0]]},
    "pelou": {"tete": [None, [0.444, 0.289, 0.382, 3]],
        "cou": [[0.511, 0.760, 0.258, 5], [0.378, 0.529, 0.267, 15]]},
    "macrou": {"tete": [[0.489, 0.378, 0.373, 5], [0.436, 0.262, 0.329, 5]],
        "cou": [[0.444, 0.653, 0.293, 12], [0.409, 0.529, 0.284, 10]]},
    "algumi": {"cou": [None, [0.578, 0.587, 0.213, 0]]},
    "tamisou": {"tete": [[0.609, 0.529, 0.267, 8], [0.733, 0.378, 0.249, 15]],
        "cou": [[0.556, 0.724, 0.204, 0], [0.711, 0.653, 0.213, -5]]},
    "mottine": {"cou": [None, [0.378, 0.484, 0.284, 0]]},
    "arroki": {"tete": [[0.600, 0.418, 0.284, 0], None],
        "cou": [[0.578, 0.658, 0.231, 10], [0.667, 0.676, 0.222, 5]]},
    "plumail": {"tete": [None, [0.533, 0.249, 0.391, 5]],
        "cou": [[0.587, 0.578, 0.187, 0], [0.622, 0.520, 0.222, -5]]},
    "volin": {"tete": [None, [0.600, 0.196, 0.240, 10]],
        "cou": [[0.644, 0.640, 0.276, -5], [0.631, 0.471, 0.231, 10]]},
    "lumite": {"tete": [None, [0.516, 0.302, 0.267, 0]],
        "cou": [None, [0.489, 0.609, 0.293, 0]]},
    "filili": {"cou": [None, [0.733, 0.764, 0.267, -5]]},
    "pistoupi": {"cou": [[0.622, 0.640, 0.213, 0], [0.533, 0.587, 0.204, 0]]},
    "edelune": {"cou": [[0.498, 0.711, 0.249, 0], [0.489, 0.609, 0.231, 0]]},
    "moussel": {"cou": [None, [0.453, 0.596, 0.267, 0]]},
}


def generer(ids: list[str]) -> int:
    SOURCES.mkdir(parents=True, exist_ok=True)
    code = 0
    for nom in ids or DEMANDES:
        reference, ratio, texte = DEMANDES[nom]
        r = subprocess.run(["node", str(chaine.SCRIPT_IMAGE), "--prompt", f"{texte} {STYLE}", "--fond", "transparent",
                            "--ratio", ratio, "--reference", str(RACINE / "assets" / "caravane" / f"{reference}.png"),
                            "--sortie", str(SOURCES / f"{nom}.png")])
        code = code or r.returncode
    return code


def rendre_svg(source: Path) -> Image.Image:
    """Chrome sans fenêtre dessine le SVG en 1024 px, réduit ensuite à 512 avec lissage."""
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as dossier:
        page, sortie = Path(dossier) / "page.html", Path(dossier) / "rendu.png"
        page.write_text("<style>*{margin:0}svg{display:block;width:1024px;height:1024px}</style>"
                        + source.read_text("utf-8"), "utf-8")
        subprocess.run([str(CHROME), "--headless", "--disable-gpu", "--hide-scrollbars", f"--user-data-dir={dossier}/profil",
                        "--default-background-color=00000000", "--window-size=1024,1024",
                        f"--screenshot={sortie}", page.as_uri()], check=True, capture_output=True, timeout=60)
        with Image.open(sortie) as image:
            return image.convert("RGBA").resize((COTE, COTE), Image.LANCZOS)


def degrade(t: np.ndarray, tons: list[tuple[float, str]]) -> np.ndarray:
    teintes = np.array([[int(c[i:i + 2], 16) for i in (0, 2, 4)] for _, c in tons], float)
    return np.stack([np.interp(t, [p for p, _ in tons], teintes[:, i]) for i in range(3)], -1)


def dorer(image: Image.Image) -> Image.Image:
    """La couveuse actuelle en or : la roche et la mousse prennent un dégradé doré, l'herbe devient un coussin crème.
    Le contour, les fleurs et les cristaux gardent leur couleur, la silhouette ne change pas."""
    rgba = np.asarray(image.convert("RGBA")).astype(float)
    h, s, _ = chaine.rgb_vers_hsv(rgba[..., :3])
    haut, large = h.shape
    y, x = np.mgrid[0:haut, 0:large]
    # Le plateau est une ellipse : au-dedans l'herbe, au-dehors la roche.
    plateau = np.hypot((x - large * 0.5) / (large * 0.485), (y - haut * 0.40) / (haut * 0.36))
    dedans = chaine.rampe(plateau, 1.02, 0.96)
    lum = rgba[..., :3] @ np.array([0.299, 0.587, 0.114]) / 255.0
    vert = ndimage.gaussian_filter(((h > 55) & (h < 170) & (s > 0.25)).astype(float), 0.8)
    bleu = ((h > 185) & (h < 290) & (s > 0.18)).astype(float)
    coussin = degrade(lum, [(0.0, "5a2c14"), (0.25, "b86a1c"), (0.5, "f3bb45"), (0.72, "ffe596"), (1.0, "fffbe6")])
    metal = degrade(lum, [(0.0, "3a1d22"), (0.16, "8a4a16"), (0.34, "e08f1c"), (0.52, "ffcf3f"), (0.72, "fff09a"),
                          (1.0, "fffdf0")])
    poids_coussin, poids_metal = (dedans * vert)[..., None], ((1 - dedans) * (1 - bleu))[..., None]
    rgb = rgba[..., :3] * (1 - poids_coussin) + coussin * poids_coussin
    rgb = rgb * (1 - poids_metal) + metal * poids_metal
    return Image.fromarray(np.dstack([np.clip(rgb, 0, 255), rgba[..., 3]]).astype(np.uint8), "RGBA")


def au_ras(image: Image.Image, marge: int = 0) -> Image.Image:
    g, h, d, b = image.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox()
    return image.crop((g - marge, h - marge, d + marge, b + marge))


def images() -> int:
    IMAGES.mkdir(parents=True, exist_ok=True)
    for nom in ("casque_chantier", "echarpe_arc_en_ciel"):
        source, cible = SOURCES / f"{nom}.png", IMAGES / f"{nom}.png"
        if source.exists():
            chaine.nettoyer_equipement(source, cible)
            image = Image.open(cible).convert("RGBA")
        else:
            image = rendre_svg(DESSINS / f"{nom}.svg")
        # Presque au ras du dessin : l'ancrage donne la largeur visible. Sans ce filet vide, le bord se lisse mal en jeu.
        au_ras(image, 6).save(cible)
    socle = Image.open(RACINE / "assets" / "caravane" / "socle.png").convert("RGBA")
    source = SOURCES / "couveuse_doree.png"
    doree = au_ras(Image.open(source).convert("RGBA")).resize(socle.size, Image.LANCZOS) if source.exists() else dorer(socle)
    doree.save(IMAGES / "couveuse_doree.png")
    return 0


def yeux(rgba: np.ndarray) -> list[tuple[float, float, float]]:
    """Les deux pupilles [(x, y, rayon)] : taches sombres et rondes qui entourent un reflet blanc."""
    clair = rgba[..., :3].max(-1).astype(float) / 255
    sombre = (rgba[..., 3] > 200) & (clair < 0.36)
    taches, _ = ndimage.label(ndimage.binary_opening(sombre, iterations=4))
    trouves = []
    for i, zone in enumerate(ndimage.find_objects(taches), 1):
        h, l = zone[0].stop - zone[0].start, zone[1].stop - zone[1].start
        if not (14 <= h <= 110 and 10 <= l <= 100 and 0.6 < h / l < 2.6):
            continue
        aire, reflet = (taches[zone] == i).mean(), (clair[zone] > 0.9).mean()
        if aire > 0.4 and reflet > 0.02:
            trouves.append((aire * h * l * (1 + 4 * reflet), (zone[1].start + zone[1].stop) / 2,
                            (zone[0].start + zone[0].stop) / 2, h / 2))
    trouves.sort(reverse=True)
    for i, a in enumerate(trouves):
        for b in trouves[i + 1:]:
            if abs(a[2] - b[2]) < 45 and 25 < abs(a[1] - b[1]) < 190 and 0.4 < a[3] / b[3] < 2.5:
                return sorted([a[1:], b[1:]])
    return [trouves[0][1:]] if trouves else []


def calculer(rgba: np.ndarray) -> tuple[dict[str, list[float]], bool]:
    """Les deux ancrages déduits du visage, et vrai si les deux yeux ont été trouvés."""
    oeil = yeux(rgba)
    ys, xs = np.nonzero(rgba[..., 3] > 60)
    if len(oeil) == 2:
        x, y = (oeil[0][0] + oeil[1][0]) / 2, (oeil[0][1] + oeil[1][1]) / 2
        ecart = max(60.0, oeil[1][0] - oeil[0][0])
        pente = np.degrees(np.arctan2(oeil[1][1] - oeil[0][1], oeil[1][0] - oeil[0][0]))
    else:
        x, y = (oeil[0][0] - 25, oeil[0][1]) if oeil else (xs.mean(), ys.min() + 0.3 * np.ptp(ys))
        ecart, pente = 85.0, 0.0
    angle = float(np.clip(pente, -12, 12))
    bruts = {"tete": [x - 0.10 * ecart, y - 0.62 * ecart, 1.75 * ecart, angle],
             "cou": [x - 0.15 * ecart, y + 1.28 * ecart, 1.7 * ecart, angle]}
    return {place: [round(float(a) / COTE, 3) for a in v[:3]] + [round(v[3])] for place, v in bruts.items()}, len(oeil) == 2


def ancrages() -> int:
    donnees = json.loads(DONNEES.read_text("utf-8"))
    resultat = {}
    for espece in chaine.lire_especes()["especes"]:
        nom = espece["id"]
        fiche: dict[str, list] = {"tete": [], "cou": []}
        for rang in (0, 1):
            with Image.open(chaine.vers_fichier(RACINE, espece["images"][f"stade{rang + 1}"])) as image:
                calcul, sur = calculer(np.asarray(image.convert("RGBA")))
            for place in fiche:
                repris = CORRECTIONS.get(nom, {}).get(place, [None, None])[rang]
                fiche[place].append(repris or calcul[place])
                if not sur and not repris:
                    print(f"À relire : {nom} stade {rang + 1}, {place}")
        resultat[nom] = fiche
    donnees.pop("ancrages", None)
    # Une espèce par ligne : une correction se relit d'un coup d'œil.
    lignes = ",\n".join(f'    "{n}": {json.dumps(f)}' for n, f in resultat.items())
    tete = json.dumps(donnees, ensure_ascii=False, indent=2)
    DONNEES.write_text(tete[:-2] + ',\n  "ancrages": {\n' + lignes + "\n  }\n}\n", "utf-8", newline="\n")
    return 0


def poser(fond: Image.Image, accessoire: Image.Image, place: str, ancrage: list[float], cote: int,
          coin: tuple[int, int]) -> None:
    """Le même calcul que scripts/jeu/cosmetiques.gd (dessiner)."""
    x, y, largeur, angle = ancrage
    l = max(1, round(largeur * cote))
    h = max(1, round(l * accessoire.height / accessoire.width))
    haut = h if place == "tete" else round(h * PART_COL)
    toile = Image.new("RGBA", (4 * l, 4 * l))
    toile.alpha_composite(accessoire.resize((l, h), Image.LANCZOS), (2 * l - l // 2, 2 * l - haut))
    toile = toile.rotate(-angle, Image.BICUBIC)
    fond.paste(toile, (round(coin[0] + x * cote) - 2 * l, round(coin[1] + y * cote) - 2 * l), toile)


# Le milieu du col de l'écharpe, en part de la hauteur de son image (le pan pend dessous).
PART_COL = 0.34


def planche(dossier: Path, cote: int = 225, choix: list[str] | None = None) -> int:
    donnees = json.loads(DONNEES.read_text("utf-8"))
    dossier.mkdir(parents=True, exist_ok=True)
    noms = [e["id"] for e in chaine.lire_especes()["especes"] if not choix or e["id"] in choix]
    colonnes = min(8 if cote < 300 else 4, len(noms))
    for accessoire, objet in donnees["objets"].items():
        if objet["place"] == "couveuse":
            continue
        image = Image.open(IMAGES / f"{accessoire}.png").convert("RGBA")
        for rang in (0, 1):
            feuille = Image.new("RGB", (colonnes * (cote + 5), -(-len(noms) // colonnes) * (cote + 20)), (0x5A, 0x78, 0x5A))
            dessin = ImageDraw.Draw(feuille)
            for i, nom in enumerate(noms):
                coin = (i % colonnes * (cote + 5), i // colonnes * (cote + 20) + 18)
                corps = Image.open(chaine.vers_fichier(RACINE, chaine.chemin_res(nom, f"stade{rang + 1}"))).convert("RGBA")
                corps = corps.resize((cote, cote), Image.LANCZOS)
                feuille.paste(corps, coin, corps)
                poser(feuille, image, objet["place"], donnees["ancrages"][nom][objet["place"]][rang], cote, coin)
                dessin.text((coin[0] + 2, coin[1] - 16), nom, fill="white")
            feuille.save(dossier / f"{accessoire}-stade{rang + 1}.png")
    return 0


def principal(argv: list[str]) -> int:
    if argv[:1] == ["generer"]:
        return generer(argv[1:])
    if argv == ["images"]:
        return images()
    if argv == ["ancrages"]:
        return ancrages()
    if len(argv) >= 2 and argv[0] == "planche":
        return planche(Path(argv[1]), 225 if len(argv) == 2 else 440, argv[2:])
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(principal(sys.argv[1:]))
