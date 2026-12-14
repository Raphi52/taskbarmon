"""Chaîne d'images des créatures (dessin lisse, 512 px) : demande à ChatGPT, nettoyage, variantes rares, planche.

Commandes (depuis la racine du dépôt) :
  python outils-art/chaine.py generer [id...]    demande l'image de chaque espèce à ChatGPT -> art/sources/<id>.png
  python outils-art/chaine.py nettoyer [id...]   art/sources/<id>.png -> assets/creatures/<id>/*.png (512² RGBA),
                                                 chemins et teintes dans donnees/especes.json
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
        return "platine" if dore else "or"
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


def variante(rgba: np.ndarray, corps: dict, rang: int) -> np.ndarray:
    """La variante `rang` d'une image lisse : 1, 2 = teinte du corps tournée de 120° / 240° (corps blanc : teinté bleu
    / rose) ; 3 = brillante, corps or et contour brun (platine si le corps est déjà doré). Même silhouette."""
    rgb = rgba[..., :3].astype(np.float32) / 255.0
    h, s, v = rgb_vers_hsv(rgb)
    poids = poids_corps(rgba, corps, h, s, v)
    nom = nom_variante(corps, rang)
    if rang in (1, 2):
        if corps["genre"] == "pale":
            neuf = hsv_vers_rgb(np.full_like(h, TEINTES_PALE[rang]), np.clip(s + 0.38, 0, 1), v)
        else:
            neuf = hsv_vers_rgb(h + 120 * rang, s, v)
    elif nom == "platine":
        neuf = hsv_vers_rgb(np.full_like(h, PLATINE), 0.10 + 0.15 * s, np.clip(0.25 + 0.8 * v, 0, 1))
    else:
        if corps["genre"] == "pale":
            neuf = hsv_vers_rgb(np.full_like(h, OR), np.full_like(s, 0.6), v * 0.98)
        else:
            neuf = hsv_vers_rgb(OR + 0.35 * ecart(h, corps["teinte"]), np.clip(0.45 + 0.5 * s, 0, 0.95),
                                np.clip(0.12 + 0.95 * v, 0, 1))
        # Contour et pupilles passent au brun : la brillante se reconnaît aussi à son trait.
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


def nettoyer_espece(source: Path, espece: str, racine: Path = RACINE) -> dict:
    """art/sources/<id>.png -> les 8 PNG 512² de l'espèce ; rend les champs images/variantes de especes.json."""
    with Image.open(source) as image:
        rgba, masque = detourer(image)
    stades = {stade: cadrer(part, stade) for stade, part in decouper(rgba, masque).items()}
    corps = analyser_corps(stades[1])  # celui du stade 1 vaut pour les deux : mêmes couleurs de corps
    dossier = racine / "assets" / "creatures" / espece
    dossier.mkdir(parents=True, exist_ok=True)
    images, variantes = {}, []
    for stade, image in stades.items():
        Image.fromarray(image, "RGBA").save(dossier / f"stade{stade}.png")
        images[f"stade{stade}"] = chemin_res(espece, f"stade{stade}")
    for rang in (1, 2, 3):
        fiche = {"indice": rang, "teinte": nom_variante(corps, rang), "brillante": rang == 3}
        for stade, image in stades.items():
            nom = f"stade{stade}-v{rang}"
            Image.fromarray(variante(image, corps, rang), "RGBA").save(dossier / f"{nom}.png")
            fiche[f"stade{stade}"] = chemin_res(espece, nom)
        variantes.append(fiche)
    return {"images": images, "variantes": variantes}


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


def planche(racine: Path = RACINE) -> Path:
    """Toutes les espèces : stade 1 et stade 2 sur une barre sombre à 48 px (la taille du jeu), puis stade 1 et ses 3
    variantes, stade 2 et les siennes, en grand (128 px), même réduction lissée pour toutes."""
    donnees = lire_especes(racine)
    especes = donnees["especes"]
    case = PLANCHE_CASE
    largeur, hauteur = PLANCHE_NOMS + PLANCHE_BARRE + 8 * case, PLANCHE_ENTETE + len(especes) * case
    image = Image.new("RGB", (largeur, hauteur), (0x7a, 0x80, 0x96))
    dessin = ImageDraw.Draw(image)
    police = ImageFont.load_default(size=14)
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
    sortie = racine / "art" / "planche.png"
    image.save(sortie)
    return sortie


# --- Contrôle des données ----------------------------------------------------------------------------------------
def controler_image(res: str, chemin: Path) -> tuple[list[str], np.ndarray | None]:
    """Problèmes d'une image de créature (taille, transparence, cadrage) et ses pixels si elle est lisible."""
    with Image.open(chemin) as image:
        if image.size != (TAILLE, TAILLE):
            return [f"{res} : {image.size} au lieu de {TAILLE}²"], None
        if image.mode != "RGBA":
            return [f"{res} : mode {image.mode} au lieu de RGBA (fond transparent)"], None
        pixels = np.asarray(image)
    alpha = pixels[..., 3]
    problemes = []
    bas = TAILLE - MARGE
    if alpha[:MARGE].any() or alpha[bas:].any() or alpha[:, :MARGE].any() or alpha[:, -MARGE:].any():
        problemes.append(f"{res} : dessin dans la marge de {MARGE} px (fond non transparent ou mauvais cadrage)")
    if not alpha[bas - 1].any():
        problemes.append(f"{res} : pieds hors de la ligne de base (ligne {bas - 1})")
    return problemes, pixels


def verifier(racine: Path = RACINE) -> list[str]:
    """Ce qui manque ou cloche dans especes.json, ses images et art/ressemblance.md ; liste vide = bon."""
    problemes = []
    try:
        donnees = lire_especes(racine)
    except (OSError, ValueError) as e:
        return [f"especes.json illisible : {e}"]
    especes = donnees.get("especes", [])
    if len(especes) < 10:
        problemes.append(f"{len(especes)} espèces au lieu d'au moins 10")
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
        if len(variantes) < 3 or not any(v.get("brillante") for v in variantes):
            problemes.append(f"{nom} : moins de 3 variantes rares ou pas de brillante")
        for stade in (1, 2):
            chemins = [images.get(f"stade{stade}")] + [v.get(f"stade{stade}") for v in variantes]
            vues = []
            for res in chemins:
                if not res or not vers_fichier(racine, res).exists():
                    problemes.append(f"{nom} : image absente {res!r}")
                    continue
                trouves, pixels = controler_image(res, vers_fichier(racine, res))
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
    police = ImageFont.load_default(size=13)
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
    if commande == "planche":
        print(planche())
        return 0
    if commande == "verifier":
        problemes = verifier()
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
        print("\n".join(problemes) or "les icônes sont en ordre")
        return 1 if problemes else 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(principal(sys.argv[1:]))
