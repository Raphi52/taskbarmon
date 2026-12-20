"""Chaîne d'images des créatures (dessin lisse, 512 px) : demande à ChatGPT, nettoyage, variantes rares, planche.

Commandes (depuis la racine du dépôt) :
  python outils-art/chaine.py generer [id...]    demande l'image de chaque espèce à ChatGPT -> art/sources/<id>.png
  python outils-art/chaine.py nettoyer [id...]   art/sources/<id>.png -> assets/creatures/<id>/*.png (512² RGBA),
                                                 chemins et teintes dans donnees/especes.json
  python outils-art/chaine.py variantes [id...]  trois rares depuis chaque stade1.png, sans réécrire les originaux
  python outils-art/chaine.py planche            écrit art/planche.png (toutes les créatures et leurs variantes)
  python outils-art/chaine.py verifier           contrôle especes.json, ses images et art/ressemblance.md (0 = bon)

Icônes des compétences (donnees/competences.json, 5 par espèce) :
  python outils-art/chaine.py generer-icones [clé...]       planche de chaque espèce (ou icône seule <id>) demandée à
                                                           ChatGPT -> art/sources/competences/<clé>.png
  python outils-art/chaine.py nettoyer-icones [espèce|id...] découpe, détoure, cadre -> assets/competences/<id>.png 128²
  python outils-art/chaine.py planche-icones <png> [espèce...] les icônes à 128 et 40 px, pour les relire
  python outils-art/chaine.py verifier-icones               une icône par id, 128² RGBA, fond transparent, même
                                                           cadrage, disque rond sous chaque passif (0 = bon)

Une image source montre DEUX créatures de la même espèce : à gauche le stade 1, à droite le stade 2 (texte commun de
art/fiche-de-style.md). Zéro pixel art : les couleurs et les bords lissés du dessin sont gardés ; le script ne fait que
détourer, cadrer à 512 × 512 et changer la teinte du corps pour les variantes rares. La génération passe par ChatGPT
(scripts/image-chatgpt.mjs d'Autowin) ; jamais par generer-image.mjs, payant.
"""
from __future__ import annotations

import hashlib
import json
import os
import re
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

RACINE = Path(__file__).resolve().parent.parent
SCRIPT_IMAGE = Path(os.environ.get("IMAGE_CHATGPT", r"D:\AutoWinOS\scripts\image-chatgpt.mjs"))
NOMS_INTERDITS = re.compile(r"pok[eé]mon|pok[eé][ -]?balls?|palworld|digimon|pikachu|\bpals?\b", re.IGNORECASE)
METIERS = ["mine", "ferme", "atelier", "cuisine"]

# --- Cadrage (art/fiche-de-style.md, « Rendu final ») -------------------------------------------------------------
TAILLE = 512  # côté de chaque image de créature
MARGE = 8  # vide tout autour ; les pieds se posent sur la ligne TAILLE - MARGE
ECHELLE_STADE = {1: 0.8, 2: 1.0}  # part de la case occupée : le stade 2 paraît plus grand
SEUIL_ALPHA = 8  # sous ce seuil, un voile de transparence venu de l'outil d'image compte comme vide

# --- Variantes rares (art/fiche-de-style.md, « Variantes rares ») -------------------------------------------------
SOMBRE = (0.22, 0.38)  # clarté (V) : en dessous du 1er seuil, contour et pupilles ; au-dessus du 2e, couleurs
PALE_S, PALE_V = 0.18, 0.70  # saturation basse et clarté haute : un corps blanc ou gris clair
TEINTE_PROCHE = (20.0, 40.0)  # écart de teinte (°) au corps : changé en plein, puis de moins en moins, puis plus du tout
OR, PLATINE, BRUN_CONTOUR = 45.0, 210.0, 28.0
DORE = (30.0, 60.0)  # un corps déjà dans ces teintes fait une brillante platine plutôt qu'or
ECLAT = (0.72, 0.78)  # saturation et clarté moyennes du corps d'une rare peinte : en dessous, elle paraît terne
TEINTES_PALE = {1: 205.0, 2: 335.0}  # un corps blanc est teinté bleu puis rose
ECART_MINIMAL = 1.0  # écart moyen (0-255) en dessous duquel deux images comptent comme identiques
PLAGES_TEINTE = [(15, "rouge"), (40, "orange"), (65, "jaune"), (160, "vert"), (200, "turquoise"), (250, "bleu"),
                 (290, "violet"), (345, "rose"), (360, "rouge")]


