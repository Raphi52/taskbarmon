"""Fabrique d'images du jeu : les Mons (3D cartoon à contour noir), les icônes des compétences, l'équipement peint.

Mode d'emploi des Mons : outils-art/LISEZMOI.md. Commandes, depuis la racine du dépôt :
  python outils-art/chaine.py mons <demandes.json> [id|id-stade...] [--refaire]
                                                 demande à ChatGPT les dessins manquants, les contrôle, écrit les images
                                                 du jeu et leurs rares, puis la planche art/planches/<demandes>.jpg
  python outils-art/chaine.py planche <jpg> [id...]   la planche de contrôle des Mons déjà dans le jeu
  python outils-art/chaine.py verifier           contrôle especes.json, ses images et art/ressemblance.md (0 = bon)

Icônes des compétences (donnees/competences.json, 5 par espèce) :
  python outils-art/chaine.py generer-icones [clé...]       planche de chaque espèce (ou icône seule <id>) demandée à
                                                           ChatGPT -> art/sources/competences/<clé>.png
  python outils-art/chaine.py nettoyer-icones [espèce|id...] découpe, détoure, cadre -> assets/competences/<id>.png 128²
  python outils-art/chaine.py planche-icones <png> [espèce...] les icônes à 128 et 40 px, pour les relire
  python outils-art/chaine.py verifier-icones               une icône par id, 128² RGBA, fond transparent, même
                                                           cadrage, disque rond sous chaque passif (0 = bon)

Équipement peint : nettoyer-equipements <dossier> [nom...] · planche-equipements <png> [nom...]
La génération passe par ChatGPT (scripts/image-chatgpt.mjs d'Autowin) ; jamais par generer-image.mjs, payant.
"""
from __future__ import annotations

import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import threading
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

RACINE = Path(__file__).resolve().parent.parent
SCRIPT_IMAGE = Path(os.environ.get("IMAGE_CHATGPT", r"D:\AutoWinOS\scripts\image-chatgpt.mjs"))
NOMS_INTERDITS = re.compile(r"pok[eé]mon|pok[eé][ -]?balls?|palworld|digimon|pikachu|\bpals?\b", re.IGNORECASE)
METIERS = ["mine", "ferme", "atelier", "cuisine"]

# --- Cadrage (outils-art/LISEZMOI.md) -------------------------------------------------------------
TAILLE = 512  # côté de chaque image de créature
MARGE = 8  # vide tout autour ; les pieds se posent sur la ligne TAILLE - MARGE
ECHELLE_STADE = {1: 0.8, 2: 1.0}  # part de la case occupée : le stade 2 paraît plus grand
SEUIL_ALPHA = 8  # sous ce seuil, un voile de transparence venu de l'outil d'image compte comme vide

# --- Contrôle d'une source -----------------------------------------------------------------------------------------
POUSSIERE = 0.0002  # part du dessin : une tache détachée plus petite est effacée, une plus grande est un morceau flottant
JOINT = 3  # px de la source : deux parties plus proches ne font qu'une (moustache dont la racine s'affine)
COUPE_DROITE = 0.12  # part du dessin : un bout du dessin plat sur plus que ça a été coupé (le bas, lui, repose au sol)
ENCRE = 90  # luminance (0-255) : en dessous, le bord du dessin est un trait noir
BORD_CLAIR = 0.05  # part maximale du bord sans trait noir

# --- Variantes rares (outils-art/LISEZMOI.md) ---------------------------------------------------------------------
NOIR = (0.10, 0.20)  # clarté (V) : en dessous, contour et pupilles, jamais touchés ; au-dessus, la couleur
PALE_S, PALE_V = 0.18, 0.70  # saturation basse et clarté haute : un corps blanc ou gris clair
TEINTE_PROCHE = (20.0, 36.0)  # écart de teinte (°) au corps : changé en plein, puis de moins en moins, puis plus du tout
OR, PLATINE = 46.0, 212.0
DORE = (30.0, 60.0)  # un corps ou une rare déjà dans ces teintes fait une brillante platine plutôt qu'or
TEINTES_PALE = (205.0, 335.0)  # un corps blanc est teinté bleu puis rose
MODELE = 0.42  # contraste gardé, au moins, entre les ombres et les reflets d'un corps sombre éclairci
CREME = 30.0  # teinte (°) des ventres et des ventouses
CORPS_SOMBRE, GRAIN = 0.40, 2.0  # clarté sous laquelle un corps se confond avec le trait ; px de voisinage pour le lire
CLARTE_RARE, CLARTE_OR, SATURATION_RARE = 0.80, 0.94, 0.84  # la couleur moyenne du corps d'une rare : franche, jamais ternie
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


