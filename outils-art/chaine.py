"""Chaîne d'images des créatures : demande à ChatGPT, nettoyage en pixel art, variantes rares, planche, contrôle.

Commandes (depuis D:\\TaskbarMon) :
  python outils-art/chaine.py palette            écrit art/palette.png (les 24 couleurs communes)
  python outils-art/chaine.py generer [id...]    demande l'image de chaque espèce à ChatGPT -> art/sources/<id>.png
  python outils-art/chaine.py nettoyer [id...]   art/sources/<id>.png -> assets/creatures/<id>/*.png, chemins dans
                                                 donnees/especes.json
  python outils-art/chaine.py planche            écrit art/planche.png (toutes les créatures et leurs variantes)
  python outils-art/chaine.py verifier           contrôle especes.json, ses images et art/ressemblance.md (0 = bon)

Une image source montre DEUX créatures de la même espèce : à gauche le stade 1, à droite le stade 2 (texte commun de
art/fiche-de-style.md). La génération passe par ChatGPT (scripts/image-chatgpt.mjs d'Autowin) ; jamais par
generer-image.mjs, payant.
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
NOMS_INTERDITS = re.compile(r"pok[eé]mon|palworld|digimon|pikachu|\bpals?\b", re.IGNORECASE)

# --- Palette commune (art/fiche-de-style.md) -------------------------------------------------------------------
PALETTE = [
    ("contour", "2b2033"), ("blanc", "fff9f0"), ("gris-clair", "c8c4d8"), ("gris", "8a87a3"),
    ("rose-ombre", "a03a5a"), ("rose", "e8637d"), ("rose-clair", "ffadc0"),
    ("orange-ombre", "b0521f"), ("orange", "f08a3a"), ("orange-clair", "ffc98a"),
    ("jaune-ombre", "c08f1e"), ("jaune", "f5cb45"), ("jaune-clair", "fff2a0"),
    ("vert-ombre", "2f7d4a"), ("vert", "62c25a"), ("vert-clair", "b6ec8c"),
    ("bleu-ombre", "2e5ca0"), ("bleu", "4fa0e3"), ("bleu-clair", "a8dcff"),
    ("violet-ombre", "5f3c91"), ("violet", "9c6ad3"), ("violet-clair", "d6b8ff"),
    ("brun-ombre", "5e3b2a"), ("brun", "94603c"),
]
RGB = np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for _, h in PALETTE], dtype=np.uint8)
CONTOUR = 0
# Familles (ombre, base, clair) ; None = place vide. Contour, blanc et gris restent hors des familles : yeux et métal.
FAMILLES = {
    "rose": (4, 5, 6), "orange": (7, 8, 9), "jaune": (10, 11, 12), "vert": (13, 14, 15),
    "bleu": (16, 17, 18), "violet": (19, 20, 21), "brun": (22, 23, None), "pale": (None, 2, 1),
}
CYCLE = ["rose", "orange", "jaune", "vert", "bleu", "violet"]
RARES_FIXES = {"brun": ("bleu", "rose"), "pale": ("rose", "vert")}  # teintes rares d'un corps brun ou blanc
# La brillante : le corps passe à l'or (or clair si le corps est déjà jaune). fix-ok: l'or clair seul (11, 12, 1)
# sortait jaune pâle, lu « crème » et non « doré » sur la planche d'essai (.autowin-tmp/planche-essai-haut.png).
OR, OR_CLAIR = (10, 11, 12), (11, 12, 1)
CONTOUR_BRILLANT = 22  # et son contour au brun
TAILLES = {1: 32, 2: 40}
METIERS = ["mine", "ferme", "atelier", "cuisine"]


# --- Couleurs ---------------------------------------------------------------------------------------------------
def lab(rgb: np.ndarray) -> np.ndarray:
    """sRGB 0-255 -> CIELAB (D65) : l'écart perçu, pour ranger chaque pixel à la couleur de palette la plus proche."""
    c = rgb.astype(np.float32) / 255.0
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    xyz = c @ np.array([[0.4124, 0.2126, 0.0193], [0.3576, 0.7152, 0.1192], [0.1805, 0.0722, 0.9505]], np.float32)
    xyz /= np.array([0.95047, 1.0, 1.08883], np.float32)
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


LAB = lab(RGB)


def vers_palette(rgb: np.ndarray) -> np.ndarray:
    """Indice de palette le plus proche (CIELAB) pour chaque pixel d'un tableau (..., 3)."""
    plat = lab(rgb.reshape(-1, 3))
    sortie = np.empty(len(plat), np.int16)
    for i in range(0, len(plat), 200_000):
        bloc = plat[i:i + 200_000]
        sortie[i:i + 200_000] = ((bloc[:, None, :] - LAB[None, :, :]) ** 2).sum(-1).argmin(1)
    return sortie.reshape(rgb.shape[:-1])