# --- Couleurs ---------------------------------------------------------------------------------------------------
def rgb_vers_hsv(rgb: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """rgb flottant 0-1 (..., 3) -> teinte en degrés [0, 360), saturation et clarté 0-1."""
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    maxi, mini = rgb.max(-1), rgb.min(-1)
    delta = maxi - mini
    sur = np.where(delta > 1e-6, delta, 1.0)
    h = np.where(maxi == r, ((g - b) / sur) % 6, np.where(maxi == g, (b - r) / sur + 2, (r - g) / sur + 4))
    h = np.where(delta > 1e-6, h * 60.0, 0.0) % 360
    s = np.where(maxi > 1e-6, delta / np.where(maxi > 1e-6, maxi, 1.0), 0.0)
    return h, s, maxi


def hsv_vers_rgb(h: np.ndarray, s: np.ndarray, v: np.ndarray) -> np.ndarray:
    h6 = (np.asarray(h) % 360) / 60.0
    c = v * s
    x = c * (1 - np.abs(h6 % 2 - 1))
    zero = np.zeros_like(c)
    i = np.floor(h6).astype(int) % 6
    r = np.choose(i, [c, x, zero, zero, x, c])
    g = np.choose(i, [x, c, c, x, zero, zero])
    b = np.choose(i, [zero, zero, x, c, c, x])
    m = v - c
    return np.stack([r + m, g + m, b + m], -1)


def ecart(h: np.ndarray, reference: float) -> np.ndarray:
    """Écart signé de teinte (°), dans [-180, 180)."""
    return (h - reference + 180) % 360 - 180


def rampe(x: np.ndarray, debut: float, fin: float) -> np.ndarray:
    """0 avant `debut`, 1 après `fin`, lissé entre les deux."""
    t = np.clip((x - debut) / (fin - debut), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def nom_teinte(h: float) -> str:
    h = h % 360
    return next(nom for borne, nom in PLAGES_TEINTE if h < borne)


# --- Détourage et découpe -------------------------------------------------------------------------------------
def detourer(image: Image.Image, tolerance: float = 40.0, poussieres: float = 0.005) -> tuple[np.ndarray, np.ndarray]:
    """(rgba, masque) : la transparence de l'image si elle en a (bords lissés gardés), sinon le fond touché par les
    bords (uni ou damier) retiré ; les taches de moins de `poussieres` de la surface dessinée tombent. `masque` = la
    partie franchement opaque."""
    rgba = np.asarray(image.convert("RGBA")).copy()
    rgb, alpha = rgba[..., :3], rgba[..., 3]
    if (alpha < 128).mean() > 0.02:
        masque = sans_poussieres(alpha >= 128, poussieres)
        # Le bord lissé est juste à l'extérieur du masque : il reste s'il touche une partie gardée.
        proche = ndimage.binary_dilation(masque, np.ones((3, 3), bool), iterations=3)
        rgba[..., 3] = np.where(proche & (alpha >= SEUIL_ALPHA), alpha, 0)
        return rgba, masque
    bord = np.concatenate([rgb[0], rgb[-1], rgb[:, 0], rgb[:, -1]]).astype(np.int32)
    cles, comptes = np.unique(bord // 8, axis=0, return_counts=True)
    fonds = [bord[(bord // 8 == c).all(1)].mean(0) for c, n in zip(cles, comptes) if n >= 0.1 * len(bord)]
    if not fonds:
        raise ValueError("fond introuvable : ni transparence, ni couleur de bord dominante")
    proche = np.zeros(alpha.shape, bool)
    for f in fonds:
        proche |= np.sqrt(((rgb.astype(np.float32) - f) ** 2).sum(-1)) < tolerance
    etiquettes, _ = ndimage.label(proche)
    au_bord = np.unique(np.concatenate([etiquettes[0], etiquettes[-1], etiquettes[:, 0], etiquettes[:, -1]]))
    masque = sans_poussieres(~np.isin(etiquettes, au_bord[au_bord > 0]), poussieres)
    # Bord adouci vers l'intérieur seulement : aucun pixel du fond (clair) ne revient en liseré.
    doux = ndimage.gaussian_filter(masque.astype(np.float32), 0.7) * masque
    rgba[..., 3] = np.rint(doux * 255).astype(np.uint8)
    return rgba, masque


def sans_poussieres(masque: np.ndarray, part: float = 0.005) -> np.ndarray:
    """Retire les taches isolées plus petites que `part` de la surface dessinée."""
    etiquettes, n = ndimage.label(masque, structure=np.ones((3, 3)))
    if n == 0:
        return masque
    surfaces = ndimage.sum(masque, etiquettes, range(1, n + 1))
    gardees = np.flatnonzero(surfaces >= part * masque.sum()) + 1
    return np.isin(etiquettes, gardees)


def separer(masque: np.ndarray) -> list[tuple[int, int]]:
    """Les colonnes [début, fin) du stade 1 (gauche) et du stade 2 (droite) : coupe au plus large couloir vide."""
    colonnes = masque.any(0)
    pleines = np.flatnonzero(colonnes)
    if len(pleines) == 0:
        raise ValueError("image vide après détourage")
    debut, fin = pleines[0], pleines[-1] + 1
    meilleur = None
    x = debut
    while x < fin:
        if not colonnes[x]:
            y = x
            while y < fin and not colonnes[y]:
                y += 1
            if meilleur is None or y - x > meilleur[1] - meilleur[0]:
                meilleur = (x, y)
            x = y
        else:
            x += 1
    if meilleur is None:
        raise ValueError("pas deux créatures séparées par un couloir vide")
    gauche, droite = masque[:, :meilleur[0]].sum(), masque[:, meilleur[1]:].sum()
    if min(gauche, droite) < 0.05 * (gauche + droite):
        raise ValueError("la coupe laisse un côté presque vide : pas deux créatures")
    return [(int(debut), int(meilleur[0])), (int(meilleur[1]), int(fin))]


def decouper(rgba: np.ndarray, masque: np.ndarray) -> dict[int, np.ndarray]:
    """{1: stade 1, 2: stade 2}, chacun seul sur une copie de l'image : coupe au milieu du couloir vide, pour garder
    les bords lissés des deux côtés."""
    (_, fin_gauche), (debut_droite, _) = separer(masque)
    coupe = (fin_gauche + debut_droite) // 2
    parts = {}
    for stade, garde in ((1, slice(0, coupe)), (2, slice(coupe, None))):
        part = np.zeros_like(rgba)
        part[:, garde] = rgba[:, garde]
        parts[stade] = part
    return parts


# --- Cadrage -----------------------------------------------------------------------------------------------------
def cadrer(rgba: np.ndarray, stade: int, taille: int = TAILLE, marge: int = MARGE) -> np.ndarray:
    """Une créature détourée -> carré taille² RGBA : réduite (ou agrandie) en douceur pour tenir dans la part de la
    case de son stade, pieds sur la ligne de base, centrée en largeur ; aucune couleur sous la transparence."""
    plein = rgba[..., 3] > 0
    if not plein.any():
        raise ValueError(f"stade {stade} vide")
    lignes, colonnes = np.flatnonzero(plein.any(1)), np.flatnonzero(plein.any(0))
    morceau = rgba[lignes[0]:lignes[-1] + 1, colonnes[0]:colonnes[-1] + 1]
    h, w = morceau.shape[:2]
    boite = (taille - 2 * marge) * ECHELLE_STADE[stade]
    echelle = min(boite / w, boite / h)
    wc, hc = max(1, round(w * echelle)), max(1, round(h * echelle))
    # Pillow réduit une image RGBA en alpha prémultiplié : pas de liseré sombre ni clair autour du dessin.
    reduit = Image.fromarray(morceau, "RGBA").resize((wc, hc), Image.LANCZOS)
    toile = Image.new("RGBA", (taille, taille), (0, 0, 0, 0))
    toile.paste(reduit, ((taille - wc) // 2, taille - marge - hc))
    sortie = np.asarray(toile).copy()
    sortie[sortie[..., 3] == 0] = 0
    return sortie


# --- Variantes rares ---------------------------------------------------------------------------------------------
def analyser_corps(rgba: np.ndarray) -> dict:
    """La couleur du corps : {"genre": "pale"} pour un corps blanc ou gris clair, sinon {"genre": "colore",
    "teinte": degrés} — la teinte qui couvre le plus de la créature, contour, yeux et métal gris mis à part."""
    h, s, v = rgb_vers_hsv(rgba[..., :3].astype(np.float32) / 255.0)
    utile = (rgba[..., 3] >= 128) & (v >= SOMBRE[1])
    pale = utile & (s < PALE_S) & (v >= PALE_V)
    colore = utile & (s >= PALE_S)
    if pale.sum() > colore.sum():
        return {"genre": "pale"}
    if not colore.any():
        raise ValueError("ni couleur ni blanc : corps introuvable")
    histo = np.bincount((h[colore] // 10).astype(int) % 36, minlength=36).astype(float)
    pic = (np.argmax(histo + 0.5 * (np.roll(histo, 1) + np.roll(histo, -1))) * 10 + 5) % 360
    autour = colore & (np.abs(ecart(h, pic)) <= TEINTE_PROCHE[0])
    angles = np.radians(h[autour])
    teinte = float(np.degrees(np.arctan2(np.sin(angles).mean(), np.cos(angles).mean())) % 360)
    return {"genre": "colore", "teinte": teinte}


def nom_variante(corps: dict, rang: int) -> str:
    """Nom de la teinte de la variante `rang` (1, 2 : teintes rares ; 3 : brillante), écrit dans especes.json."""
    if rang == 3:
        dore = corps["genre"] == "colore" and DORE[0] <= corps["teinte"] <= DORE[1]
        # Un violet ou un turquoise tourne déjà au jaune au rang I ou II. Distinguer sa brillante aussi.
        jaune = corps["genre"] == "colore" and any(
            DORE[0] <= (corps["teinte"] + 120 * r) % 360 <= DORE[1] for r in (1, 2))
        return "platine" if dore or jaune else "or"
    if corps["genre"] == "pale":
        return nom_teinte(TEINTES_PALE[rang])
    return nom_teinte(corps["teinte"] + 120 * rang)


def poids_corps(rgba: np.ndarray, corps: dict, h: np.ndarray, s: np.ndarray, v: np.ndarray) -> np.ndarray:
    """0-1 par pixel : à quel point il appartient au corps (1 = corps, 0 = contour, yeux, métal, autre couleur)."""
    if corps["genre"] == "colore":
        proche = 1 - rampe(np.abs(ecart(h, corps["teinte"])), *TEINTE_PROCHE)
        return proche * rampe(s, 0.10, PALE_S + 0.04) * rampe(v, *SOMBRE) * (rgba[..., 3] > 0)
    # Corps blanc : la ou les grandes taches blanches seulement ; le blanc des yeux, petit et cerné, ne bouge pas.
    dur = (rgba[..., 3] >= 128) & (s < PALE_S - 0.02) & (v >= PALE_V)
    etiquettes, n = ndimage.label(dur, structure=np.ones((3, 3)))
    if n == 0:
        return np.zeros(s.shape, np.float32)
    surfaces = ndimage.sum(dur, etiquettes, range(1, n + 1))
    grandes = np.isin(etiquettes, np.flatnonzero(surfaces >= 0.25 * surfaces.max()) + 1)
    grandes = ndimage.binary_dilation(grandes, np.ones((3, 3), bool), iterations=2)
    return grandes * (1 - rampe(s, 0.10, PALE_S + 0.04)) * rampe(v, PALE_V - 0.1, PALE_V + 0.05)


def eclat(x: np.ndarray, poids: np.ndarray, cible: float) -> np.ndarray:
    """Une saturation ou une clarté relevée pour que le corps atteigne `cible` en moyenne. La puissance garde 0 et 1 en
    place, donc les ombres et les reflets. Un corps déjà assez vif ne bouge pas."""
    moyenne = float(np.average(x, weights=poids)) if poids.any() else 1.0
    return x if not 0 < moyenne < cible else np.clip(x, 0, 1) ** (np.log(cible) / np.log(moyenne))


def variante(rgba: np.ndarray, corps: dict, rang: int, masque: np.ndarray | None = None) -> np.ndarray:
    """La variante `rang` d'une image lisse : 1, 2 = teinte du corps tournée de 120° / 240° (corps blanc : teinté bleu
    / rose) ; 3 = brillante, corps or et contour brun (platine si le corps est déjà doré). Même silhouette."""
    rgb = rgba[..., :3].astype(np.float32) / 255.0
    h, s, v = rgb_vers_hsv(rgb)
    if masque is None:
        poids = poids_corps(rgba, corps, h, s, v)
    else:
        poids = masque * rampe(v, *SOMBRE) * (rgba[..., 3] > 0)
        if corps["genre"] == "colore":
            poids *= (1 - rampe(np.abs(ecart(h, corps["teinte"])), *corps["plage"])) * rampe(s, 0.03, 0.14)
        else:
            # Le crème seul : ni l'or et le rouge des habits (saturés), ni le rose des joues et de la bouche.
            rose = (1 - rampe(np.abs(ecart(h, 0)), 14, 24)) * rampe(s, 0.20, 0.40)
            poids *= (1 - rampe(s, 0.62, 0.80)) * (1 - rose)
    nom = nom_variante(corps, rang)
    if rang in (1, 2):
        if corps["genre"] == "pale":
            neuf = hsv_vers_rgb(np.full_like(h, TEINTES_PALE[rang]), np.clip(s + 0.38, 0, 1), v)
        else:
            teinte, saturation, clarte = h + 120 * rang, s, v
            if masque is not None:
                # Resserrer les teintes du pelage : relever la saturation ferait sinon ressortir leurs écarts.
                teinte = corps["teinte"] + 0.4 * ecart(h, corps["teinte"]) + 120 * rang
                saturation, clarte = eclat(s, poids, ECLAT[0]), eclat(v, poids, ECLAT[1])
                if nom == "jaune":
                    # Un jaune assombri vire à l'olive : plus clair que les autres, ses ombres passent par l'ambre.
                    clarte = eclat(v, poids, 0.88)
                    teinte = 28 + 24 * rampe(clarte, 0.35, 0.95)
            neuf = hsv_vers_rgb(teinte, saturation, clarte)
    elif nom == "platine" and masque is not None:
        # Argent clair à ombres bleues : la clarté relevée le fait briller, un gris moyen resterait terne.
        clarte = eclat(v, poids, 0.86)
        neuf = hsv_vers_rgb(np.full_like(h, PLATINE), 0.06 + 0.42 * (1 - clarte), np.clip(0.10 + 0.93 * clarte, 0, 1))
    elif nom == "platine":
        neuf = hsv_vers_rgb(np.full_like(h, PLATINE), 0.10 + 0.15 * s, np.clip(0.25 + 0.8 * v, 0, 1))
    else:
        if masque is not None:
            # Ombres ambrées et reflets jaune clair, sans tirer vers le vert dans les hautes lumières.
            reflets = rampe(v, 0.86, 1.0)
            neuf = hsv_vers_rgb(29 + 17 * rampe(v, 0.32, 1.0), 0.64 + 0.32 * s - 0.25 * reflets,
                                np.minimum(0.13 + 0.96 * v, 1))
        elif corps["genre"] == "pale":
            neuf = hsv_vers_rgb(np.full_like(h, OR), np.full_like(s, 0.6), v * 0.98)
        else:
            neuf = hsv_vers_rgb(OR + 0.35 * ecart(h, corps["teinte"]), np.clip(0.45 + 0.5 * s, 0, 0.95),
                                np.clip(0.12 + 0.95 * v, 0, 1))
    if nom == "or" and masque is None:
        # Pour les dessins à contour simple de la chaîne de nettoyage.
        sombre = (1 - rampe(v, *SOMBRE)) * (rgba[..., 3] > 0)
        brun = hsv_vers_rgb(np.full_like(h, BRUN_CONTOUR), np.maximum(s, 0.6), v)
        neuf = neuf * poids[..., None] + brun * sombre[..., None]
        poids = np.clip(poids + sombre, 0, 1)
        neuf = np.where(poids[..., None] > 0, neuf / np.maximum(poids, 1e-6)[..., None], rgb)
    sortie = rgba.copy()
    touche = poids > 0
    melange = rgb[touche] * (1 - poids[touche, None]) + neuf[touche] * poids[touche, None]
    sortie[touche, :3] = np.clip(np.rint(melange * 255), 0, 255).astype(np.uint8)
    return sortie


def ecart_moyen(a: np.ndarray, b: np.ndarray) -> float:
    """Écart moyen des couleurs (0-255) sur la partie dessinée de deux images de même taille."""
    dessin = (a[..., 3] > 0) | (b[..., 3] > 0)
    if not dessin.any():
        return 0.0
    return float(np.abs(a[dessin].astype(np.int16) - b[dessin].astype(np.int16)).mean())


# --- Chaîne complète ---------------------------------------------------------------------------------------------
def chemin_res(espece: str, nom: str) -> str:
    return f"res://assets/creatures/{espece}/{nom}.png"


def vers_fichier(racine: Path, res: str) -> Path:
    return racine / res.removeprefix("res://")


# Repères en pixels sur les peintures 512 px. Le casque, le panier, les outils
# ont parfois exactement la teinte du corps. Isoler d'abord les zones de pelage
# puis filtrer par teinte (degrés, None = crème) et réserver les yeux. ENTIER : toute la
# silhouette, accessoires réservés. Une réserve est une ellipse (4 nombres) ou un polygone.
ENTIER = [0, 0, 511, 0, 511, 511, 0, 511]
CORPS_STADE1 = {
    "bouloche": (293, [
        [0, 98, 210, 98, 220, 207, 240, 240, 276, 270, 286, 310, 208, 323, 134, 303, 188, 358,
         235, 379, 315, 361, 395, 386, 435, 355, 490, 355, 490, 420, 190, 511, 55, 511, 0, 340],
        [218, 90, 338, 90, 345, 189, 324, 239, 275, 254, 228, 230],
        [348, 98, 426, 110, 447, 171, 341, 170],
        [292, 282, 388, 252, 459, 255, 483, 345, 433, 355, 325, 337],
    ], [(379, 265, 426, 300), (445, 270, 470, 304)]),
    "escarwagon": (85, [
        [18, 478, 45, 445, 91, 433, 144, 460, 209, 458, 257, 414, 290, 380, 320, 350, 351, 330, 370, 290, 372, 250,
         385, 225, 410, 213, 400, 200, 365, 182, 354, 150, 368, 120, 410, 106, 412, 118, 382, 127, 368, 150, 375,
         172, 414, 192, 427, 212, 405, 185, 408, 160, 435, 147, 466, 152, 465, 163, 435, 161, 419, 175, 430, 203,
         448, 218, 472, 232, 494, 262, 490, 295, 425, 312, 408, 305, 405, 345, 398, 365, 372, 390, 340, 408, 325,
         448, 290, 460, 262, 478, 235, 502, 210, 495, 170, 480, 130, 500, 100, 480, 60, 478],
        [443, 320, 455, 350, 452, 385, 440, 402, 443, 370, 440, 340],
    ], [
        (402, 243, 446, 274),
        (466, 234, 484, 263),
    ]),
    "capioche": (23, [ENTIER], [
        [0, 60, 260, 60, 300, 100, 300, 120, 270, 160, 250, 198, 205, 200, 225, 212, 198, 232, 210, 240, 165, 270,
         145, 285, 150, 310, 120, 325, 95, 350, 55, 375, 30, 370, 10, 350, 0, 340],
        [265, 202, 250, 190, 250, 165, 290, 110, 340, 98, 370, 100, 360, 90, 300, 65, 305, 50, 345, 38, 380, 60, 400,
         50, 430, 50, 445, 75, 410, 92, 405, 105, 425, 130, 455, 145, 455, 164, 440, 168, 400, 152, 370, 155, 335,
         165, 318, 150, 300, 148, 283, 165, 280, 195],
        [200, 320, 222, 270, 250, 262, 255, 275, 235, 300],
        (354, 180, 393, 207),
    ]),
    "patatou": (37, [
        [215, 287, 349, 183, 384, 204, 402, 301, 466, 261, 461, 329, 397, 348, 370, 323, 344, 316,
         278, 282],
        [252, 410, 343, 357, 376, 358, 426, 457, 186, 511, 164, 450, 241, 437],
    ], [(308, 237, 349, 272), (377, 248, 397, 277),
        [346, 270, 362, 276, 380, 274, 374, 295, 362, 300, 352, 290]]),
    "ornisoc": (178, [
        [112, 253, 246, 187, 348, 99, 421, 101, 421, 152, 389, 173, 347, 176, 295, 210,
         323, 269, 308, 295, 254, 243, 220, 246, 139, 280],
        [397, 249, 511, 239, 490, 312, 405, 313],
        [310, 400, 352, 358, 405, 356, 358, 453],
    ], [(322, 131, 385, 171)]),
    "ratelou": (16, [ENTIER], [
        [122, 262, 135, 270, 148, 262, 155, 243, 170, 250, 195, 262, 193, 280, 218, 288, 250, 297, 245, 312, 262,
         328, 258, 340, 275, 370, 272, 388, 215, 425, 205, 440, 185, 440, 175, 430, 140, 425, 115, 405, 113, 385,
         100, 392, 80, 382, 82, 370, 103, 365, 110, 340, 115, 320, 130, 312, 145, 302, 122, 290, 135, 283],
        [365, 203, 395, 203, 420, 225, 445, 210, 460, 215, 455, 235, 425, 245, 423, 262, 440, 270, 470, 290, 500,
         315, 502, 335, 480, 346, 468, 343, 462, 325, 440, 312, 400, 308, 350, 325, 320, 340, 305, 350, 285, 362,
         268, 355, 270, 342, 290, 335, 305, 320, 305, 300, 320, 293, 345, 280, 360, 272, 372, 262, 405, 255, 410,
         240, 385, 228],
        [417, 375, 448, 380, 440, 398, 425, 400],
        (392, 334, 428, 364),
        (449, 346, 466, 366),
    ]),
    "tricopaga": (346, [ENTIER], [
        [215, 90, 250, 40, 290, 8, 345, 8, 372, 35, 378, 62, 370, 75, 350, 80, 315, 72, 318, 95, 330, 112, 345, 122,
         330, 138, 290, 140, 250, 138, 212, 130],
        [368, 40, 368, 15, 405, 5, 440, 18, 450, 48, 430, 48, 415, 40, 398, 38, 380, 48],
        [90, 480, 130, 478, 130, 505, 90, 505],
        [213, 463, 245, 463, 245, 495, 213, 490],
        [310, 476, 362, 476, 365, 505, 310, 505],
        [418, 400, 455, 375, 462, 400, 445, 415, 425, 435, 415, 430],
        (84, 252, 142, 306),
        (188, 228, 238, 276),
        (290, 253, 331, 279),
        (370, 230, 416, 276),
        (405, 104, 440, 124),
    ]),
    "bricolin": (285, [
        [177, 14, 444, 14, 434, 102, 351, 108, 264, 198, 191, 179],
        [281, 207, 335, 159, 445, 136, 478, 231, 397, 253],
        [165, 259, 253, 222, 331, 275, 293, 295, 254, 305, 189, 395, 158, 361],
        [201, 408, 297, 420, 329, 374, 416, 327, 491, 382, 427, 447, 190, 511, 113, 511],
    ], [(358, 151, 425, 202), (439, 140, 470, 202), [170, 148, 205, 158, 240, 185, 258, 205, 191, 202]]),
    "baobo": (None, [
        [128, 150, 136, 90, 160, 72, 205, 64, 225, 68, 260, 50, 300, 62, 312, 78, 345, 68, 380, 85, 390, 115, 378, 140,
         345, 152, 341, 168, 300, 160, 285, 150, 262, 148, 245, 152, 238, 162, 205, 185, 195, 200, 187, 188, 150, 194,
         128, 178],
        [196, 222, 240, 196, 262, 200, 278, 198, 295, 182, 340, 188, 355, 200, 368, 214, 385, 232, 405, 262, 411, 290,
         404, 312, 392, 326, 370, 338, 330, 344, 295, 338, 278, 322, 262, 312, 235, 308, 190, 316, 170, 312, 150, 285,
         149, 262, 160, 248, 175, 235],
        [190, 340, 200, 325, 232, 318, 250, 311, 272, 318, 277, 332, 268, 345, 262, 360, 240, 372, 215, 381, 196, 372,
         188, 352],
        [374, 350, 380, 335, 412, 318, 414, 306, 428, 300, 440, 306, 452, 308, 458, 325, 448, 345, 430, 352, 415, 362,
         400, 372, 380, 379, 373, 372],
        [188, 400, 205, 392, 225, 388, 255, 392, 262, 405, 258, 418, 273, 424, 274, 438, 286, 452, 270, 468, 235, 466,
         205, 474, 190, 480, 175, 487, 163, 478, 163, 455, 172, 440, 198, 432],
        [312, 455, 335, 458, 352, 450, 372, 432, 378, 425, 395, 440, 401, 455, 430, 447, 436, 465, 425, 480, 408, 500,
         385, 503, 372, 490, 368, 480, 340, 476, 320, 468],
    ], [(280, 246, 331, 288), (374, 234, 394, 271)]),
    "poelpe": (4, [ENTIER], [
        [80, 165, 85, 90, 110, 40, 160, 20, 215, 5, 265, 20, 300, 40, 305, 70, 295, 100, 297, 130, 262, 127, 232,
         133, 225, 150, 205, 158, 185, 155, 170, 178, 130, 198, 100, 205, 25, 208, 25, 160, 80, 155],
        [58, 215, 80, 215, 92, 240, 82, 265, 82, 312, 70, 325, 38, 318, 36, 290, 44, 262, 38, 245],
        [62, 408, 75, 398, 95, 380, 103, 365, 128, 365, 132, 378, 160, 385, 172, 395, 172, 412, 163, 425, 160, 445,
         110, 450, 85, 442, 80, 430, 66, 428],
        [165, 300, 195, 283, 215, 282, 240, 300, 262, 320, 287, 330, 288, 370, 255, 358, 207, 380, 203, 335, 190, 308],
        [215, 278, 240, 262, 290, 265, 315, 272, 340, 252, 350, 265, 345, 285, 375, 295, 388, 322, 350, 315, 330,
         300, 322, 330, 303, 357, 288, 330, 290, 300, 270, 293, 225, 285],
        [355, 90, 395, 52, 500, 45, 505, 150, 430, 178, 412, 177, 398, 200, 385, 217, 374, 215, 372, 197, 395, 170,
         380, 140, 360, 150],
        [287, 210, 325, 203, 325, 235, 313, 243, 298, 235],
        (308, 155, 344, 200),
    ]),
}


# Limites alpha des peintures sur lesquelles CORPS_STADE1 a été tracé, avant cadrage à 80 %.
# Comme Image.getbbox() : gauche, haut, droite et bas exclus. Les marges varient selon le dessin.
CADRES_PELAGE_STADE1 = {
    "baobo": (9, 53, 503, 504), "bouloche": (8, 63, 503, 504),
    "bricolin": (8, 50, 503, 504), "capioche": (8, 40, 503, 504),
    "escarwagon": (8, 30, 504, 504), "ornisoc": (9, 41, 503, 504),
    "patatou": (9, 33, 503, 504), "poelpe": (15, 8, 497, 504),
    "ratelou": (8, 54, 503, 504), "tricopaga": (17, 10, 494, 504),
}

# Écarts de teinte (°) où un pixel quitte le pelage. Les pelages violets ont des reflets roses : sans une plage plus
# large, ils resteraient en taches.
PLAGES_PELAGE = {"bouloche": (45, 62), "bricolin": (45, 75)}

# Repères en pixels sur les peintures 512 px du stade 2 (même forme que CORPS_STADE1).
CORPS_STADE2: dict[str, tuple[int | None, list, list]] = {
    "bouloche": (293, [
        [0, 45, 165, 45, 185, 175, 145, 270, 140, 340, 95, 390, 0, 390],
        [145, 48, 225, 48, 245, 120, 200, 170, 145, 170],
        [240, 50, 320, 50, 325, 105, 240, 105],
        [130, 165, 340, 140, 340, 315, 285, 325, 205, 360, 125, 360],
    ], [
        (252, 166, 282, 189),
        (308, 173, 325, 192),
        (278, 194, 308, 224),
        [65, 212, 195, 220, 310, 240, 285, 275, 200, 268, 145, 274, 65, 260],
    ]),
    "escarwagon": (85, [
        [20, 445, 95, 425, 165, 458, 245, 445, 292, 385, 330, 310, 345, 250, 390, 222, 460, 225,
         482, 268, 445, 320, 445, 395, 415, 438, 325, 462, 260, 502, 150, 498, 25, 485],
        [335, 68, 445, 68, 472, 125, 465, 178, 370, 198, 335, 160],
    ], [
        (374, 236, 428, 276),
        (442, 234, 468, 266),
        [340, 172, 466, 172, 466, 232, 340, 232],
    ]),
    "capioche": (23, [ENTIER], [
        [0, 0, 315, 0, 325, 65, 265, 140, 210, 215, 145, 290, 65, 365, 0, 370],
        [250, 0, 455, 0, 455, 155, 375, 135, 295, 140, 250, 165],
        [215, 295, 260, 295, 300, 275, 415, 285, 498, 330, 498, 375, 415, 390, 405, 505, 340, 505, 305, 400, 215, 375],
        (335, 148, 382, 182),
    ]),
    "patatou": (37, [
        [220, 130, 375, 135, 382, 245, 305, 255, 220, 230],
        [218, 252, 392, 252, 395, 325, 325, 330, 295, 385, 225, 385],
    ], [
        (275, 168, 325, 208),
        (344, 174, 375, 210),
        (318, 206, 355, 236),
        [304, 240, 342, 240, 342, 272, 304, 272],
    ]),
    "ornisoc": (178, [
        [255, 110, 445, 110, 445, 195, 350, 210, 255, 210],
        [210, 210, 340, 210, 340, 305, 210, 305],
        [395, 225, 502, 225, 502, 330, 395, 330],
        [315, 350, 415, 350, 415, 455, 315, 455],
    ], [
        (336, 138, 398, 178),
    ]),
    "ratelou": (16, [ENTIER], [
        [65, 165, 250, 165, 255, 290, 220, 375, 115, 385, 65, 325],
        [270, 105, 425, 105, 495, 185, 495, 235, 345, 215, 265, 285, 255, 200],
        (350, 225, 396, 262),
        (412, 232, 434, 256),
        (386, 262, 418, 294),
    ]),
    "tricopaga": (346, [ENTIER], [
        [190, 0, 435, 0, 435, 65, 370, 75, 330, 145, 190, 145],
        (365, 92, 405, 122),
        (422, 95, 438, 120),
        [70, 455, 130, 455, 130, 505, 70, 505],
        [195, 440, 245, 440, 245, 485, 195, 485],
        [295, 460, 345, 460, 345, 505, 295, 505],
        [375, 385, 430, 385, 430, 435, 375, 435],
    ]),
    "bricolin": (294, [
        [175, 35, 315, 35, 315, 165, 210, 175, 175, 125],
        [330, 35, 415, 35, 415, 78, 330, 78],
        [270, 125, 445, 125, 448, 192, 330, 188, 285, 180],
        [190, 215, 315, 225, 360, 260, 385, 310, 445, 290, 445, 345, 185, 375, 170, 320],
        [130, 365, 415, 345, 415, 455, 220, 465, 200, 504, 130, 504],
    ], [
        (340, 148, 405, 198),
        (424, 152, 448, 192),
        [182, 44, 286, 44, 286, 162, 210, 162, 182, 118],
        [280, 55, 470, 55, 470, 145, 280, 145],
        [50, 90, 280, 175, 425, 240, 420, 295, 340, 295, 200, 225],
        [180, 175, 255, 230, 275, 310, 390, 310, 390, 400, 205, 420, 175, 340],
    ]),
    "baobo": (None, [
        [95, 175, 195, 140, 285, 140, 345, 190, 355, 275, 320, 325, 385, 345,
         375, 385, 325, 395, 345, 495, 110, 495, 110, 325, 85, 240],
    ], [
        (175, 224, 236, 275),
        (280, 205, 326, 255),
        (242, 242, 290, 298),
        (218, 174, 260, 222),
    ]),
    "poelpe": (4, [ENTIER], [
        [80, 0, 330, 0, 330, 145, 240, 130, 185, 165, 85, 190],
        [225, 235, 365, 235, 390, 325, 315, 355, 275, 340, 235, 285],
        [175, 275, 250, 275, 290, 365, 210, 375, 180, 330],
        [0, 115, 110, 115, 120, 265, 0, 265],
        [365, 10, 495, 10, 495, 160, 365, 160],
        [375, 215, 504, 215, 504, 360, 375, 360],
        (228, 155, 290, 210),
        (308, 145, 348, 195),
        (282, 195, 330, 240),
    ]),
}
PLAGES_PELAGE_STADE2: dict[str, tuple[int, int]] = {"bricolin": (48, 64)}


def pelage(espece: str, rgba: np.ndarray, stade: int = 1) -> tuple[dict, np.ndarray | None]:
    table = CORPS_STADE2 if stade == 2 else CORPS_STADE1
    plages = PLAGES_PELAGE_STADE2 if stade == 2 else PLAGES_PELAGE
    if espece not in table:
        if stade == 2 and espece in CORPS_STADE1:
            teinte = CORPS_STADE1[espece][0]
            zones, reserves = [ENTIER], []
        else:
            return analyser_corps(rgba), None
    else:
        teinte, zones, reserves = table[espece]
    masque = Image.new("L", (TAILLE, TAILLE))
    dessin = ImageDraw.Draw(masque)
    for zone in zones:
        dessin.polygon(zone, fill=255)
    for reserve in reserves:
        (dessin.ellipse if len(reserve) == 4 else dessin.polygon)(reserve, fill=0)
    corps = {"genre": "pale"} if teinte is None else {
        "genre": "colore", "teinte": teinte, "plage": plages.get(espece, PLAGES_PELAGE.get(espece, (28, 55)))}
    poids = ndimage.gaussian_filter(np.asarray(masque, np.float32) / 255, sigma=2)
    if stade == 1 and espece in CADRES_PELAGE_STADE1:
        # Recaler ensemble pelage, réserves et bords doux sur le dessin réellement chargé.
        haut, bas, gauche, droite = boite(rgba[..., 3])
        source = Image.fromarray(poids).crop(CADRES_PELAGE_STADE1[espece])
        reduit = source.resize((droite - gauche, bas - haut), Image.LANCZOS)
        poids = np.zeros_like(poids)
        poids[haut:bas, gauche:droite] = np.clip(np.asarray(reduit), 0, 1)
    return corps, poids


def nettoyer_espece(source: Path, espece: str, racine: Path = RACINE) -> dict:
    """art/sources/<id>.png -> les 8 PNG 512² de l'espèce ; rend les champs images/variantes de especes.json."""
    with Image.open(source) as image:
        rgba, masque = detourer(image)
    stades = {stade: cadrer(part, stade) for stade, part in decouper(rgba, masque).items()}
    dossier = racine / "assets" / "creatures" / espece
    dossier.mkdir(parents=True, exist_ok=True)
    for stade, image in stades.items():
        Image.fromarray(image, "RGBA").save(dossier / f"stade{stade}.png")
    return ecrire_variantes(espece, stades, racine)


def nettoyer_stade2_fichier(source: Path, espece: str, racine: Path = RACINE) -> Path:
    """Une source stade 2 seule -> assets/creatures/<id>/stade2.png (512² RGBA, pieds sur la ligne de base)."""
    with Image.open(source) as image:
        rgba, _ = detourer(image)
    cadree = cadrer(rgba, 2)
    cible = vers_fichier(racine, chemin_res(espece, "stade2"))
    cible.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(cadree, "RGBA").save(cible)
    return cible


def ecrire_variantes(espece: str, stades: dict[int, np.ndarray], racine: Path, peint: bool = False) -> dict:
    premier = min(stades)
    pelages = {s: (pelage(espece, img, s) if peint else (analyser_corps(stades[premier]), None))
               for s, img in stades.items()}
    corps_ref = pelages[premier][0]
    images = {f"stade{s}": chemin_res(espece, f"stade{s}") for s in stades}
    variantes = []
    for rang in (1, 2, 3):
        fiche = {"indice": rang, "teinte": nom_variante(corps_ref, rang), "brillante": rang == 3}
        for stade, image in stades.items():
            nom = f"stade{stade}-v{rang}"
            corps_s, masque_s = pelages[stade]
            rare = variante(image, corps_s, rang, masque_s)
            Image.fromarray(rare).save(vers_fichier(racine, chemin_res(espece, nom)))
            fiche[f"stade{stade}"] = chemin_res(espece, nom)
        variantes.append(fiche)
    return {"images": images, "variantes": variantes}


def variantes(ids: list[str], racine: Path = RACINE) -> int:
    donnees = lire_especes(racine)
    especes = {e["id"]: e for e in donnees["especes"]}
    if set(ids) - especes.keys():
        print("Espèces inconnues :", sorted(set(ids) - especes.keys()))
        return 1
    for nom in ids or especes:
        espece = especes[nom]
        try:
            with Image.open(vers_fichier(racine, chemin_res(nom, "stade1"))) as source:
                if source.mode != "RGBA" or source.size != (TAILLE, TAILLE):
                    raise ValueError("stade1.png doit être en RGBA 512 × 512")
                resultat = ecrire_variantes(nom, {1: np.asarray(source)}, racine, peint=True)
        except (OSError, ValueError) as erreur:
            print(f"{nom} : {erreur}")
            return 1
        # Conserver les références au stade 2 et les autres données de chaque rare.
        espece.setdefault("images", {}).update(resultat["images"])
        anciennes = {v["indice"]: v for v in espece.get("variantes", [])}
        espece["variantes"] = [anciennes.get(v["indice"], {}) | v for v in resultat["variantes"]]
        print(nom, *(v["teinte"] for v in espece["variantes"]))
    ecrire_especes(donnees, racine)
    return 0


def variantes_stade2(ids: list[str], racine: Path = RACINE) -> int:
    """Trois rares depuis chaque stade2.png, en conservant toutes les données du stade 1 dans especes.json."""
    donnees = lire_especes(racine)
    especes = {e["id"]: e for e in donnees["especes"]}
    if set(ids) - especes.keys():
        print("Espèces inconnues :", sorted(set(ids) - especes.keys()))
        return 1
    for nom in ids or especes:
        espece = especes[nom]
        try:
            with Image.open(vers_fichier(racine, chemin_res(nom, "stade2"))) as source:
                if source.mode != "RGBA" or source.size != (TAILLE, TAILLE):
                    raise ValueError("stade2.png doit être en RGBA 512 × 512")
                resultat = ecrire_variantes(nom, {2: np.asarray(source)}, racine, peint=True)
        except (OSError, ValueError) as erreur:
            print(f"{nom} : {erreur}")
            return 1
        # Conserver images.stade1 et variantes[].stade1, indice, teinte, brillante.
        espece.setdefault("images", {})["stade2"] = resultat["images"]["stade2"]
        nouvelles = {v["indice"]: v["stade2"] for v in resultat["variantes"]}
        for v in espece.get("variantes", []):
            if v["indice"] in nouvelles:
                v["stade2"] = nouvelles[v["indice"]]
        print(nom, "stade2:", *(v["teinte"] for v in espece["variantes"]))
    ecrire_especes(donnees, racine)
    return 0


def verifier_eclat(racine: Path = RACINE, stades: tuple[int, ...] = (1, 2)) -> list[str]:
    """Contrôle d'éclat des rares peintes (même mesure que tests/jeu/test_variantes_rares.gd)."""
    problemes = []
    donnees = lire_especes(racine)
    for e in donnees.get("especes", []):
        nom = e["id"]
        for stade in stades:
            cle = f"stade{stade}"
            base_res = (e.get("images") or {}).get(cle)
            if not base_res or not vers_fichier(racine, base_res).exists():
                problemes.append(f"{nom} {cle} : image de base absente")
                continue
            orig = np.asarray(Image.open(vers_fichier(racine, base_res)).convert("RGBA")).astype(np.float32) / 255.0
            for v in e.get("variantes", []):
                res = v.get(cle)
                if not res or not vers_fichier(racine, res).exists():
                    problemes.append(f"{nom} {cle} v{v['indice']} : absente")
                    continue
                rare = np.asarray(Image.open(vers_fichier(racine, res)).convert("RGBA")).astype(np.float32) / 255.0
                s_o, s_r = orig[::6, ::6], rare[::6, ::6]
                diff = np.abs(s_r[..., :3] - s_o[..., :3]).max(-1)
                touche = (s_r[..., 3] > 0.5) & (diff > 0.06)
                corps = int(touche.sum())
                cas = f"{nom} {cle} {v['teinte']}"
                if corps <= 250:
                    problemes.append(f"{cas} : corps recoloré trop petit ({corps} <= 250)")
                    continue
                _, sat, val = rgb_vers_hsv(s_r[touche, :3])
                clarte = float(val.mean())
                couleur = float((sat * val).mean())
                if clarte <= 0.65:
                    problemes.append(f"{cas} : corps trop sombre ({clarte:.2f} <= 0.65)")
                if v["teinte"] != "platine" and couleur <= 0.42:
                    problemes.append(f"{cas} : couleur trop terne ({couleur:.2f} <= 0.42)")
    return problemes


TAILLE_EQUIPEMENT = 512
MARGE_EQUIPEMENT = 20
EQUIPEMENTS_PEINTS = [
    "brassard", "casque", "panier", "gants", "maillet", "arrosoir",
    "tablier", "plastron", "cuirasse", "toque", "bourgeon", "champignon",
]


def nettoyer_equipement(source: Path, cible: Path) -> Path:
    """Détoure et cadre un objet d'équipement peint en 512² RGBA centré avec marge propre."""
    with Image.open(source) as image:
        rgba, _ = detourer(image, poussieres=0.002)
    cadree = cadrer_icone(rgba, taille=TAILLE_EQUIPEMENT, marge=MARGE_EQUIPEMENT)
    cible.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(cadree, "RGBA").save(cible)
    return cible


def planche_equipements(sortie: Path, ids: list[str] | None = None, racine: Path = RACINE) -> Path:
    """Planche de contrôle des équipements peints à 116 px (fiche Fabrication) et 34 px (cases Inventaire)."""
    noms = ids or EQUIPEMENTS_PEINTS
    cols = 4
    rows = (len(noms) + cols - 1) // cols
    case_w, case_h = 220, 176
    image = Image.new("RGB", (cols * case_w, rows * case_h), (0x7a, 0x80, 0x96))
    dessin = ImageDraw.Draw(image)
    police = ImageFont.load_default(size=14)
    for idx, nom in enumerate(noms):
        x, y = (idx % cols) * case_w, (idx // cols) * case_h
        dessin.rectangle((x, y, x + case_w - 1, y + case_h - 1), outline=(0x5a, 0x60, 0x76))
        dessin.text((x + 8, y + 6), nom, fill=(255, 255, 255), font=police)
        chemin = racine / "assets" / "caravane" / f"{nom}.png"
        if not chemin.exists():
            dessin.text((x + 8, y + 60), "ABSENT", fill=(255, 80, 80), font=police)
            continue
        with Image.open(chemin) as src:
            rgba = src.convert("RGBA")
        grand = rgba.resize((116, 116), Image.LANCZOS)
        image.paste(grand, (x + 12, y + 36), grand)
        petit = rgba.resize((34, 34), Image.LANCZOS)
        for j, fond in enumerate(((0x20, 0x20, 0x2a), (0xff, 0xf5, 0xd4))):
            bx, by = x + 150, y + 44 + j * 52
            dessin.rectangle((bx - 6, by - 6, bx + 40, by + 40), fill=fond)
            image.paste(petit, (bx, by), petit)
    sortie.parent.mkdir(parents=True, exist_ok=True)
    image.save(sortie)
    return sortie


def lire_especes(racine: Path = RACINE) -> dict:
    return json.loads((racine / "donnees" / "especes.json").read_text("utf-8"))


def ecrire_especes(donnees: dict, racine: Path = RACINE) -> None:
    chemin = racine / "donnees" / "especes.json"
    chemin.write_text(json.dumps(donnees, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")


def nettoyer(ids: list[str], racine: Path = RACINE) -> int:
    donnees = lire_especes(racine)
    echecs = 0
    for espece in donnees["especes"]:
        if ids and espece["id"] not in ids:
            continue
        source = racine / "art" / "sources" / f"{espece['id']}.png"
        try:
            espece.update(nettoyer_espece(source, espece["id"], racine))
            print(f"{espece['id']}: ok")
        except (OSError, ValueError) as e:
            echecs += 1
            print(f"{espece['id']}: échec — {e}")
    ecrire_especes(donnees, racine)
    return 1 if echecs else 0


# --- Planche -----------------------------------------------------------------------------------------------------
PLANCHE_NOMS, PLANCHE_BARRE, PLANCHE_CASE, PLANCHE_ENTETE = 190, 120, 140, 28
PLANCHE_SPRITE, PLANCHE_EMOJI = 128, 48  # vue « en grand » et vue sur la barre des tâches


def police_planche(taille: int) -> ImageFont.FreeTypeFont:
    """La même police que le jeu, y compris pour les majuscules accentuées."""
    return ImageFont.truetype(str(RACINE / "assets/polices/NotoSansSC-Regular.otf"), taille)


def planche(racine: Path = RACINE, sortie: Path | None = None) -> Path:
    """Toutes les espèces : stade 1 et stade 2 sur une barre sombre à 48 px (la taille du jeu), puis stade 1 et ses 3
    variantes, stade 2 et les siennes, en grand (128 px), même réduction lissée pour toutes."""
    donnees = lire_especes(racine)
    especes = donnees["especes"]
    case = PLANCHE_CASE
    largeur, hauteur = PLANCHE_NOMS + PLANCHE_BARRE + 8 * case, PLANCHE_ENTETE + len(especes) * case
    image = Image.new("RGB", (largeur, hauteur), (0x7a, 0x80, 0x96))
    dessin = ImageDraw.Draw(image)
    police = police_planche(14)
    dessin.text((PLANCHE_NOMS + 6, 6), "barre 48 px", fill=(255, 255, 255), font=police)
    titres = ["stade 1", "rare 1", "rare 2", "brillante", "stade 2", "rare 1", "rare 2", "brillante"]
    x0 = PLANCHE_NOMS + PLANCHE_BARRE
    for k, titre in enumerate(titres):
        dessin.text((x0 + k * case + 6, 6), titre, fill=(255, 255, 255), font=police)

    def reduire(res: str, cote: int) -> Image.Image:
        with Image.open(vers_fichier(racine, res)) as sprite:
            return sprite.convert("RGBA").resize((cote, cote), Image.LANCZOS)

    for ligne, espece in enumerate(especes):
        y = PLANCHE_ENTETE + ligne * case
        dessin.text((8, y + 8), espece["noms"]["fr"], fill=(255, 255, 255), font=police)
        dessin.text((8, y + 28), espece["noms_stade2"]["fr"], fill=(235, 235, 245), font=police)
        dessin.text((8, y + 48), f"{espece['id']} · {espece['metier']}", fill=(220, 225, 235), font=police)
        bas = y + case - 6
        dessin.rectangle((PLANCHE_NOMS, bas - PLANCHE_EMOJI - 4, PLANCHE_NOMS + PLANCHE_BARRE - 8, bas),
                         fill=(0x20, 0x20, 0x28))
        for k, stade in enumerate(("stade1", "stade2")):
            emoji = reduire(espece["images"][stade], PLANCHE_EMOJI)
            image.paste(emoji, (PLANCHE_NOMS + 6 + k * (PLANCHE_EMOJI + 8), bas - PLANCHE_EMOJI), emoji)
        chemins = [espece["images"]["stade1"]] + [v["stade1"] for v in espece["variantes"]] \
            + [espece["images"]["stade2"]] + [v["stade2"] for v in espece["variantes"]]
        for k, res in enumerate(chemins):
            sprite = reduire(res, PLANCHE_SPRITE)
            image.paste(sprite, (x0 + k * case + (case - PLANCHE_SPRITE) // 2, bas - PLANCHE_SPRITE), sprite)
    sortie = sortie or (racine / "art" / "planche.png")
    sortie.parent.mkdir(parents=True, exist_ok=True)
    image.save(sortie)
    return sortie


# --- Contrôle des données ----------------------------------------------------------------------------------------
def controler_image(res: str, chemin: Path, stade: int) -> tuple[list[str], np.ndarray | None]:
    """Problèmes d'une image de créature (taille, transparence, cadrage) et ses pixels si elle est lisible."""
    with Image.open(chemin) as image:
        if image.size != (TAILLE, TAILLE):
            return [f"{res} : {image.size} au lieu de {TAILLE}²"], None
        if image.mode != "RGBA":
            return [f"{res} : mode {image.mode} au lieu de RGBA (fond transparent)"], None
        limites = image.getchannel("A").getbbox()
        pixels = np.asarray(image)
    alpha = pixels[..., 3]
    problemes = []
    bas = TAILLE - MARGE
    if alpha[:MARGE].any() or alpha[bas:].any() or alpha[:, :MARGE].any() or alpha[:, -MARGE:].any():
        problemes.append(f"{res} : dessin dans la marge de {MARGE} px (fond non transparent ou mauvais cadrage)")
    if not alpha[bas - 1].any():
        problemes.append(f"{res} : pieds hors de la ligne de base (ligne {bas - 1})")
    attendu = round((TAILLE - 2 * MARGE) * ECHELLE_STADE[stade])
    gauche, haut, droite, bas = limites or (0, 0, 0, 0)
    etendue = max(droite - gauche, bas - haut)
    if etendue != attendu:
        problemes.append(f"{res} : étendue visible de {etendue} px au lieu de {attendu} px au stade {stade}")
    return problemes, pixels


def verifier(racine: Path = RACINE, nombre: int = 40) -> list[str]:
    """Ce qui manque ou cloche dans especes.json, ses images et art/ressemblance.md ; liste vide = bon."""
    problemes = []
    try:
        donnees = lire_especes(racine)
    except (OSError, ValueError) as e:
        return [f"especes.json illisible : {e}"]
    especes = donnees.get("especes", [])
    if len(especes) != nombre:
        problemes.append(f"{len(especes)} espèces au lieu de {nombre}")
    ids = [e.get("id") for e in especes]
    if len(set(ids)) != len(ids):
        problemes.append("identifiants en double")
    ressemblance = racine / "art" / "ressemblance.md"
    texte_r = ressemblance.read_text("utf-8") if ressemblance.exists() else ""
    for e in especes:
        nom = e.get("id", "?")
        for champ in ("noms", "noms_stade2"):
            if any(not str(e.get(champ, {}).get(l, "")).strip() for l in ("en", "fr", "zh")):
                problemes.append(f"{nom} : {champ} incomplet (en/fr/zh)")
        if e.get("metier") not in donnees.get("metiers", METIERS):
            problemes.append(f"{nom} : métier inconnu {e.get('metier')!r}")
        if not re.search(rf"^## .*\b{re.escape(nom)}\b.*$(?s:.*?)^\*\*Avis\*\*", texte_r, re.M):
            problemes.append(f"{nom} : pas d'avis dans art/ressemblance.md")
        images, variantes = e.get("images") or {}, e.get("variantes") or []
        if [v.get("indice") for v in variantes] != [1, 2, 3] or [v.get("brillante") for v in variantes] != [False, False, True]:
            problemes.append(f"{nom} : variantes 1 à 3 attendues, troisième brillante")
        for stade in (1, 2):
            chemins = [images.get(f"stade{stade}")] + [v.get(f"stade{stade}") for v in variantes]
            vues = []
            for res in chemins:
                if not res or not vers_fichier(racine, res).exists():
                    problemes.append(f"{nom} : image absente {res!r}")
                    continue
                trouves, pixels = controler_image(res, vers_fichier(racine, res), stade)
                problemes += trouves
                if pixels is not None:
                    vues.append(pixels)
            if len(vues) == len(chemins) and any(ecart_moyen(vues[0], v) < ECART_MINIMAL for v in vues[1:]):
                problemes.append(f"{nom} stade {stade} : une variante identique à l'image normale")
    return problemes


# --- Génération par ChatGPT --------------------------------------------------------------------------------------
def texte_commun(fiche: Path = RACINE / "art" / "fiche-de-style.md", balise: str = "texte-commun") -> str:
    """Un texte commun des demandes, pris dans la fiche de style entre ses deux balises (`texte-commun` pour les
    créatures, `texte-icones` pour les icônes des compétences)."""
    m = re.search(rf"<!-- debut-{balise} -->\s*(.*?)\s*<!-- fin-{balise} -->", fiche.read_text("utf-8"), re.S)
    if not m:
        raise ValueError(f"texte commun « {balise} » introuvable dans {fiche}")
    return m.group(1).strip()


def demandes_especes(demandes: dict) -> dict[str, str]:
    """Les demandes des créatures dans art/demandes.json : une chaîne par espèce (ni `_lisez_moi`, ni la clé
    `competences` des icônes)."""
    return {k: v for k, v in demandes.items() if not k.startswith("_") and isinstance(v, str)}


def demande_complete(espece: str, demandes: dict, commun: str) -> str:
    """Texte commun + description de l'espèce ; refuse un nom de franchise dans la demande."""
    texte = f"{commun}\n\nThe species:\n{demandes[espece]}"
    if NOMS_INTERDITS.search(texte):
        raise ValueError(f"{espece} : la demande cite une franchise interdite")
    return texte


def generer(ids: list[str], racine: Path = RACINE) -> int:
    demandes = demandes_especes(json.loads((racine / "art" / "demandes.json").read_text("utf-8")))
    commun = texte_commun(racine / "art" / "fiche-de-style.md")
    (racine / "art" / "sources").mkdir(parents=True, exist_ok=True)
    echecs = 0
    for espece in ids or list(demandes):
        sortie = racine / "art" / "sources" / f"{espece}.png"
        code = demander_image(espece, demande_complete(espece, demandes, commun), sortie, "3:2")
        if code == 6:  # limite d'usage du compte ChatGPT : inutile d'insister
            return 6
        echecs += code != 0
    return 1 if echecs else 0


def demander_image(nom: str, texte: str, sortie: Path, ratio: str) -> int:
    """Une image à fond transparent demandée à ChatGPT (scripts/image-chatgpt.mjs, gratuit) ; rend son code."""
    cmd = ["node", str(SCRIPT_IMAGE), "--prompt", texte, "--sortie", str(sortie), "--fond", "transparent",
           "--ratio", ratio]
    r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    code = r.returncode if r.returncode or sortie.exists() else 4
    print(f"{nom}: {'ok' if code == 0 else f'échec {code}'} {r.stdout.strip()[:300]} {r.stderr.strip()[:300]}",
          flush=True)
    return code


# --- Icônes des compétences (art/fiche-de-style.md, « Icônes des compétences ») ---------------------------------
TAILLE_ICONE = 128  # côté de chaque icône du jeu, assets/competences/<id>.png
MARGE_ICONE = 3  # vide tout autour : le dessin tient dans le carré du milieu, son plus grand côté le touche
ORDRE_ICONES = ("a1", "a2", "p1", "p2", "p3")  # ordre de lecture d'une planche : attaques en haut, passifs en bas
GROUPE_ICONE = 0.006  # part du petit côté de la planche : deux taches plus proches font partie de la même icône
MINI_ICONE = 0.2  # part de la plus grande icône : une tache plus petite est un éclat ou une poussière, pas une icône
ATTACHE = 0.06  # part du petit côté : un éclat plus proche d'une icône lui est rattaché, sinon il tombe
DISQUE_COUVERT = 0.85  # part minimale du cercle inscrit couverte par un passif : son disque rond
RANGEE_SEULE = "Layout: exactly ONE icon, centered on a square transparent canvas, filling about 80% of it, not " \
               "touching the edge.\nNothing else in the picture."


def lire_competences(racine: Path = RACINE) -> dict[str, dict[str, str]]:
    """{espèce: {suffixe: id}} de donnees/competences.json (suffixes a1, a2, p1, p2, p3)."""
    donnees = json.loads((racine / "donnees" / "competences.json").read_text("utf-8"))
    return {espece: {f["id"].removeprefix(f"{espece}_"): f["id"] for f in fiche["competences"]}
            for espece, fiche in donnees["especes"].items()}


def demande_icones(cle: str, icones: dict, commun: str) -> str:
    """Texte commun des icônes + description d'une espèce (planche de 5) ou d'une seule icône (clé <espèce>_<suffixe>,
    dessinée seule au centre) ; refuse un nom de franchise."""
    if "_" in cle:
        commun = commun.split("\nLayout:")[0] + "\n" + RANGEE_SEULE
    texte = f"{commun}\n\n{icones[cle]}"
    if NOMS_INTERDITS.search(texte):
        raise ValueError(f"{cle} : la demande cite une franchise interdite")
    return texte


def generer_icones(cles: list[str], racine: Path = RACINE) -> int:
    """Planche de chaque espèce (ou icône seule) -> art/sources/competences/<clé>.png."""
    icones = {k: v for k, v in json.loads((racine / "art" / "demandes.json").read_text("utf-8"))["competences"].items()
              if not k.startswith("_")}
    commun = texte_commun(racine / "art" / "fiche-de-style.md", "texte-icones")
    dossier = racine / "art" / "sources" / "competences"
    dossier.mkdir(parents=True, exist_ok=True)
    echecs = 0
    for cle in cles or [k for k in icones if "_" not in k]:
        code = demander_image(cle, demande_icones(cle, icones, commun), dossier / f"{cle}.png",
                              "1:1" if "_" in cle else "3:2")
        if code == 6:
            return 6
        echecs += code != 0
    return 1 if echecs else 0


def boite(masque: np.ndarray) -> tuple[int, int, int, int]:
    """(haut, bas, gauche, droite) du dessin, bornes de fin exclues."""
    lignes, colonnes = np.flatnonzero(masque.any(1)), np.flatnonzero(masque.any(0))
    return int(lignes[0]), int(lignes[-1]) + 1, int(colonnes[0]), int(colonnes[-1]) + 1


def decouper_icones(rgba: np.ndarray, masque: np.ndarray, nombre: int) -> list[np.ndarray]:
    """Les `nombre` icônes d'une planche détourée, chacune seule sur une copie de l'image, dans l'ordre de lecture
    (rangée par rangée, de gauche à droite). Un éclat ou une étoile proche de son objet reste avec lui ; une
    poussière isolée tombe ; un autre compte que `nombre`, ou un dessin qui touche le bord, est refusé."""
    if masque[[0, -1]].any() or masque[:, [0, -1]].any():
        raise ValueError("une icône touche le bord de l'image : elle est peut-être coupée")
    rayon = max(2, round(GROUPE_ICONE * min(masque.shape)))
    proches = ndimage.distance_transform_edt(~masque) <= rayon
    # Une ligne ou une colonne vide de bout en bout sépare toujours deux icônes, même si leurs zones se frôlent.
    proches[~masque.any(1)] = False
    proches[:, ~masque.any(0)] = False
    etiquettes, n = ndimage.label(proches, structure=np.ones((3, 3)))  # zones élargies : bords lissés compris
    surfaces = ndimage.sum(masque, etiquettes, range(1, n + 1)) if n else np.zeros(0)
    gardees = [k + 1 for k in range(n) if surfaces[k] >= MINI_ICONE * surfaces.max()]
    if len(gardees) != nombre:
        raise ValueError(f"{len(gardees)} icônes trouvées au lieu de {nombre}")
    # Une étoile ou un élan détaché de son objet rejoint l'icône la plus proche ; plus loin, c'est une poussière.
    distances = np.stack([ndimage.distance_transform_edt(etiquettes != k) for k in gardees])
    for k in (k + 1 for k in range(n) if k + 1 not in gardees):
        tache = etiquettes == k
        loin = distances[:, tache].min(1)
        etiquettes[tache] = gardees[int(loin.argmin())] if loin.min() <= ATTACHE * min(masque.shape) else 0
    boites = {k: boite(etiquettes == k) for k in gardees}
    hauteur = float(np.median([b[1] - b[0] for b in boites.values()]))
    rangees: list[list[int]] = []
    for k in sorted(gardees, key=lambda k: (boites[k][0] + boites[k][1]) / 2):
        milieu = (boites[k][0] + boites[k][1]) / 2
        if rangees and milieu - (boites[rangees[-1][0]][0] + boites[rangees[-1][0]][1]) / 2 < hauteur / 2:
            rangees[-1].append(k)
        else:
            rangees.append([k])
    parts = []
    for rangee in rangees:
        for k in sorted(rangee, key=lambda k: boites[k][2]):
            part = rgba.copy()
            part[etiquettes != k] = 0
            parts.append(part)
    return parts


def cadrer_icone(rgba: np.ndarray, taille: int = TAILLE_ICONE, marge: int = MARGE_ICONE) -> np.ndarray:
    """Une icône détourée -> carré taille² RGBA : réduite en douceur pour que son plus grand côté remplisse le carré
    du milieu (même marge, même taille pour toutes), centrée ; aucune couleur sous la transparence."""
    plein = rgba[..., 3] > 0
    if not plein.any():
        raise ValueError("icône vide")
    haut, bas, gauche, droite = boite(plein)
    morceau = rgba[haut:bas, gauche:droite]
    h, w = morceau.shape[:2]
    echelle = (taille - 2 * marge) / max(w, h)
    wc, hc = max(1, round(w * echelle)), max(1, round(h * echelle))
    reduit = Image.fromarray(morceau, "RGBA").resize((wc, hc), Image.LANCZOS)
    toile = Image.new("RGBA", (taille, taille), (0, 0, 0, 0))
    toile.paste(reduit, ((taille - wc) // 2, (taille - hc) // 2))
    sortie = np.asarray(toile).copy()
    sortie[sortie[..., 3] == 0] = 0
    return sortie


def detourer_source(chemin: Path) -> tuple[np.ndarray, np.ndarray]:
    """Une source d'icônes détourée ; les petites taches restent : un éclat d'action n'est pas une poussière."""
    with Image.open(chemin) as image:
        return detourer(image, poussieres=0.0)


def nettoyer_icones(filtre: list[str], racine: Path = RACINE) -> int:
    """art/sources/competences/<espèce>.png (planche de 5) ou <id>.png (icône refaite seule, prioritaire) ->
    assets/competences/<id>.png, 128² RGBA. `filtre` : espèces ou ids (vide = toutes)."""
    sources, sortie = racine / "art" / "sources" / "competences", racine / "assets" / "competences"
    sortie.mkdir(parents=True, exist_ok=True)
    echecs = 0
    for espece, ids in lire_competences(racine).items():
        voulus = [i for i in ids.values() if not filtre or espece in filtre or i in filtre]
        icones: dict[str, np.ndarray] = {}
        planche_espece = sources / f"{espece}.png"
        if any(not (sources / f"{i}.png").exists() for i in voulus) and planche_espece.exists():
            try:
                parts = decouper_icones(*detourer_source(planche_espece), len(ORDRE_ICONES))
                icones = {ids[s]: p for s, p in zip(ORDRE_ICONES, parts)}
            except (OSError, ValueError) as e:
                print(f"{espece}: planche refusée — {e}")
        for i in voulus:
            try:
                if (sources / f"{i}.png").exists():
                    icones[i] = decouper_icones(*detourer_source(sources / f"{i}.png"), 1)[0]
                if i not in icones:
                    raise ValueError("ni planche découpée ni source seule")
                Image.fromarray(cadrer_icone(icones[i]), "RGBA").save(sortie / f"{i}.png")
                print(f"{i}: ok")
            except (OSError, ValueError) as e:
                echecs += 1
                print(f"{i}: échec — {e}")
    return 1 if echecs else 0


def disque_couvert(alpha: np.ndarray) -> float:
    """Part du cercle inscrit dans la boîte du dessin qui est opaque : ~1 pour un passif posé sur son disque rond."""
    haut, bas, gauche, droite = boite(alpha >= 128)
    cy, cx, r = (haut + bas - 1) / 2, (gauche + droite - 1) / 2, min(bas - haut, droite - gauche) / 2
    yy, xx = np.mgrid[:alpha.shape[0], :alpha.shape[1]]
    cercle = (yy - cy) ** 2 + (xx - cx) ** 2 <= (r * 0.95) ** 2
    return float((alpha[cercle] >= 128).mean())


def verifier_fichiers(dossier: Path, attendus: set[Path]) -> list[str]:
    """Contrôle du catalogue complet, en plus du cadrage de chaque fichier."""
    presents = set(dossier.rglob("*.png"))
    problemes = [f"{p} : PNG inattendu" for p in sorted(presents - attendus)]
    problemes += [f"{p} : PNG manquant" for p in sorted(attendus - presents)]
    empreintes = {}
    for p in sorted(presents & attendus):
        with Image.open(p) as image:
            signature = hashlib.sha256(image.tobytes()).digest()
        if signature in empreintes:
            problemes.append(f"{p} : mêmes pixels que {empreintes[signature]}")
        empreintes[signature] = p
    return problemes


def verifier_icones(racine: Path = RACINE) -> list[str]:
    """Ce qui manque ou cloche dans assets/competences : une icône par id, 128² RGBA, fond transparent, même cadrage,
    disque rond sous chaque passif ; liste vide = bon."""
    problemes = []
    utile = TAILLE_ICONE - 2 * MARGE_ICONE
    for ids in lire_competences(racine).values():
        for suffixe, i in ids.items():
            chemin = racine / "assets" / "competences" / f"{i}.png"
            if not chemin.exists():
                problemes.append(f"{i} : icône absente")
                continue
            with Image.open(chemin) as image:
                if image.size != (TAILLE_ICONE, TAILLE_ICONE) or image.mode != "RGBA":
                    problemes.append(f"{i} : {image.size} {image.mode} au lieu de {TAILLE_ICONE}² RGBA")
                    continue
                alpha = np.asarray(image)[..., 3]
            m = MARGE_ICONE
            if alpha[:m].any() or alpha[-m:].any() or alpha[:, :m].any() or alpha[:, -m:].any():
                problemes.append(f"{i} : dessin dans la marge (fond non transparent ou mauvais cadrage)")
                continue
            haut, bas, gauche, droite = boite(alpha > 0)
            if max(bas - haut, droite - gauche) < utile - 1:
                problemes.append(f"{i} : dessin de {max(bas - haut, droite - gauche)} px au lieu de {utile}")
            if suffixe.startswith("p") and disque_couvert(alpha) < DISQUE_COUVERT:
                problemes.append(f"{i} : passif sans disque rond ({disque_couvert(alpha):.0%} du cercle couvert)")
    return problemes


PLANCHE_ICONE_NOMS, PLANCHE_ICONE_CASE, PLANCHE_ICONE_HAUT, PLANCHE_ICONE_PETITE = 150, 236, 168, 40


def planche_icones(sortie: Path, filtre: list[str] | None = None, racine: Path = RACINE) -> Path:
    """Les icônes de chaque espèce (une ligne par espèce) : en grand à 128 px sur gris, et à 40 px (la taille de la
    fiche du Mon) sur fond sombre et sur fond clair, même réduction lissée que le jeu."""
    competences = {e: ids for e, ids in lire_competences(racine).items() if not filtre or e in filtre}
    noms = json.loads((racine / "donnees" / "competences.json").read_text("utf-8"))["especes"]
    case, haut = PLANCHE_ICONE_CASE, PLANCHE_ICONE_HAUT
    image = Image.new("RGB", (PLANCHE_ICONE_NOMS + len(ORDRE_ICONES) * case, len(competences) * haut),
                      (0x7a, 0x80, 0x96))
    dessin = ImageDraw.Draw(image)
    police = police_planche(13)
    petite = PLANCHE_ICONE_PETITE
    for ligne, (espece, ids) in enumerate(competences.items()):
        y = ligne * haut
        dessin.line((0, y, image.width, y), fill=(0x5a, 0x60, 0x76))
        dessin.text((8, y + 8), espece, fill=(255, 255, 255), font=police)
        fiches = {f["id"]: f for f in noms[espece]["competences"]}
        for k, suffixe in enumerate(ORDRE_ICONES):
            i, x = ids[suffixe], PLANCHE_ICONE_NOMS + k * case
            dessin.text((x + 4, y + 4), f"{suffixe} {fiches[i]['noms']['en']}"[:30], fill=(255, 255, 255),
                        font=police)
            chemin = racine / "assets" / "competences" / f"{i}.png"
            if not chemin.exists():
                dessin.text((x + 4, y + 60), "ABSENTE", fill=(255, 80, 80), font=police)
                continue
            with Image.open(chemin) as source:
                icone = source.convert("RGBA")
            image.paste(icone, (x + 4, y + 26), icone)
            mini = icone.resize((petite, petite), Image.LANCZOS)
            for j, fond in enumerate(((0x20, 0x20, 0x2a), (0xec, 0xea, 0xf2))):
                bx, by = x + 140, y + 30 + j * (petite + 14)
                dessin.rectangle((bx - 6, by - 6, bx + petite + 6, by + petite + 6), fill=fond)
                image.paste(mini, (bx, by), mini)
    sortie.parent.mkdir(parents=True, exist_ok=True)
    image.save(sortie)
    return sortie


def principal(argv: list[str]) -> int:
    commande, ids = (argv[0], argv[1:]) if argv else ("", [])
    if commande == "generer":
        return generer(ids)
    if commande == "nettoyer":
        return nettoyer(ids)
    if commande == "variantes":
        return variantes(ids)
    if commande == "variantes-stade2":
        return variantes_stade2(ids)
    if commande == "nettoyer-stade2" and ids:
        dossier = Path(ids[0])
        cibles = ids[1:] or [e["id"] for e in lire_especes()["especes"]]
        echecs = 0
        for nom in cibles:
            try:
                nettoyer_stade2_fichier(dossier / f"{nom}.png", nom)
                print(f"{nom} stade2: ok")
            except (OSError, ValueError) as e:
                echecs += 1
                print(f"{nom} stade2: échec — {e}")
        return 1 if echecs else 0
    if commande == "nettoyer-equipements" and ids:
        dossier = Path(ids[0])
        cibles = ids[1:] or [n for n in EQUIPEMENTS_PEINTS if n not in ("brassard", "casque")]
        echecs = 0
        for nom in cibles:
            try:
                nettoyer_equipement(dossier / f"{nom}.png", RACINE / "assets" / "caravane" / f"{nom}.png")
                print(f"{nom}: ok")
            except (OSError, ValueError) as e:
                echecs += 1
                print(f"{nom}: échec — {e}")
        return 1 if echecs else 0
    if commande == "planche":
        print(planche(sortie=Path(ids[0]) if ids else None))
        return 0
    if commande == "planche-equipements" and ids:
        print(planche_equipements(Path(ids[0]), ids[1:] or None))
        return 0
    if commande == "verifier":
        problemes = verifier()
        if not problemes:
            dossier = RACINE / "assets/creatures"
            attendus = {dossier / e["id"] / f"stade{stade}{suffixe}.png" for e in lire_especes()["especes"]
                        for stade in (1, 2) for suffixe in ("", "-v1", "-v2", "-v3")}
            problemes += verifier_fichiers(dossier, attendus)
        print("\n".join(problemes) or "tout est en ordre")
        return 1 if problemes else 0
    if commande == "verifier-eclat":
        problemes = verifier_eclat()
        print("\n".join(problemes) or "éclat des rares en ordre")
        return 1 if problemes else 0
    if commande == "generer-icones":
        return generer_icones(ids)
    if commande == "nettoyer-icones":
        return nettoyer_icones(ids)
    if commande == "planche-icones" and ids:
        print(planche_icones(Path(ids[0]), ids[1:]))
        return 0
    if commande == "verifier-icones":
        problemes = verifier_icones()
        dossier = RACINE / "assets/competences"
        attendus = {dossier / f"{e['id']}_{s}.png" for e in lire_especes()["especes"] for s in ORDRE_ICONES}
        if len(attendus) != 200 or {dossier / f"{i}.png" for ids in lire_competences().values()
                                    for i in ids.values()} != attendus:
            problemes.append("200 compétences attendues, cinq par espèce")
        problemes += verifier_fichiers(dossier, attendus)
        print("\n".join(problemes) or "les icônes sont en ordre")
        return 1 if problemes else 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(principal(sys.argv[1:]))
