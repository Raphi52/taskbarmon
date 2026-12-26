"""Rendu des Mons dessinés à la main en SVG (art/sources/cartoon/<espèce>/stade1.svg et stade2.svg).

Appelé par « python outils-art/chaine.py cartoon [id...] ». Chaque SVG donne quatre PNG 512 × 512 RGBA : le Mon et ses
trois rares, cadrés comme les autres par chaine.cadrer (marge 8 px, pieds sur la ligne de base, stade 1 à 80 %).

Les couleurs du corps sont des variables CSS du SVG ; une rare les remplace, et rien d'autre ne change :
  <style>
    svg    { --corps: #e8622c; --ombre: #c2451f; --reflet: #ff9a5e }
    svg.v1 { --corps: … }  svg.v2 { … }  svg.v3 { … }
  </style>
  <path fill="var(--corps)" …/>
Un chapeau trop large pour tenir sous le casque décoratif est dans <g id="coiffe"> : quatre PNG de plus, « -nu », le
montrent sans lui, au même cadrage. Le jeu les prend quand un accessoire couvre la tête.
Les noms des teintes restent ceux de donnees/especes.json.
"""
from __future__ import annotations

import os
import re
import subprocess
import tempfile
from itertools import zip_longest
from pathlib import Path

import numpy as np
from PIL import Image

import chaine

CHROME = Path(os.environ.get("CHROME", r"C:\Program Files\Google\Chrome\Application\chrome.exe"))
RENDU = 1024  # côté du rendu de Chrome, avant la réduction lissée de chaine.cadrer
SUFFIXES = ("", "-v1", "-v2", "-v3")
COIFFE = '<g id="coiffe">'


def dossier_sources(racine: Path) -> Path:
    return racine / "art" / "sources" / "cartoon"


def rendre(svg: str) -> list[np.ndarray]:
    """Le SVG et ses trois rares (classes v1 à v3 sur la balise svg), en RGBA RENDU × RENDU."""
    manquantes = [v for v in ("v1", "v2", "v3") if not re.search(rf"svg\.{v}\s*\{{", svg)]
    if manquantes:
        raise ValueError(f"couleurs de rare absentes du SVG : {', '.join(manquantes)}")
    debut = svg.index("<svg")
    dessins = [svg[debut:].replace("<svg", f'<svg class="{v}"', 1) for v in ("v0", "v1", "v2", "v3")]
    page_html = ("<!doctype html><meta charset=utf-8><style>*{margin:0}body{display:flex;width:%dpx}"
                 "body>svg{flex:none;width:%dpx;height:%dpx}</style>" % (4 * RENDU, RENDU, RENDU)) + "".join(dessins)
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as dossier:
        page, sortie = Path(dossier) / "page.html", Path(dossier) / "rendu.png"
        page.write_text(page_html, "utf-8")
        subprocess.run([str(CHROME), "--headless", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
                        f"--user-data-dir={dossier}/profil", "--default-background-color=00000000",
                        f"--window-size={4 * RENDU},{RENDU}", f"--screenshot={sortie}", page.as_uri()],
                       check=True, capture_output=True, timeout=120)
        with Image.open(sortie) as image:
            bande = np.asarray(image.convert("RGBA"))
    return [bande[:RENDU, i * RENDU:(i + 1) * RENDU].copy() for i in range(4)]


def sans_coiffe(svg: str) -> str:
    return svg.replace(COIFFE, '<g id="coiffe" display="none">')


def rendre_espece(espece: str, racine: Path) -> None:
    for stade in (1, 2):
        source = dossier_sources(racine) / espece / f"stade{stade}.svg"
        svg = source.read_text("utf-8")
        images = rendre(svg)
        nus = rendre(sans_coiffe(svg)) if COIFFE in svg else []
        for suffixe, image, nu in zip_longest(SUFFIXES, images, nus):
            bord = np.concatenate([image[0, :, 3], image[-1, :, 3], image[:, 0, 3], image[:, -1, 3]])
            if bord.any():
                raise ValueError(f"{source.name} : le dessin touche le bord du SVG, il serait coupé")
            cible = chaine.vers_fichier(racine, chaine.chemin_res(espece, f"stade{stade}{suffixe}"))
            cible.parent.mkdir(parents=True, exist_ok=True)
            Image.fromarray(chaine.cadrer(image, stade), "RGBA").save(cible)
            if nu is not None:
                Image.fromarray(chaine.cadrer(nu, stade, repere=image), "RGBA").save(cible.with_name(f"{cible.stem}-nu.png"))


def cartoon(ids: list[str], racine: Path = chaine.RACINE) -> int:
    """Rend les espèces demandées, ou toutes celles qui ont une source SVG. 0 = toutes rendues."""
    sources = dossier_sources(racine)
    connues = {e["id"] for e in chaine.lire_especes(racine)["especes"]}
    # Le dossier peut aussi garder des objets et des paysages : seules les espèces se rendent ici.
    noms = ids or sorted(d.name for d in sources.iterdir() if d.name in connues)
    echecs = 0
    for nom in noms:
        try:
            if nom not in connues:
                raise ValueError("espèce inconnue")
            rendre_espece(nom, racine)
            print(f"{nom}: ok")
        except (OSError, ValueError, subprocess.SubprocessError) as erreur:
            echecs += 1
            print(f"{nom}: échec — {erreur}")
    return 1 if echecs else 0