def ecrire_palette(chemin: Path) -> None:
    """24 pastilles de 16 px, 6 par ligne dans l'ordre de la fiche de style : son image de référence."""
    image = np.zeros((4 * 16, 6 * 16, 3), np.uint8)
    for i, couleur in enumerate(RGB):
        ligne, colonne = divmod(i, 6)
        image[ligne * 16:(ligne + 1) * 16, colonne * 16:(colonne + 1) * 16] = couleur
    chemin.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(image, "RGB").save(chemin)


# --- Détourage et découpe -------------------------------------------------------------------------------------
def detourer(image: Image.Image, tolerance: float = 40.0) -> tuple[np.ndarray, np.ndarray]:
    """(rgb, masque) : la vraie transparence si l'image en a, sinon le fond touché par les bords (uni ou damier)."""
    rgba = np.asarray(image.convert("RGBA"))
    rgb, alpha = rgba[..., :3], rgba[..., 3]
    if (alpha < 128).mean() > 0.02:
        masque = alpha >= 128
    else:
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
        masque = ~np.isin(etiquettes, au_bord[au_bord > 0])
    return rgb, sans_poussieres(masque)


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


# --- Pixel art -------------------------------------------------------------------------------------------------
def vers_pixel_art(rgb: np.ndarray, masque: np.ndarray, taille: int, poids_contour: float = 1.5) -> np.ndarray:
    """Une créature détourée -> carré taille x taille d'indices de palette (-1 = transparent).

    Mise à l'échelle dans (taille-2)², pieds en bas, centrée ; chaque pixel prend la couleur de palette majoritaire
    de son bloc source (le contour pèse plus, pour garder les traits fins), transparent si le bloc est à moitié vide ;
    les pixels isolés tombent ; un contour de 1 px est posé tout autour de la silhouette.
    """
    lignes, colonnes = np.flatnonzero(masque.any(1)), np.flatnonzero(masque.any(0))
    y0, y1, x0, x1 = lignes[0], lignes[-1] + 1, colonnes[0], colonnes[-1] + 1
    m, indices = masque[y0:y1, x0:x1], vers_palette(rgb[y0:y1, x0:x1])
    h, w = m.shape
    echelle = min((taille - 2) / w, (taille - 2) / h)
    hc, wc = max(1, round(h * echelle)), max(1, round(w * echelle))
    bornes_y, bornes_x = np.linspace(0, h, hc + 1).astype(int), np.linspace(0, w, wc + 1).astype(int)
    poids = np.ones(len(RGB))
    poids[CONTOUR] = poids_contour
    cellules = np.full((hc, wc), -1, np.int16)
    for j in range(hc):
        for i in range(wc):
            bloc_m = m[bornes_y[j]:bornes_y[j + 1], bornes_x[i]:bornes_x[i + 1]]
            if bloc_m.size == 0 or bloc_m.mean() < 0.5:
                continue
            bloc = indices[bornes_y[j]:bornes_y[j + 1], bornes_x[i]:bornes_x[i + 1]][bloc_m]
            cellules[j, i] = int(np.argmax(np.bincount(bloc, minlength=len(RGB)) * poids))
    sortie = np.full((taille, taille), -1, np.int16)
    haut, gauche = taille - 1 - hc, (taille - wc) // 2
    sortie[haut:haut + hc, gauche:gauche + wc] = cellules
    plein = sortie >= 0
    voisins = ndimage.convolve(plein.astype(int), np.array([[0, 1, 0], [1, 0, 1], [0, 1, 0]]), mode="constant")
    sortie[plein & (voisins == 0)] = -1
    plein = sortie >= 0
    bord = ndimage.binary_dilation(plein, np.array([[0, 1, 0], [1, 1, 1], [0, 1, 0]], bool)) & ~plein
    sortie[bord] = CONTOUR
    return sortie


def en_image(indices: np.ndarray) -> Image.Image:
    rgba = np.zeros(indices.shape + (4,), np.uint8)
    plein = indices >= 0
    rgba[plein, :3] = RGB[indices[plein]]
    rgba[plein, 3] = 255
    return Image.fromarray(rgba, "RGBA")


