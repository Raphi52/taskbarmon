"""Petits objets du jeu en 3D cartoon : équipements, ressources, essences, œufs, accessoires et couveuses.

Commandes, depuis la racine du dépôt (demandes : art/sources/objets/demandes.json, plusieurs objets par planche) :
  python outils-art/objets.py generer [planche...] [--refaire]  demande à ChatGPT les planches absentes, 2 à la fois
                                                               -> art/sources/objets/<planche>.png
  python outils-art/objets.py decouper [planche...]            découpe, contrôle, cadre -> images du jeu
  python outils-art/objets.py planche <image> [planche...]     les objets à 128 et 48 px, pour les relire
  python outils-art/objets.py verifier                         une image par objet demandé, aucune en trop (0 = bon)

Une planche dont un objet touche le bord, manque, ou n'a pas de trait noir est refusée. Code 6 : limite de ChatGPT, relancer
reprend. Après « decouper » : Godot --headless --path . --import, puis accessoires.py planche pour les accessoires.
"""
from __future__ import annotations

import json
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

import chaine

RACINE = chaine.RACINE
SOURCES = RACINE / "art" / "sources" / "objets"
DEMANDES = SOURCES / "demandes.json"
OBJETS = RACINE / "assets" / "objets"
COTE, MARGE = 256, 6  # vu à 116 px au plus : net jusqu'à 200 % d'agrandissement de Windows, quatre fois moins lourd que 512
ACCESSOIRES = RACINE / "assets" / "cosmetiques"
FILET = 6  # vide autour d'un accessoire : son ancrage donne sa largeur visible, un bord sans filet se lisse mal
LARGEUR_ACCESSOIRE = 500
COUVEUSE = (610, 290)  # cotes des deux couveuses, posées telles quelles par la bande et le Village
ESPACES = "Items are far apart, with wide empty gaps between them and around the sheet: no item touches another one or the edge."


def lire() -> dict:
    return json.loads(DEMANDES.read_text("utf-8"))


def planches(noms: list[str]) -> list[dict]:
    toutes = lire()["planches"]
    inconnues = set(noms) - {p["nom"] for p in toutes}
    if inconnues:
        raise ValueError("planche inconnue : " + ", ".join(sorted(inconnues)))
    return [p for p in toutes if not noms or p["nom"] in noms]


def texte(planche: dict, rendu: str) -> str:
    rangees, colonnes = planche["grille"]
    nombre = len(planche["objets"])
    if nombre != rangees * colonnes:
        raise ValueError(f"{planche['nom']} : {nombre} objets pour {rangees} x {colonnes} places")
    liste = "\n".join(f"{i}. {d}." for i, d in enumerate(planche["objets"].values(), 1))
    grille = (f"One sheet of exactly {nombre} separate items, {rangees} row(s) of {colonnes}, in this reading order (left to "
              f"right, top to bottom). {ESPACES}") if nombre > 1 else "Exactly ONE item, centred, with a wide empty margin."
    return f"{planche['consigne']}\n{grille}\n{liste}\n\n{rendu}"


def generer(noms: list[str], refaire: bool) -> int:
    donnees = lire()
    SOURCES.mkdir(parents=True, exist_ok=True)
    limite = []

    def demander(p: dict) -> int:
        cible = SOURCES / f"{p['nom']}.png"
        if cible.exists() and not refaire:
            return 0
        if limite:
            return chaine.LIMITE_CHATGPT
        # Écrite à part puis mise en place : un refus ne perd jamais la planche d'avant.
        neuve = cible.with_suffix(".neuve.png")
        code = chaine.demander_image(p["nom"], texte(p, donnees["rendu"]), neuve, p.get("ratio", "1:1"),
                                     RACINE / donnees["reference"])
        if code == 0:
            neuve.replace(cible)
        elif code == chaine.LIMITE_CHATGPT:
            limite.append(code)
        return code

    with ThreadPoolExecutor(chaine.ENSEMBLE) as fils:
        return max(fils.map(demander, planches(noms)), default=0)