def adoucir_bord(rgba: np.ndarray) -> np.ndarray:
    """Le bord d'un dessin détouré, sans ombre ni liseré : un voile à demi transparent loin du dessin opaque (ombre au
    sol, halo) tombe, et un pixel du bord plus clair que le trait noir juste derrière lui en prend la couleur."""
    rgba = rgba.copy()
    alpha = rgba[..., 3]
    opaque = alpha >= 230
    voile = (alpha > 0) & (ndimage.distance_transform_edt(~opaque) > 3)
    etiquettes, _ = ndimage.label(voile | (alpha == 0))
    dehors = np.unique(etiquettes[alpha == 0])  # un vitrail entouré de dessin, lui, garde sa transparence
    rgba[voile & np.isin(etiquettes, dehors[dehors > 0])] = 0
    dessin = rgba[..., 3] > 0
    plein = np.pad(rgba[..., 3] >= 128, 1)  # mesuré depuis le dessin : un reste d'ombre collé à lui n'en fait pas partie
    ys, xs = np.nonzero(dessin & (ndimage.distance_transform_edt(plein)[1:-1, 1:-1] <= 3))
    clair = rgba[..., :3].astype(int) @ [299, 587, 114] // 1000
    choix, meilleur = np.stack([ys, xs]), clair[ys, xs].copy()
    for dy in range(-3, 4):
        for dx in range(-3, 4):
            y, x = np.clip(ys + dy, 0, dessin.shape[0] - 1), np.clip(xs + dx, 0, dessin.shape[1] - 1)
            mieux = (rgba[y, x, 3] >= 230) & (clair[y, x] < meilleur - 12)
            choix[:, mieux], meilleur[mieux] = np.stack([y, x])[:, mieux], clair[y, x][mieux]
    rgba[ys, xs, :3] = rgba[choix[0], choix[1], :3]
    return rgba