def depuis_image(image: Image.Image) -> np.ndarray:
    """PNG de créature -> indices de palette ; refuse une couleur hors palette ou une demi-transparence."""
    rgba = np.asarray(image.convert("RGBA"))
    alpha = rgba[..., 3]
    if not np.isin(alpha, (0, 255)).all():
        raise ValueError("demi-transparence")
    indices = np.full(alpha.shape, -1, np.int16)
    plein = alpha == 255
    couleurs = rgba[plein][:, :3].astype(np.int32)
    code = (couleurs[:, 0] << 16) | (couleurs[:, 1] << 8) | couleurs[:, 2]
    codes_palette = (RGB[:, 0].astype(np.int32) << 16) | (RGB[:, 1].astype(np.int32) << 8) | RGB[:, 2]
    if not np.isin(code, codes_palette).all():
        raise ValueError("couleur hors palette")
    ordre = np.argsort(codes_palette)
    indices[plein] = ordre[np.searchsorted(codes_palette[ordre], code)]
    return indices


# --- Variantes rares -------------------------------------------------------------------------------------------
def famille_dominante(indices: np.ndarray) -> str:
    """La famille de couleur qui couvre le plus de pixels : celle du corps."""
    comptes = np.bincount(indices[indices >= 0], minlength=len(RGB))
    return max(FAMILLES, key=lambda f: sum(comptes[i] for i in FAMILLES[f] if i is not None))


def table_variante(dominante: str, rang: int) -> tuple[np.ndarray, str]:
    """Table indice -> indice de la variante `rang` (1, 2 : teintes rares ; 3 : brillante) et le nom de sa teinte."""
    table = np.arange(len(RGB), dtype=np.int16)
    if rang == 3:
        cible, teinte = (OR_CLAIR if dominante == "jaune" else OR), "or"
        table[CONTOUR] = CONTOUR_BRILLANT
    else:
        if dominante in RARES_FIXES:
            teinte = RARES_FIXES[dominante][rang - 1]
        else:
            teinte = CYCLE[(CYCLE.index(dominante) + 2 * rang) % len(CYCLE)]
        cible = FAMILLES[teinte]
    for place, source in enumerate(FAMILLES[dominante]):
        if source is not None:
            table[source] = cible[place] if cible[place] is not None else next(c for c in cible if c is not None)
    return table, teinte


def appliquer(indices: np.ndarray, table: np.ndarray) -> np.ndarray:
    sortie = indices.copy()
    plein = indices >= 0
    sortie[plein] = table[indices[plein]]
    return sortie


# --- Chaîne complète ---------------------------------------------------------------------------------------------
def chemin_res(espece: str, nom: str) -> str:
    return f"res://assets/creatures/{espece}/{nom}.png"


def vers_fichier(racine: Path, res: str) -> Path:
    return racine / res.removeprefix("res://")


def nettoyer_espece(source: Path, espece: str, racine: Path = RACINE) -> dict:
    """art/sources/<id>.png -> les 8 PNG de l'espèce ; rend les champs images/variantes de especes.json."""
    rgb, masque = detourer(Image.open(source))
    stades = {}
    for stade, (x0, x1) in zip((1, 2), separer(masque)):
        sous = np.zeros_like(masque)
        sous[:, x0:x1] = masque[:, x0:x1]
        stades[stade] = vers_pixel_art(rgb, sous, TAILLES[stade])
    dominante = famille_dominante(stades[1])  # celle du stade 1 vaut pour les deux : mêmes couleurs de corps
    dossier = racine / "assets" / "creatures" / espece
    dossier.mkdir(parents=True, exist_ok=True)
    images, variantes = {}, []
    for stade, indices in stades.items():
        en_image(indices).save(dossier / f"stade{stade}.png")
        images[f"stade{stade}"] = chemin_res(espece, f"stade{stade}")
    for rang in (1, 2, 3):
        table, teinte = table_variante(dominante, rang)
        variante = {"indice": rang, "teinte": teinte, "brillante": rang == 3}
        for stade, indices in stades.items():
            nom = f"stade{stade}-v{rang}"
            en_image(appliquer(indices, table)).save(dossier / f"{nom}.png")
            variante[f"stade{stade}"] = chemin_res(espece, nom)
        variantes.append(variante)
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
def planche(racine: Path = RACINE, zoom: int = 3) -> Path:
    """Toutes les espèces : stade 1 et ses 3 variantes, puis stade 2 et les siennes, au même zoom."""
    donnees = lire_especes(racine)
    especes = donnees["especes"]
    case, marge_nom, entete = TAILLES[2] * zoom + 12, 190, 28
    largeur, hauteur = marge_nom + 8 * case, entete + len(especes) * case
    image = Image.new("RGB", (largeur, hauteur), (0x7a, 0x80, 0x96))
    dessin = ImageDraw.Draw(image)
    police = ImageFont.load_default(size=14)
    titres = ["stade 1", "rare 1", "rare 2", "brillante", "stade 2", "rare 1", "rare 2", "brillante"]
    for k, titre in enumerate(titres):
        dessin.text((marge_nom + k * case + 6, 6), titre, fill=(255, 255, 255), font=police)
    for ligne, espece in enumerate(especes):
        y = entete + ligne * case
        dessin.text((8, y + 8), espece["noms"]["fr"], fill=(255, 255, 255), font=police)
        dessin.text((8, y + 28), espece["noms_stade2"]["fr"], fill=(235, 235, 245), font=police)
        dessin.text((8, y + 48), f"{espece['id']} · {espece['metier']}", fill=(220, 225, 235), font=police)
        chemins = [espece["images"]["stade1"]] + [v["stade1"] for v in espece["variantes"]] \
            + [espece["images"]["stade2"]] + [v["stade2"] for v in espece["variantes"]]
        for k, res in enumerate(chemins):
            sprite = Image.open(vers_fichier(racine, res)).convert("RGBA")
            sprite = sprite.resize((sprite.width * zoom, sprite.height * zoom), Image.NEAREST)
            x = marge_nom + k * case + (case - sprite.width) // 2
            image.paste(sprite, (x, y + case - 6 - sprite.height), sprite)
    sortie = racine / "art" / "planche.png"
    image.save(sortie)
    return sortie