def bord_clair(rgba: np.ndarray) -> float:
    """Part du contour sans trait noir."""
    plein = rgba[..., 3] >= 128
    ys, xs = np.nonzero(plein & (ndimage.distance_transform_edt(np.pad(plein, 1))[1:-1, 1:-1] <= 3))
    return float((rgba[ys, xs, :3].astype(int) @ [299, 587, 114] // 1000 > chaine.ENCRE).mean())


def cible(nom: str) -> Path:
    if nom == "socle" or nom == "oeuf":
        return RACINE / "assets" / "caravane" / f"{nom}.png"
    if nom in ("casque_chantier", "echarpe_arc_en_ciel", "couveuse_doree"):
        return ACCESSOIRES / f"{nom}.png"
    return OBJETS / f"{nom}.png"


def reduire(dessin: Image.Image, taille: tuple[int, int]) -> Image.Image:
    return dessin.resize(taille, Image.LANCZOS)


def cadrer(nom: str, rgba: np.ndarray) -> Image.Image:
    haut, bas, gauche, droite = chaine.boite(rgba[..., 3] >= chaine.SEUIL_ALPHA)
    dessin = Image.fromarray(rgba[haut:bas, gauche:droite].copy(), "RGBA")
    if nom in ("casque_chantier", "echarpe_arc_en_ciel"):
        taille = (LARGEUR_ACCESSOIRE, round(LARGEUR_ACCESSOIRE * dessin.height / dessin.width))
        cadre = (taille[0] + 2 * FILET, taille[1] + 2 * FILET)
    elif nom in ("socle", "couveuse_doree"):
        # Mêmes cotes pour les deux éditions, pieds sur la même ligne : dorer la couveuse ne la fait pas bouger.
        cadre = COUVEUSE
        echelle = min((cadre[0] - 8) / dessin.width, (cadre[1] - 4) / dessin.height)
        taille = (round(dessin.width * echelle), round(dessin.height * echelle))
    else:
        return Image.fromarray(chaine.cadrer_icone(rgba, COTE, MARGE), "RGBA")
    toile = Image.new("RGBA", cadre)
    y = cadre[1] - 2 - taille[1] if cadre == COUVEUSE else FILET
    toile.paste(reduire(dessin, taille), ((cadre[0] - taille[0]) // 2, y))
    return toile


def decouper(noms: list[str]) -> int:
    code = 0
    for p in planches(noms):
        try:
            rgba, _ = chaine.detourer_source(SOURCES / f"{p['nom']}.png")
            rgba = chaine.adoucir_bord(rgba)
            parts = chaine.decouper_icones(rgba, rgba[..., 3] >= 128, len(p["objets"]))
            for nom, part in zip(p["objets"], parts):
                clair = bord_clair(part)
                if clair > chaine.BORD_CLAIR:
                    raise ValueError(f"{nom} sans trait noir sur {clair:.0%} du contour")
            for nom, part in zip(p["objets"], parts):
                fichier = cible(nom)
                fichier.parent.mkdir(parents=True, exist_ok=True)
                cadrer(nom, part).save(fichier, optimize=True)
            print(f"{p['nom']}: {len(parts)} objets")
        except (OSError, ValueError) as motif:
            print(f"{p['nom']}: refusée — {motif}")
            code = 1
    return code


def planche(sortie: Path, noms: list[str]) -> int:
    """Une ligne par planche ; chaque objet à 128 px, puis à 48 px sur une case sombre et une claire."""
    choix = planches(noms)
    large, haut = 206, 152
    colonnes = max(len(p["objets"]) for p in choix)
    feuille = Image.new("RGB", (colonnes * large, len(choix) * haut), "#8fa3c8")
    dessin = ImageDraw.Draw(feuille)
    police = chaine.police_planche(13)
    for j, p in enumerate(choix):
        for i, nom in enumerate(p["objets"]):
            x, y = i * large, j * haut
            image = Image.open(cible(nom)).convert("RGBA")
            for cote, coin, fond in ((128, (x + 6, y + 20), None), (48, (x + 146, y + 28), "#2b2238"), (48, (x + 146, y + 90), "#ffffff")):
                petite = image.copy()
                petite.thumbnail((cote, cote), Image.LANCZOS)
                if fond:
                    dessin.rounded_rectangle((coin[0] - 3, coin[1] - 3, coin[0] + 50, coin[1] + 50), 8, fill=fond)
                feuille.paste(petite, (coin[0] + (cote - petite.width) // 2, coin[1] + (cote - petite.height) // 2), petite)
            dessin.text((x + 6, y + 2), nom, fill="#10101a", font=police)
    sortie.parent.mkdir(parents=True, exist_ok=True)
    feuille.save(sortie)
    return 0


def verifier() -> list[str]:
    attendus = {cible(nom) for p in planches([]) for nom in p["objets"]}
    defauts = [f"absente : {f.relative_to(RACINE)}" for f in sorted(attendus) if not f.exists()]
    for dossier in (OBJETS, ACCESSOIRES):
        defauts += [f"orpheline : {f.relative_to(RACINE)}" for f in sorted(dossier.glob("*.png")) if f not in attendus]
    return defauts


def principal(argv: list[str]) -> int:
    noms = [a for a in argv[1:] if a != "--refaire"]
    if argv[:1] == ["generer"]:
        return generer(noms, "--refaire" in argv)
    if argv[:1] == ["decouper"]:
        return decouper(noms)
    if argv[:1] == ["planche"] and len(argv) > 1:
        return planche(Path(argv[1]), argv[2:])
    if argv == ["verifier"]:
        defauts = verifier()
        print("\n".join(defauts) or "objets : tout est en place")
        return int(bool(defauts))
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(principal(sys.argv[1:]))
