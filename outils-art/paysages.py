"""Paysages de la page Aventure : art/sources/cartoon/paysages/<lieu>.svg -> assets/paysages/.

Commandes (depuis la racine du dépôt) :
  python outils-art/paysages.py rendre [lieu...]     <lieu>-ciel.png (groupe id="ciel") et <lieu>.png (le reste, ciel
                                                     transparent : les nuages du jeu passent entre les deux) ;
                                                     « nuage » donne nuage.png ;
                                                     « pre » donne assets/caravane/verger.png, d'une seule pièce
  python outils-art/paysages.py planche <fichier>    les dix lieux côte à côte, pour les relire

Les formes communes (arbre, nuage, rocher, ruche...) sont dans _commun.svg : chaque lieu les pose avec <use>.
"""
from __future__ import annotations

import re
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw

import accessoires

RACINE = accessoires.RACINE
SOURCES = RACINE / "art" / "sources" / "cartoon" / "paysages"
IMAGES = RACINE / "assets" / "paysages"
PRE = RACINE / "assets" / "caravane" / "verger.png"
CIEL = re.compile(r'<g id="ciel">.*?</g><!-- /ciel -->', re.S)
LIEUX = ["mine_miel", "forge_lucioles", "baie_brioches", "pres_mochi", "caverne_sucre", "vergers_suspendus",
         "marmite_nuages", "moulin_rouages", "volcan_fondue", "pic_etoiles"]


def assembler(texte: str, commun: str) -> str:
    """Les formes communes entrent juste après la balise <svg>."""
    formes = re.search(r"<defs>.*</defs>", commun, re.S)
    return re.sub(r"(<svg[^>]*>)", lambda m: m[1] + formes[0], texte, count=1)


def separer(texte: str) -> tuple[str, str]:
    """(ciel seul, tout sauf le ciel) d'un même dessin."""
    ciel = CIEL.search(texte)
    if ciel is None:
        raise ValueError('groupe <g id="ciel">…</g><!-- /ciel --> absent')
    entete = re.match(r"\s*<svg[^>]*>", texte)[0]
    defs = "".join(re.findall(r"<defs>.*?</defs>", texte, re.S))
    return entete + defs + ciel[0] + "</svg>", CIEL.sub("", texte)


def _image(texte: str) -> Image.Image:
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as dossier:
        source = Path(dossier) / "dessin.svg"
        source.write_text(texte, "utf-8", newline="")
        return accessoires.rendre_svg(source, accessoires.taille_svg(source))


def rendre(lieux: list[str]) -> int:
    commun = (SOURCES / "_commun.svg").read_text("utf-8")
    IMAGES.mkdir(parents=True, exist_ok=True)
    for lieu in lieux or [*LIEUX, "nuage", "pre"]:
        texte = assembler((SOURCES / f"{lieu}.svg").read_text("utf-8"), commun)
        if lieu == "pre":
            _image(texte).convert("RGB").save(PRE, optimize=True)
            continue
        if lieu == "nuage":
            _image(texte).save(IMAGES / "nuage.png", optimize=True)
            continue
        ciel, decor = separer(texte)
        _image(ciel).convert("RGB").save(IMAGES / f"{lieu}-ciel.png", optimize=True)
        _image(decor).save(IMAGES / f"{lieu}.png", optimize=True)
    return 0


def planche(sortie: Path) -> int:
    large, haut = 800, 401
    feuille = Image.new("RGB", (2 * large + 12, 5 * (haut + 26)), "white")
    stylo = ImageDraw.Draw(feuille)
    for i, lieu in enumerate(LIEUX):
        image = Image.open(IMAGES / f"{lieu}-ciel.png").convert("RGBA")
        image.alpha_composite(Image.open(IMAGES / f"{lieu}.png").convert("RGBA"))
        coin = (i % 2 * (large + 12), i // 2 * (haut + 26) + 22)
        feuille.paste(image.convert("RGB").resize((large, haut), Image.LANCZOS), coin)
        stylo.text((coin[0] + 4, coin[1] - 16), f"{i + 1:02d} {lieu}", fill="black")
    feuille.save(sortie)
    return 0


def principal(argv: list[str]) -> int:
    if argv[:1] == ["rendre"]:
        return rendre(argv[1:])
    if len(argv) == 2 and argv[0] == "planche":
        return planche(Path(argv[1]))
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(principal(sys.argv[1:]))