# --- Contrôle des données ----------------------------------------------------------------------------------------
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
            base = images.get(f"stade{stade}")
            chemins = [base] + [v.get(f"stade{stade}") for v in variantes]
            vues = []
            for res in chemins:
                if not res or not vers_fichier(racine, res).exists():
                    problemes.append(f"{nom} : image absente {res!r}")
                    continue
                image = Image.open(vers_fichier(racine, res))
                if image.size != (TAILLES[stade], TAILLES[stade]):
                    problemes.append(f"{res} : {image.size} au lieu de {TAILLES[stade]}²")
                try:
                    vues.append(depuis_image(image))
                except ValueError as err:
                    problemes.append(f"{res} : {err}")
            if len(vues) == len(chemins) and any((v == vues[0]).all() for v in vues[1:]):
                problemes.append(f"{nom} stade {stade} : une variante identique à l'image normale")
    return problemes


# --- Génération par ChatGPT --------------------------------------------------------------------------------------
def texte_commun(fiche: Path = RACINE / "art" / "fiche-de-style.md") -> str:
    """Le texte commun des demandes, pris dans la fiche de style entre ses deux balises."""
    m = re.search(r"<!-- debut-texte-commun -->\s*(.*?)\s*<!-- fin-texte-commun -->", fiche.read_text("utf-8"), re.S)
    if not m:
        raise ValueError(f"texte commun introuvable dans {fiche}")
    return m.group(1).strip()


def demande_complete(espece: str, demandes: dict, commun: str) -> str:
    """Texte commun + description de l'espèce ; refuse un nom de franchise dans la demande."""
    texte = f"{commun}\n\nThe species:\n{demandes[espece]}"
    if NOMS_INTERDITS.search(texte):
        raise ValueError(f"{espece} : la demande cite une franchise interdite")
    return texte


def generer(ids: list[str], racine: Path = RACINE) -> int:
    demandes = json.loads((racine / "art" / "demandes.json").read_text("utf-8"))
    demandes = {k: v for k, v in demandes.items() if not k.startswith("_")}
    commun = texte_commun(racine / "art" / "fiche-de-style.md")
    (racine / "art" / "sources").mkdir(parents=True, exist_ok=True)
    echecs = 0
    for espece in ids or list(demandes):
        sortie = racine / "art" / "sources" / f"{espece}.png"
        cmd = ["node", str(SCRIPT_IMAGE), "--prompt", demande_complete(espece, demandes, commun),
               "--sortie", str(sortie), "--fond", "transparent", "--ratio", "3:2"]
        r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
        etat = "ok" if r.returncode == 0 and sortie.exists() else f"échec {r.returncode}"
        print(f"{espece}: {etat} {r.stdout.strip()[:300]} {r.stderr.strip()[:300]}", flush=True)
        if r.returncode == 6:  # limite d'usage du compte ChatGPT : inutile d'insister
            return 6
        echecs += etat != "ok"
    return 1 if echecs else 0


def principal(argv: list[str]) -> int:
    commande, ids = (argv[0], argv[1:]) if argv else ("", [])
    if commande == "palette":
        ecrire_palette(RACINE / "art" / "palette.png")
        return 0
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
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(principal(sys.argv[1:]))