def controler_source(rgba: np.ndarray, flottants: int = 0) -> np.ndarray:
    """Le dessin détouré sans ses poussières, ou ValueError qui dit pourquoi il est refusé : touche un bord, coupé net,
    trop petit, plus de `flottants` morceaux détachés, bord sans trait noir."""
    plein = rgba[..., 3] >= 128
    if not plein.any():
        raise ValueError("image vide")
    if plein[:2].any() or plein[-2:].any() or plein[:, :2].any() or plein[:, -2:].any():
        raise ValueError("le dessin touche un bord de l'image : il est peut-être coupé")
    joints = ndimage.distance_transform_edt(~plein) <= JOINT / 2
    etiquettes, n = ndimage.label(joints, structure=np.ones((3, 3)))
    surfaces = ndimage.sum(plein, etiquettes, range(1, n + 1))
    morceaux = np.flatnonzero(surfaces >= POUSSIERE * plein.sum()) + 1
    if len(morceaux) - 1 > flottants:
        raise ValueError(f"{len(morceaux) - 1} morceau(x) flottant(s) au lieu de {flottants} au plus")
    propre = rgba.copy()
    propre[~ndimage.binary_dilation(np.isin(etiquettes, morceaux), iterations=2)] = 0
    plein = propre[..., 3] >= 128
    haut, bas, gauche, droite = boite(plein)
    cote = max(bas - haut, droite - gauche)
    if cote < TAILLE - 2 * MARGE:
        raise ValueError(f"dessin de {cote} px : trop petit pour {TAILLE} px")
    for nom, ligne in (("haut", plein[haut]), ("gauche", plein[:, gauche]), ("droite", plein[:, droite - 1])):
        if ligne.sum() > COUPE_DROITE * cote:
            raise ValueError(f"le dessin est coupé net à {nom}")
    ys, xs = np.nonzero(plein & (ndimage.distance_transform_edt(plein) <= 3))
    clair = (propre[ys, xs, :3].astype(int) @ [299, 587, 114] // 1000 > ENCRE).mean()
    if clair > BORD_CLAIR:
        raise ValueError(f"bord sans trait noir ou liseré clair sur {clair:.0%} du contour")
    return propre


# --- Cadrage -----------------------------------------------------------------------------------------------------
def cadrer(rgba: np.ndarray, stade: int, taille: int = TAILLE, marge: int = MARGE) -> np.ndarray:
    """Une créature détourée -> carré taille² RGBA : réduite (ou agrandie) en douceur pour tenir dans la part de la
    case de son stade, pieds sur la ligne de base, centrée en largeur ; aucune couleur sous la transparence."""
    plein = rgba[..., 3] >= SEUIL_ALPHA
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
def analyser_corps(rgba: np.ndarray, reglages: dict | None = None) -> dict:
    """La couleur du corps et celles de ses rares. Teinte = celle qui couvre le plus du Mon, contour noir et gris mis à
    part ; None pour un corps blanc. `reglages` : clés facultatives d'une demande (`teinte_corps`, `tolerance`,
    `rares`), pour un Mon dont la bonne couleur n'est pas la plus étendue."""
    reglages = reglages or {}
    h, s, v = rgb_vers_hsv(rgba[..., :3].astype(np.float32) / 255.0)
    utile = (rgba[..., 3] >= 128) & (v >= NOIR[1])
    pale = utile & (s < PALE_S) & (v >= PALE_V)
    colore = utile & (s >= 0.35)
    teinte = reglages.get("teinte_corps")
    if teinte is None and pale.sum() <= colore.sum():
        if not colore.any():
            raise ValueError("ni couleur ni blanc : corps introuvable")
        histo = np.bincount((h[colore] // 10).astype(int) % 36, minlength=36).astype(float)
        pic = (np.argmax(histo + 0.5 * (np.roll(histo, 1) + np.roll(histo, -1))) * 10 + 5) % 360
        angles = np.radians(h[colore & (np.abs(ecart(h, pic)) <= TEINTE_PROCHE[0])])
        teinte = float(np.degrees(np.arctan2(np.sin(angles).mean(), np.cos(angles).mean())) % 360)
    rares = reglages.get("rares") or (TEINTES_PALE if teinte is None else [(teinte + d) % 360 for d in (120, 240)])
    return {"teinte": teinte, "tolerance": reglages.get("tolerance", TEINTE_PROCHE), "rares": list(rares)}


def nom_variante(corps: dict, rang: int) -> str:
    """Nom de la teinte de la variante `rang` (1, 2 : teintes rares ; 3 : brillante), écrit dans especes.json."""
    if rang < 3:
        return nom_teinte(corps["rares"][rang - 1])
    jaunes = [t for t in (corps["teinte"], *corps["rares"]) if t is not None and DORE[0] <= t <= DORE[1]]
    return "platine" if jaunes else "or"


def poids_corps(rgba: np.ndarray, corps: dict, h: np.ndarray, s: np.ndarray, v: np.ndarray) -> np.ndarray:
    """0-1 par pixel : à quel point il appartient au corps (1 = corps, 0 = contour, yeux, métal, autre couleur)."""
    if corps["teinte"] is not None:
        def part(h: np.ndarray, s: np.ndarray, v: np.ndarray, noir: tuple[float, float]) -> np.ndarray:
            proche = 1 - rampe(np.abs(ecart(h, corps["teinte"])), *corps["tolerance"])
            # Un poil crème a la teinte d'un corps chaud, en bien moins vif : lui ne change pas.
            vif = (0.32, 0.48) if abs(ecart(CREME, corps["teinte"])) <= corps["tolerance"][1] else (0.12, 0.30)
            return proche * rampe(s, *vif) * rampe(v, *noir) * (rgba[..., 3] > 0)

        poids = part(h, s, v, NOIR)
        coeur = poids > 0.6
        clarte = float(np.median(v[coeur])) if coeur.any() else 1.0
        if clarte > CORPS_SOMBRE:
            return poids
        # Un corps bleu nuit descend presque aussi bas que le trait : son seuil aussi. Dans ces ombres la teinte n'est
        # que du grain ; lue sur un voisinage, elle ne change plus d'un point à l'autre.
        plein = (rgba[..., 3] > 0).astype(np.float32)
        somme = np.maximum(ndimage.gaussian_filter(plein, GRAIN), 1e-3)
        flou = [ndimage.gaussian_filter(rgba[..., k] / 255.0 * plein, GRAIN) / somme for k in range(3)]
        doux = part(*rgb_vers_hsv(np.stack(flou, -1)), (0.05, 0.13))
        return np.maximum(poids, doux * rampe(v, 0.015, 0.06))
    # Corps blanc : la ou les grandes taches blanches seulement ; le blanc des yeux, petit et cerné, ne bouge pas.
    dur = (rgba[..., 3] >= 128) & (s < PALE_S - 0.02) & (v >= PALE_V)
    etiquettes, n = ndimage.label(dur, structure=np.ones((3, 3)))
    if n == 0:
        return np.zeros(s.shape, np.float32)
    surfaces = ndimage.sum(dur, etiquettes, range(1, n + 1))
    grandes = np.isin(etiquettes, np.flatnonzero(surfaces >= 0.25 * surfaces.max()) + 1)
    grandes = ndimage.binary_dilation(grandes, np.ones((3, 3), bool), iterations=2)
    return grandes * (1 - rampe(s, 0.10, PALE_S + 0.04)) * rampe(v, PALE_V - 0.1, PALE_V + 0.05)


def variante(rgba: np.ndarray, corps: dict, rang: int, proteger: list | None = None) -> np.ndarray:
    """La variante `rang` d'un dessin : le corps change de teinte (3 = or, ou platine), son modelé reste. Un corps sombre
    est éclairci pour que la rare brille. Contour noir, yeux, métal et silhouette ne bougent pas. `proteger` :
    rectangles [gauche, haut, droite, bas] en parts de l'image à laisser tels quels (yeux de la couleur du corps)."""
    rgb = rgba[..., :3].astype(np.float32) / 255.0
    h, s, v = rgb_vers_hsv(rgb)
    poids = poids_corps(rgba, corps, h, s, v)
    for g, ht, d, b in proteger or []:
        cote = rgba.shape[0]
        poids[round(ht * cote):round(b * cote), round(g * cote):round(d * cote)] = 0
    touche = poids > 0
    nom = nom_variante(corps, rang)
    h, s, v, p = h[touche], s[touche], v[touche], poids[touche, None]
    cible = {"or": OR, "platine": PLATINE}.get(nom, corps["rares"][min(rang, 2) - 1])
    if corps["teinte"] is None:
        neuf_h, neuf_s, neuf_v = np.full_like(h, cible), np.clip(s + (0.55 if nom != "platine" else 0.12), 0, 0.9), v
    else:
        coeur = p[:, 0] > 0.6
        v_moyen, s_moyen = np.median(v[coeur]), np.median(s[coeur])
        # Une seule courbe pour tout le corps : ses ombres et ses reflets gardent leur ordre.
        clarte = CLARTE_OR if nom == "or" else CLARTE_RARE
        if v_moyen >= clarte:
            neuf_v = v
        else:
            pente = max(MODELE, np.log(clarte) / np.log(v_moyen))
            neuf_v = np.minimum(clarte * (v / v_moyen) ** pente, 1.0)
        neuf_s = np.clip(SATURATION_RARE * (s / s_moyen) ** 0.8, 0, 0.95)
        neuf_h = cible + 0.4 * ecart(h, corps["teinte"])
        if nom == "or":
            neuf_h = cible - 45 * (1 - neuf_v)  # l'or tire vers l'ambre dans ses ombres, jamais vers le kaki
        elif nom == "platine":
            neuf_s, neuf_v = 0.22 * neuf_s, np.clip(0.12 + 0.95 * neuf_v, 0, 1)
    neuf = hsv_vers_rgb(neuf_h, neuf_s, neuf_v)
    sortie = rgba.copy()
    sortie[touche, :3] = np.clip(np.rint((rgb[touche] * (1 - p) + neuf * p) * 255), 0, 255).astype(np.uint8)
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


def nom_mon(demande: dict) -> str:
    return f"{demande['id']}-stade{demande['stade']}"


def fichier_source(demande: dict, racine: Path) -> Path:
    """Le dessin en haute définition, tel que ChatGPT l'a rendu."""
    return racine / "art" / "sources" / "mons" / f"{nom_mon(demande)}.png"


def preparer_source(chemin: Path, demande: dict) -> np.ndarray:
    """Le dessin d'une source : détouré, bord propre, contrôlé, tourné vers la droite. ValueError = refusé."""
    with Image.open(chemin) as image:
        rgba, _ = detourer(image, poussieres=0.0)
    rgba = controler_source(adoucir_bord(rgba), demande.get("flottants", 0))
    return rgba[:, ::-1].copy() if demande.get("miroir") else rgba


def traiter_espece(espece: str, demandes: list[dict], racine: Path = RACINE) -> dict:
    """Les sources d'une espèce -> ses images 512² et leurs rares ; rend les champs images/variantes de especes.json.
    Les deux stades partagent les teintes de leurs rares : celles du bébé, ou celles écrites dans une demande."""
    demandes = sorted(demandes, key=lambda d: d["stade"])
    images = {d["stade"]: cadrer(preparer_source(fichier_source(d, racine), d), d["stade"]) for d in demandes}
    premiere = demandes[0]
    rares = next((d["rares"] for d in demandes if "rares" in d), None) or analyser_corps(
        images[premiere["stade"]], premiere)["rares"]
    dossier = racine / "assets" / "creatures" / espece
    dossier.mkdir(parents=True, exist_ok=True)
    variantes = [{"indice": r, "brillante": r == 3} for r in (1, 2, 3)]
    for d in demandes:
        stade = f"stade{d['stade']}"
        corps = analyser_corps(images[d["stade"]], {**d, "rares": rares})
        for fiche in variantes:
            r = fiche["indice"]
            fiche.setdefault("teinte", nom_variante(corps, r))
            fiche[stade] = chemin_res(espece, f"{stade}-v{r}")
            peinte = variante(images[d["stade"]], corps, r, d.get("proteger"))
            Image.fromarray(peinte, "RGBA").save(vers_fichier(racine, fiche[stade]))
        Image.fromarray(images[d["stade"]], "RGBA").save(dossier / f"{stade}.png")
        for vieux in dossier.glob(f"{stade}*-nu.png*"):  # l'ancien dessin sans son chapeau, au profil d'avant
            vieux.unlink()
    return {"images": {f"stade{d['stade']}": chemin_res(espece, f"stade{d['stade']}") for d in demandes},
            "variantes": variantes}


def verifier_eclat(especes: list[dict], racine: Path = RACINE) -> list[str]:
    """Contrôle d'éclat des rares peintes (même mesure que tests/jeu/test_variantes_rares.gd)."""
    problemes = []
    for e in especes:
        nom = e["id"]
        for stade in (1, 2):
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


# --- Planche -----------------------------------------------------------------------------------------------------
PLANCHE_GRAND, PLANCHE_CASE, PLANCHE_BARRE, PLANCHE_ENTETE = 512, 300, 190, 30  # 512 px, rares, barre, titre
PLANCHE_PETIT = 40  # px : la taille d'un Mon sur la barre des tâches


def police_planche(taille: int) -> ImageFont.FreeTypeFont:
    """La même police que le jeu, y compris pour les majuscules accentuées."""
    return ImageFont.truetype(str(RACINE / "assets/polices/NotoSansSC-Regular.otf"), taille)


def planche(sortie: Path, mons: list[tuple[str, int]], racine: Path = RACINE) -> Path:
    """Une ligne par Mon (espèce, stade) : l'image à 512 px, sa silhouette noire, à 40 px sur une barre sombre et une
    claire (avec ses rares), puis ses trois rares."""
    fiches = {e["id"]: e for e in lire_especes(racine)["especes"]}
    haut = PLANCHE_GRAND + PLANCHE_ENTETE
    image = Image.new("RGB", (PLANCHE_GRAND + 4 * PLANCHE_CASE + PLANCHE_BARRE, len(mons) * haut), (0xB9, 0xC4, 0xD6))
    dessin, police = ImageDraw.Draw(image), police_planche(16)
    for ligne, (espece, stade) in enumerate(mons):
        y, bas = ligne * haut, (ligne + 1) * haut
        fiche, cle = fiches[espece], f"stade{stade}"
        nom = fiche["noms" if stade == 1 else "noms_stade2"]["en"]
        dessin.rectangle((0, y, image.width, y + PLANCHE_ENTETE), fill=(0x2B, 0x2E, 0x3E))
        dessin.text((8, y + 3), f"{espece} · {cle} · {nom}", fill="white", font=police)
        vues = []
        for res in [fiche["images"][cle]] + [v[cle] for v in fiche["variantes"]]:
            with Image.open(vers_fichier(racine, res)) as vue:
                vues.append(vue.convert("RGBA"))
        image.paste(vues[0], (0, y + PLANCHE_ENTETE), vues[0])
        ombre = Image.new("RGBA", vues[0].size, "black")
        ombre.putalpha(vues[0].getchannel("A"))
        for k, (titre, vue) in enumerate([("silhouette", ombre)] + [
                (f"rare {v['indice']} : {v['teinte']}", vue) for v, vue in zip(fiche["variantes"], vues[1:])]):
            x = PLANCHE_GRAND + k * PLANCHE_CASE
            vue = vue.resize((PLANCHE_CASE, PLANCHE_CASE), Image.LANCZOS)
            image.paste(vue, (x, bas - PLANCHE_CASE - 8), vue)
            dessin.text((x + 8, y + 3), titre, fill="white", font=police)
        x = PLANCHE_GRAND + 4 * PLANCHE_CASE
        for k, fond in enumerate(((0x1B, 0x1D, 0x26), (0xEE, 0xF1, 0xF7))):
            milieu = y + PLANCHE_ENTETE + 120 + k * 100
            dessin.rectangle((x, milieu, x + PLANCHE_BARRE, milieu + 48), fill=fond)
            for j, vue in enumerate([vues[0], ombre if k else vues[1], vues[2], vues[3]]):
                petit = vue.resize((PLANCHE_PETIT, PLANCHE_PETIT), Image.LANCZOS)
                image.paste(petit, (x + 6 + j * (PLANCHE_PETIT + 5), milieu + 4), petit)
        dessin.text((x + 8, y + 3), "barre, 40 px", fill="white", font=police)
    sortie.parent.mkdir(parents=True, exist_ok=True)
    image.save(sortie, quality=90)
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


# --- Les Mons, d'un fichier de demandes au jeu --------------------------------------------------------------------
CLES_DEMANDE = {"id", "stade", "description", "reference", "source", "miroir", "flottants", "teinte_corps", "tolerance",
                "rares", "proteger"}
VUE = ("Full body, three-quarter view, body and face turned toward the RIGHT edge of the picture, both eyes visible. "
       "One single creature, every part attached to it, nothing floating around it, not touching any edge. It must stay "
       "recognisable by its silhouette alone when shrunk to 40 pixels.")
ESSAIS = 3  # dessins demandés au plus pour un Mon : un refusé est redemandé
ENSEMBLE = 2  # demandes à ChatGPT en même temps : le compte est partagé
LIMITE_CHATGPT = 6  # code de image-chatgpt.mjs : limite d'usage du compte atteinte


def texte_de_rendu(racine: Path = RACINE) -> str:
    """Le texte de rendu commun : la citation de art/direction-artistique.md, sa seule source."""
    lignes = (racine / "art" / "direction-artistique.md").read_text("utf-8").splitlines()
    texte = " ".join(l[1:].strip() for l in lignes if l.startswith(">"))
    if "outline" not in texte:
        raise ValueError("texte de rendu introuvable dans art/direction-artistique.md")
    return texte


def lire_demandes(fichier: Path, racine: Path = RACINE) -> list[dict]:
    """Les demandes d'un fichier, contrôlées avant toute image : espèce connue, une seule par stade, une source ou une
    référence qui existe, aucune clé inconnue, aucun nom de franchise."""
    demandes = json.loads(fichier.read_text("utf-8"))["mons"]
    connues = {e["id"] for e in lire_especes(racine)["especes"]}
    a_venir = {fichier_source(d, racine) for d in demandes}  # un bébé peut suivre un adulte du même fichier
    vues = set()
    for d in demandes:
        nom = nom_mon(d)
        image = d.get("source") or d.get("reference")
        defauts = [f"clé inconnue {c}" for c in sorted(set(d) - CLES_DEMANDE)]
        defauts += ["espèce inconnue"] * (d["id"] not in connues) + ["stade 1 ou 2 attendu"] * (d["stade"] not in (1, 2))
        defauts += ["demandé deux fois"] * (nom in vues) + ["description vide"] * (not d.get("description", "").strip())
        defauts += [f"image absente : {image}"] * (
            not image or not ((racine / image).is_file() or racine / image in a_venir - {fichier_source(d, racine)}))
        defauts += ["la demande cite une franchise interdite"] * bool(NOMS_INTERDITS.search(d.get("description", "")))
        if defauts:
            raise ValueError(f"{nom} : {', '.join(defauts)}")
        vues.add(nom)
    return demandes


def obtenir_source(demande: dict, racine: Path, refaire: bool = False) -> int:
    """La source d'un Mon, déjà là (on reprend où on s'était arrêté), copiée, ou dessinée par ChatGPT. Un dessin refusé
    part dans .autowin-tmp/refusees/ et est redemandé. 0 = bonne source en place."""
    nom, chemin = nom_mon(demande), fichier_source(demande, racine)
    chemin.parent.mkdir(parents=True, exist_ok=True)

    def ecarter(motif: str) -> None:
        refusees = racine / ".autowin-tmp" / "refusees"
        refusees.mkdir(parents=True, exist_ok=True)
        rang = len(list(refusees.glob(f"{nom}-*.png"))) + 1
        shutil.move(chemin, refusees / f"{nom}-{rang}.png")
        print(f"{nom}: {motif} -> .autowin-tmp/refusees/{nom}-{rang}.png", flush=True)

    if "source" in demande:
        shutil.copyfile(racine / demande["source"], chemin)
    elif refaire and chemin.exists():
        ecarter("à refaire")
    for essai in range(ESSAIS + 1):
        if chemin.exists():
            try:
                preparer_source(chemin, demande)
                print(f"{nom}: source bonne", flush=True)
                return 0
            except (OSError, ValueError) as motif:
                if "source" in demande:
                    print(f"{nom}: source refusée — {motif}", flush=True)
                    return 1
                ecarter(f"refusée — {motif}")
        if essai == ESSAIS:
            break
        texte = f"{demande['description']}\n\n{VUE}\n\n{texte_de_rendu(racine)}"
        code = demander_image(nom, texte, chemin, "1:1", racine / demande["reference"])
        if code:
            return code
    return 1


def mons(fichier: Path, filtre: list[str], refaire: bool = False, racine: Path = RACINE) -> int:
    """D'un fichier de demandes aux images du jeu et à leur planche. Relancer reprend : seuls les dessins manquants sont
    demandés. 0 = tout est en place ; 1 = au moins un Mon refusé ; 6 = limite de ChatGPT, à relancer plus tard."""
    toutes = lire_demandes(fichier, racine)
    choisies = [d for d in toutes if not filtre or d["id"] in filtre or nom_mon(d) in filtre]
    if not choisies:
        raise ValueError(f"aucune demande pour {', '.join(filtre)}")
    limite = threading.Event()

    def obtenir(demande: dict) -> int:
        if "source" not in demande and not (racine / demande["reference"]).is_file():
            print(f"{nom_mon(demande)}: attend {demande['reference']}", flush=True)
            return LIMITE_CHATGPT if limite.is_set() else 1
        a_dessiner = "source" not in demande and (refaire or not fichier_source(demande, racine).exists())
        if a_dessiner and limite.is_set():
            return LIMITE_CHATGPT
        code = obtenir_source(demande, racine, refaire)
        if code == LIMITE_CHATGPT:
            limite.set()
        return code

    # D'abord les Mons dont l'image de référence est là, puis ceux qui se dessinent d'après eux.
    prets = [d for d in choisies if (racine / (d.get("source") or d["reference"])).is_file()]
    with ThreadPoolExecutor(ENSEMBLE) as fils:
        codes = list(fils.map(obtenir, prets))
        codes += fils.map(obtenir, [d for d in choisies if d not in prets])
    especes = lire_especes(racine)
    faits, echecs = [], sum(c != 0 for c in codes)
    for fiche in especes["especes"]:
        nom = fiche["id"]
        if nom not in {d["id"] for d in choisies}:
            continue
        # Les deux stades ensemble, même si un seul est demandé : ils partagent leurs rares.
        paire = [d for d in toutes if d["id"] == nom]
        absents = [nom_mon(d) for d in paire if not fichier_source(d, racine).exists()]
        if absents or len(paire) != 2:
            echecs += not absents
            print(f"{nom}: en attente — {', '.join(absents) or 'il faut une demande par stade'}")
            continue
        try:
            fiche.update(traiter_espece(nom, paire, racine))
        except (OSError, ValueError) as motif:
            echecs += 1
            print(f"{nom}: échec — {motif}")
            continue
        problemes = verifier_eclat([fiche], racine)
        echecs += bool(problemes)
        print(f"{nom}: {'; '.join(problemes) or 'dans le jeu'}")
        faits += [(nom, 1), (nom, 2)]
    if faits:
        ecrire_especes(especes, racine)
        print(planche(racine / "art" / "planches" / f"{fichier.stem}.jpg", faits, racine))
    return LIMITE_CHATGPT if limite.is_set() else int(echecs > 0)


def demander_image(nom: str, texte: str, sortie: Path, ratio: str, reference: Path | None = None) -> int:
    """Une image à fond transparent demandée à ChatGPT (scripts/image-chatgpt.mjs, gratuit) ; rend son code."""
    cmd = ["node", str(SCRIPT_IMAGE), "--prompt", texte, "--sortie", str(sortie), "--fond", "transparent",
           "--ratio", ratio] + (["--reference", str(reference)] if reference else [])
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


def texte_icones(fiche: Path = RACINE / "art" / "fiche-de-style.md") -> str:
    """Le texte commun des demandes d'icônes, pris dans la fiche de style entre ses deux balises."""
    m = re.search(r"<!-- debut-texte-icones -->\s*(.*?)\s*<!-- fin-texte-icones -->", fiche.read_text("utf-8"), re.S)
    if not m:
        raise ValueError(f"texte commun des icônes introuvable dans {fiche}")
    return m.group(1).strip()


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
    commun = texte_icones(racine / "art" / "fiche-de-style.md")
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


def images_attendues(racine: Path = RACINE) -> set[Path]:
    """Quatre images par stade et par espèce. Un ancien dessin à grand chapeau en a quatre de plus, « -nu », sans lui :
    elles partent quand la commande « mons » le redessine."""
    attendus = set()
    for e in lire_especes(racine)["especes"]:
        dossier = racine / "assets/creatures" / e["id"]
        for stade in (1, 2):
            coiffe = (dossier / f"stade{stade}-nu.png").exists()
            attendus |= {dossier / f"stade{stade}{suffixe}{nu}.png" for suffixe in ("", "-v1", "-v2", "-v3")
                         for nu in (("", "-nu") if coiffe else ("",))}
    return attendus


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
    if commande == "mons" and ids:
        refaire = "--refaire" in ids
        fichier, *filtre = [i for i in ids if i != "--refaire"]
        try:
            return mons(Path(fichier).resolve(), filtre, refaire)
        except (OSError, KeyError, ValueError) as motif:
            print(f"demandes refusées — {motif}")
            return 2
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
    if commande == "planche" and ids:
        choix = [e["id"] for e in lire_especes()["especes"] if not ids[1:] or e["id"] in ids[1:]]
        print(planche(Path(ids[0]), [(i, stade) for i in choix for stade in (1, 2)]))
        return 0
    if commande == "planche-equipements" and ids:
        print(planche_equipements(Path(ids[0]), ids[1:] or None))
        return 0
    if commande == "verifier":
        problemes = verifier()
        if not problemes:
            problemes += verifier_fichiers(RACINE / "assets/creatures", images_attendues())
        print("\n".join(problemes) or "tout est en ordre")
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
