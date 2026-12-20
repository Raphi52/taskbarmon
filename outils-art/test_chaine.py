"""Tests hors ligne de la chaîne d'images sur des dessins d'essai et les originaux du dépôt.

Lancer : python -I -m unittest discover -s outils-art -p "test_*.py"   (code 0 = vert)
"""
from __future__ import annotations

import hashlib
import json
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).resolve().parent))
import chaine  # noqa: E402

ORANGE_IA = (238, 136, 58)
BLANC_CORPS = (250, 246, 238)
DORE_IA = (240, 190, 60)
CONTOUR_IA = (40, 30, 50)
BLANC_OEIL = (255, 255, 255)
GRIS_METAL = (138, 135, 163)


def creature(dessin: ImageDraw.ImageDraw, cx: int, cy: int, r: int, outil: bool, corps=ORANGE_IA) -> None:
    """Un corps rond cerné de sombre, un gros œil blanc à pupille ; un outil gris métal si `outil`."""
    if outil:
        dessin.rectangle((cx + r - 10, cy - 20, cx + r + 40, cy - 8), fill=GRIS_METAL, outline=CONTOUR_IA, width=5)
    dessin.ellipse((cx - r, cy - r, cx + r, cy + r), fill=corps, outline=CONTOUR_IA, width=7)
    oeil = r // 3
    dessin.ellipse((cx + r // 4, cy - r // 2, cx + r // 4 + 2 * oeil, cy - r // 2 + 2 * oeil), fill=BLANC_OEIL,
                   outline=CONTOUR_IA, width=4)
    dessin.ellipse((cx + r // 4 + oeil, cy - r // 2 + oeil // 2, cx + r // 4 + 2 * oeil - 4, cy - r // 2 + oeil + 6),
                   fill=CONTOUR_IA)


def source(fond: str = "uni", corps=ORANGE_IA) -> Image.Image:
    """Image comme celles de ChatGPT : stade 1 à gauche, stade 2 (plus grand, outillé) à droite."""
    if fond == "transparent":
        image = Image.new("RGBA", (600, 400), (0, 0, 0, 0))
    else:
        image = Image.new("RGBA", (600, 400), (252, 252, 250, 255))
    if fond == "damier":
        d = ImageDraw.Draw(image)
        for y in range(0, 400, 20):
            for x in range(0, 600, 20):
                if (x // 20 + y // 20) % 2:
                    d.rectangle((x, y, x + 19, y + 19), fill=(204, 204, 204, 255))
    d = ImageDraw.Draw(image)
    creature(d, 140, 300, 60, outil=False, corps=corps)
    creature(d, 420, 270, 95, outil=True, corps=corps)
    return image


def stades(corps=ORANGE_IA, fond: str = "uni") -> dict[int, np.ndarray]:
    rgba, masque = chaine.detourer(source(fond, corps))
    return {s: chaine.cadrer(r, s) for s, r in chaine.decouper(rgba, masque).items()}


def couleur_majoritaire(rgba: np.ndarray) -> np.ndarray:
    plein = rgba[rgba[..., 3] == 255][:, :3]
    couleurs, comptes = np.unique(plein, axis=0, return_counts=True)
    return couleurs[comptes.argmax()].astype(int)


def teinte_de(rgb) -> float:
    h, _, _ = chaine.rgb_vers_hsv(np.asarray(rgb, np.float32).reshape(1, 3) / 255.0)
    return float(h[0])


def ecart_teinte(a: float, b: float) -> float:
    return abs((a - b + 180) % 360 - 180)


class Demandes(unittest.TestCase):
    def test_texte_commun_lu_dans_la_fiche(self):
        texte = chaine.texte_commun()
        self.assertIn("facing RIGHT", texte)
        self.assertIn("transparent", texte)

    def test_texte_commun_dessin_lisse_lisible_a_48_px(self):
        texte = chaine.texte_commun()
        self.assertIn("NOT pixel art", texte)
        self.assertIn("48 pixels", texte)
        self.assertIn("Thick, bold", texte)

    def test_refuse_un_nom_de_franchise(self):
        with self.assertRaises(ValueError):
            chaine.demande_complete("x", {"x": "a cute pokemon-like mouse"}, "commun")
        with self.assertRaises(ValueError):
            chaine.demande_complete("x", {"x": "like the Pals of that game"}, "commun")

    def test_accepte_une_demande_propre(self):
        texte = chaine.demande_complete("x", {"x": "a cute round potato with a straw hat"}, "commun")
        self.assertTrue(texte.startswith("commun"))

    def test_legendes_accentuees(self):
        police = chaine.police_planche(14)
        absent = bytes(police.getmask("\uffff"))
        for nom in ("Géobon", "Cricroûte", "Luméole", "Édelune"):
            self.assertLess(police.getlength(nom) + 8, chaine.PLANCHE_NOMS)
            for lettre in nom:
                self.assertNotEqual(bytes(police.getmask(lettre)), absent, nom)

    def test_refus_des_png_en_double_et_hors_catalogue(self):
        with tempfile.TemporaryDirectory() as temporaire:
            dossier = Path(temporaire)
            a, b = dossier / "a.png", dossier / "b.png"
            for p in (a, b):
                Image.new("RGBA", (16, 16), "red").save(p)
            self.assertIn("mêmes pixels", chaine.verifier_fichiers(dossier, {a, b})[0])
            self.assertIn("inattendu", chaine.verifier_fichiers(dossier, {a})[0])

    def test_demandes_du_depot_propres(self):
        demandes = json.loads((chaine.RACINE / "art" / "demandes.json").read_text("utf-8"))
        commun = chaine.texte_commun()
        for espece in chaine.demandes_especes(demandes):
            chaine.demande_complete(espece, demandes, commun)

    def test_une_demande_par_espece(self):
        demandes = json.loads((chaine.RACINE / "art" / "demandes.json").read_text("utf-8"))
        ids = [e["id"] for e in chaine.lire_especes()["especes"]]
        self.assertEqual(sorted(chaine.demandes_especes(demandes)), sorted(ids))


class Detourage(unittest.TestCase):
    def verifier_masque(self, masque):
        self.assertFalse(masque[5, 5], "le coin (fond) doit être transparent")
        self.assertFalse(masque[100, 280], "le fond entre les deux créatures doit être transparent")
        self.assertTrue(masque[300, 140], "le corps doit rester")
        self.assertTrue(masque[270 - 95 // 2 + 31, 420 + 95 // 4 + 15], "le blanc de l'œil, entouré, doit rester")

    def test_fond_uni(self):
        self.verifier_masque(chaine.detourer(source("uni"))[1])

    def test_fond_en_damier(self):
        self.verifier_masque(chaine.detourer(source("damier"))[1])

    def test_vraie_transparence(self):
        self.verifier_masque(chaine.detourer(source("transparent"))[1])

    def test_retire_les_poussieres(self):
        image = source("uni")
        ImageDraw.Draw(image).rectangle((20, 20, 22, 22), fill=(0, 0, 0, 255))
        rgba, masque = chaine.detourer(image)
        self.assertFalse(masque[21, 21])
        self.assertEqual(rgba[21, 21, 3], 0)

    def test_transparence_douce_gardee(self):
        """Le bord lissé d'une image déjà transparente garde sa demi-transparence : pas de bord en escalier."""
        image = source("transparent")
        image.putpixel((140, 300 - 61), (40, 30, 50, 100))  # juste au-dessus du contour du stade 1
        rgba, _ = chaine.detourer(image)
        self.assertEqual(rgba[300 - 61, 140, 3], 100)


class Decoupe(unittest.TestCase):
    def test_deux_creatures(self):
        (g0, g1), (d0, d1) = chaine.separer(chaine.detourer(source())[1])
        self.assertLess(g1, d0)
        self.assertTrue(g0 <= 140 < g1 and d0 <= 420 < d1)

    def test_refuse_une_seule_creature(self):
        image = Image.new("RGBA", (300, 300), (255, 255, 255, 255))
        creature(ImageDraw.Draw(image), 150, 150, 80, outil=False)
        with self.assertRaises(ValueError):
            chaine.separer(chaine.detourer(image)[1])

    def test_chaque_stade_garde_sa_creature_seule(self):
        rgba, masque = chaine.detourer(source())
        parts = chaine.decouper(rgba, masque)
        self.assertGreater(parts[1][300, 140, 3], 0)
        self.assertEqual(parts[1][270, 420, 3], 0, "le stade 2 n'est pas dans l'image du stade 1")
        self.assertEqual(parts[2][300, 140, 3], 0)
        self.assertGreater(parts[2][270, 420, 3], 0)


class Cadrage(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.sprites = stades()

    def test_taille_512_rgba(self):
        for s in self.sprites.values():
            self.assertEqual(s.shape, (512, 512, 4))
            self.assertEqual(s.dtype, np.uint8)

    def test_bords_lisses_pas_de_pixel_art(self):
        for s in self.sprites.values():
            alpha = s[..., 3]
            self.assertGreater(((alpha > 0) & (alpha < 255)).sum(), 200, "bords en demi-transparence")
            couleurs = np.unique(s[alpha == 255][:, :3], axis=0)
            self.assertGreater(len(couleurs), 64, "aucune réduction à une palette")

    def test_couleurs_du_dessin_gardees(self):
        for s in self.sprites.values():
            np.testing.assert_allclose(couleur_majoritaire(s), ORANGE_IA, atol=2)

    def test_pieds_sur_la_ligne_de_base_et_centree(self):
        base = chaine.TAILLE - chaine.MARGE
        for s in self.sprites.values():
            alpha = s[..., 3]
            self.assertGreater(alpha[base - 1].max(), 0, "les pieds touchent la ligne de base")
            self.assertEqual(alpha[base:].max(), 0, "rien sous la ligne de base")
            self.assertEqual(alpha[:chaine.MARGE].max(), 0, "marge du haut vide")
            self.assertEqual(alpha[:, :chaine.MARGE].max(), 0, "marge de gauche vide")
            self.assertEqual(alpha[:, -chaine.MARGE:].max(), 0, "marge de droite vide")
            colonnes = np.flatnonzero((alpha > 0).any(0))
            self.assertLessEqual(abs(colonnes[0] - (chaine.TAILLE - 1 - colonnes[-1])), 1)

    def test_stade_1_dans_80_pourcent_stade_2_dans_toute_la_case(self):
        boite = chaine.TAILLE - 2 * chaine.MARGE
        for stade, part in ((1, 0.8), (2, 1.0)):
            alpha = self.sprites[stade][..., 3] > 0
            lignes, colonnes = np.flatnonzero(alpha.any(1)), np.flatnonzero(alpha.any(0))
            cote = max(lignes[-1] - lignes[0] + 1, colonnes[-1] - colonnes[0] + 1)
            self.assertAlmostEqual(cote, round(boite * part), delta=2, msg=f"stade {stade}")

    def test_stade_2_plus_grand(self):
        self.assertGreater((self.sprites[2][..., 3] > 0).sum(), (self.sprites[1][..., 3] > 0).sum())

    def test_gros_oeil_garde(self):
        blanc = (self.sprites[2][..., :3].astype(int) - BLANC_OEIL).__abs__().sum(-1) < 6
        self.assertGreater((blanc & (self.sprites[2][..., 3] == 255)).sum(), 500)

    def test_pas_de_couleur_sous_la_transparence(self):
        for s in self.sprites.values():
            self.assertEqual(s[s[..., 3] == 0][:, :3].max(), 0)


class Variantes(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.orange = stades()
        cls.blanc = stades(BLANC_CORPS, "transparent")
        cls.dore = stades(DORE_IA, "damier")

    def masque(self, rgba, couleur, tol=6):
        return ((rgba[..., :3].astype(int) - couleur).__abs__().sum(-1) < tol) & (rgba[..., 3] == 255)

    def test_corps_orange_trouve(self):
        corps = chaine.analyser_corps(self.orange[1])
        self.assertEqual(corps["genre"], "colore")
        self.assertLess(ecart_teinte(corps["teinte"], teinte_de(ORANGE_IA)), 3)

    def test_rares_tournent_la_teinte_du_corps(self):
        corps = chaine.analyser_corps(self.orange[1])
        for stade in (1, 2):
            base = self.orange[stade]
            corps_px, oeil_px = self.masque(base, ORANGE_IA), self.masque(base, BLANC_OEIL)
            sombre_px = self.masque(base, CONTOUR_IA, 4)
            metal_px = self.masque(base, GRIS_METAL)
            for rang in (1, 2):
                v = chaine.variante(base, corps, rang)
                np.testing.assert_array_equal(v[..., 3], base[..., 3], "même silhouette")
                teinte = teinte_de(np.median(v[corps_px][:, :3], 0))
                self.assertLess(ecart_teinte(teinte, teinte_de(ORANGE_IA) + 120 * rang), 4, f"rang {rang}")
                np.testing.assert_array_equal(v[oeil_px], base[oeil_px], "le blanc des yeux ne change pas")
                np.testing.assert_array_equal(v[sombre_px], base[sombre_px], "le contour ne change pas")
                np.testing.assert_array_equal(v[metal_px], base[metal_px], "le métal gris ne change pas")

    def test_brillante_doree_contour_brun(self):
        corps = chaine.analyser_corps(self.orange[1])
        base = self.orange[2]
        v = chaine.variante(base, corps, 3)
        self.assertLess(ecart_teinte(teinte_de(np.median(v[self.masque(base, ORANGE_IA)][:, :3], 0)), 45), 6)
        contour = np.median(v[self.masque(base, CONTOUR_IA, 4)][:, :3], 0)
        self.assertTrue(15 <= teinte_de(contour) <= 40, f"contour brun, obtenu {contour}")
        np.testing.assert_array_equal(v[..., 3], base[..., 3])

    def test_noms_des_teintes(self):
        corps = chaine.analyser_corps(self.orange[1])
        self.assertEqual([chaine.nom_variante(corps, r) for r in (1, 2, 3)], ["vert", "violet", "or"])

    def test_corps_blanc_teinte_bleu_et_rose_yeux_intacts(self):
        corps = chaine.analyser_corps(self.blanc[1])
        self.assertEqual(corps["genre"], "pale")
        self.assertEqual([chaine.nom_variante(corps, r) for r in (1, 2, 3)], ["bleu", "rose", "or"])
        base = self.blanc[2]
        # Le cœur du blanc de l'œil : l'agrandissement laisse aussi un mince liseré presque blanc dans le corps,
        # près du contour, qui n'est pas l'œil.
        corps_px = self.masque(base, BLANC_CORPS, 4)
        oeil_px = ndimage.binary_erosion(self.masque(base, BLANC_OEIL, 3), np.ones((7, 7), bool))
        self.assertGreater(oeil_px.sum(), 1000)
        for rang, cible in ((1, 205), (2, 335), (3, 45)):
            v = chaine.variante(base, corps, rang)
            milieu = np.median(v[corps_px][:, :3], 0)
            _, s, _ = chaine.rgb_vers_hsv(milieu.reshape(1, 3).astype(np.float32) / 255.0)
            self.assertGreater(float(s[0]), 0.25, f"rang {rang} : corps vraiment teinté")
            self.assertLess(ecart_teinte(teinte_de(milieu), cible), 8, f"rang {rang}")
            np.testing.assert_array_equal(v[oeil_px], base[oeil_px], f"rang {rang} : le blanc des yeux reste blanc")

    def test_corps_deja_dore_brillante_platine(self):
        corps = chaine.analyser_corps(self.dore[1])
        self.assertEqual(corps["genre"], "colore")
        self.assertEqual(chaine.nom_variante(corps, 3), "platine")
        base = self.dore[1]
        v = chaine.variante(base, corps, 3)
        milieu = np.median(v[self.masque(base, DORE_IA)][:, :3], 0)
        _, s, _ = chaine.rgb_vers_hsv(milieu.reshape(1, 3).astype(np.float32) / 255.0)
        self.assertLess(float(s[0]), 0.3, "platine : argent, pas or")

    def test_les_trois_variantes_different(self):
        for jeu in (self.orange, self.blanc, self.dore):
            corps = chaine.analyser_corps(jeu[1])
            images = [jeu[1]] + [chaine.variante(jeu[1], corps, r) for r in (1, 2, 3)]
            for i in range(4):
                for j in range(i + 1, 4):
                    self.assertGreater(chaine.ecart_moyen(images[i], images[j]), chaine.ECART_MINIMAL, (i, j))

    def test_noms_de_teinte_par_plage(self):
        self.assertEqual([chaine.nom_teinte(h) for h in (5, 30, 50, 120, 180, 220, 270, 320, 355)],
                         ["rouge", "orange", "jaune", "vert", "turquoise", "bleu", "violet", "rose", "rouge"])


class ChaineComplete(unittest.TestCase):
    """De l'image source à especes.json, la planche et le contrôle, dans un dépôt jetable (fait une fois)."""

    @classmethod
    def setUpClass(cls):
        cls.modele = Path(tempfile.mkdtemp())
        (cls.modele / "art" / "sources").mkdir(parents=True)
        (cls.modele / "donnees").mkdir()
        especes, avis = [], ["# Ressemblance"]
        corps = [ORANGE_IA, BLANC_CORPS, DORE_IA, (90, 160, 230), (156, 106, 211)]
        for k in range(10):
            ident = f"essai{k}"
            source(["uni", "damier", "transparent"][k % 3], corps[k % len(corps)]).save(
                cls.modele / "art" / "sources" / f"{ident}.png")
            especes.append({"id": ident, "noms": {"en": "A", "fr": "B", "zh": "丙"},
                            "noms_stade2": {"en": "C", "fr": "D", "zh": "丁"}, "metier": "mine"})
            avis.append(f"## {ident}\n**Avis** : original.\n")
        chaine.ecrire_especes({"version": 1, "metiers": chaine.METIERS, "especes": especes}, cls.modele)
        (cls.modele / "art" / "ressemblance.md").write_text("\n".join(avis), "utf-8")
        cls.code_nettoyer = chaine.nettoyer([], cls.modele)

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.modele, ignore_errors=True)

    def setUp(self):
        self.racine = Path(tempfile.mkdtemp()) / "depot"
        shutil.copytree(self.modele, self.racine)

    def tearDown(self):
        shutil.rmtree(self.racine.parent, ignore_errors=True)

    def image(self, espece: str, nom: str) -> Path:
        return self.racine / "assets" / "creatures" / espece / f"{nom}.png"

    def test_bout_en_bout(self):
        self.assertEqual(self.code_nettoyer, 0)
        donnees = chaine.lire_especes(self.racine)
        e = donnees["especes"][0]
        self.assertEqual(e["images"], {"stade1": "res://assets/creatures/essai0/stade1.png",
                                       "stade2": "res://assets/creatures/essai0/stade2.png"})
        self.assertEqual([v["indice"] for v in e["variantes"]], [1, 2, 3])
        self.assertEqual([v["brillante"] for v in e["variantes"]], [False, False, True])
        self.assertEqual(e["variantes"][0]["stade2"], "res://assets/creatures/essai0/stade2-v1.png")
        self.assertEqual([v["teinte"] for v in e["variantes"]], ["vert", "violet", "or"])
        self.assertEqual(len(list((self.racine / "assets" / "creatures" / "essai0").glob("*.png"))), 8)
        for png in (self.racine / "assets" / "creatures").rglob("*.png"):
            with Image.open(png) as image:
                self.assertEqual((image.size, image.mode), ((512, 512), "RGBA"), png.name)
        self.assertEqual(chaine.verifier(self.racine, nombre=10), [])
        with Image.open(chaine.planche(self.racine)) as planche:
            taille = planche.size
        self.assertEqual(taille, (chaine.PLANCHE_NOMS + chaine.PLANCHE_BARRE + 8 * chaine.PLANCHE_CASE,
                                        chaine.PLANCHE_ENTETE + 10 * chaine.PLANCHE_CASE))

    def test_controle_voit_une_image_manquante(self):
        self.image("essai3", "stade2-v2").unlink()
        self.assertTrue(any("essai3" in p and "absente" in p for p in chaine.verifier(self.racine, nombre=10)))

    def test_controle_voit_une_mauvaise_taille(self):
        chemin = self.image("essai1", "stade1")
        with Image.open(chemin) as image:
            petite = image.resize((256, 256))
        petite.save(chemin)
        self.assertTrue(any("essai1/stade1.png" in p and "512" in p for p in chaine.verifier(self.racine, nombre=10)))

    def test_controle_voit_un_mauvais_cadrage(self):
        chemin = self.image("essai2", "stade2")
        with Image.open(chemin) as image:
            decalee = Image.new("RGBA", image.size, (0, 0, 0, 0))
            decalee.paste(image, (0, -6))
        decalee.putpixel((1, 1), (200, 0, 0, 255))
        decalee.save(chemin)
        problemes = [p for p in chaine.verifier(self.racine, nombre=10) if "essai2/stade2.png" in p]
        self.assertTrue(any("ligne de base" in p for p in problemes), problemes)
        self.assertTrue(any("marge" in p for p in problemes), problemes)

    def test_controle_refuse_un_dessin_valide_du_mauvais_stade(self):
        # Les PNG ont la bonne taille, les marges et les pieds restent en place.
        inversions = [("essai0", "stade2", "stade1"), ("essai1", "stade1", "stade2")]
        inversions += [(f"essai{i + 1}", f"stade2-v{i}", f"stade1-v{i}") for i in (1, 2, 3)]
        for espece, source, cible in inversions:
            shutil.copyfile(self.image(espece, source), self.image(espece, cible))

        problemes = chaine.verifier(self.racine, nombre=10)
        for espece, _, cible in inversions:
            with self.subTest(espece=espece, cible=cible):
                self.assertTrue(any(f"{espece}/{cible}.png" in p and "étendue" in p for p in problemes), problemes)

    def test_controle_voit_une_variante_identique(self):
        shutil.copyfile(self.image("essai4", "stade1"), self.image("essai4", "stade1-v2"))
        self.assertIn("essai4 stade 1 : une variante identique à l'image normale", chaine.verifier(self.racine, nombre=10))

    def test_controle_voit_un_avis_manquant(self):
        chemin = self.racine / "art" / "ressemblance.md"
        chemin.write_text(chemin.read_text("utf-8").replace("## essai7", "## autre"), "utf-8")
        self.assertIn("essai7 : pas d'avis dans art/ressemblance.md", chaine.verifier(self.racine, nombre=10))

    def test_source_absente_signalee(self):
        (self.racine / "art" / "sources" / "essai5.png").unlink()
        self.assertEqual(chaine.nettoyer([], self.racine), 1)


# --- Icônes des compétences ------------------------------------------------------------------------------------------
ROUGE_IA, VERT_IA, BLEU_IA, JAUNE_IA = (226, 70, 70), (90, 190, 80), (90, 170, 235), (250, 205, 60)


def planche_icones(nombre_bas: int = 3, etoile: bool = True) -> Image.Image:
    """Planche comme celles de ChatGPT : deux attaques (formes libres) en haut, `nombre_bas` passifs (disques) en bas ;
    une petite étoile détachée tout près de la 1re attaque, comme un éclat d'action."""
    image = Image.new("RGBA", (1536, 1024), (0, 0, 0, 0))
    d = ImageDraw.Draw(image)
    d.rectangle((260, 120, 640, 330), fill=ROUGE_IA, outline=CONTOUR_IA, width=10)  # a1 : large et bas
    if etoile:
        d.ellipse((650, 100, 680, 130), fill=JAUNE_IA, outline=CONTOUR_IA, width=4)
        d.ellipse((1185, 150, 1215, 180), fill=JAUNE_IA, outline=CONTOUR_IA, width=4)  # à ~50 px du triangle
        d.ellipse((760, 480, 770, 490), fill=JAUNE_IA)  # poussière loin de tout
    d.polygon([(1080, 60), (1260, 420), (900, 420)], fill=VERT_IA, outline=CONTOUR_IA, width=10)  # a2 : triangle
    for k, couleur in enumerate([BLEU_IA, JAUNE_IA, ROUGE_IA, VERT_IA][:nombre_bas]):
        cx = 230 + k * 360
        d.ellipse((cx - 150, 590, cx + 150, 890), fill=couleur, outline=CONTOUR_IA, width=10)
    return image


def icone_seule() -> Image.Image:
    image = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    ImageDraw.Draw(image).ellipse((200, 200, 820, 820), fill=VERT_IA, outline=CONTOUR_IA, width=12)
    return image


class DemandesIcones(unittest.TestCase):
    def test_texte_des_icones_lu_dans_la_fiche(self):
        texte = chaine.texte_commun(balise="texte-icones")
        for attendu in ("NOT pixel art", "40 pixels", "#2b2033", "ROUND colored disc", "FIVE", "transparent"):
            self.assertIn(attendu, texte)

    def test_une_demande_d_icones_par_espece_du_jeu(self):
        icones = json.loads((chaine.RACINE / "art" / "demandes.json").read_text("utf-8"))["competences"]
        self.assertEqual(sorted(k for k in icones if not k.startswith("_") and "_" not in k),
                         sorted(chaine.lire_competences()))
        commun = chaine.texte_commun(balise="texte-icones")
        for cle in (k for k in icones if not k.startswith("_")):
            texte = chaine.demande_icones(cle, icones, commun)
            self.assertTrue(texte.startswith(commun.split("\nLayout:")[0]), cle)

    def test_icone_seule_dessinee_au_centre(self):
        commun = chaine.texte_commun(balise="texte-icones")
        texte = chaine.demande_icones("essai_p1", {"essai_p1": "PASSIVE: a hay bale"}, commun)
        self.assertIn("exactly ONE icon", texte)
        self.assertNotIn("FIVE", texte)
        self.assertIn("ROUND colored disc", texte)

    def test_refuse_un_nom_de_franchise(self):
        with self.assertRaises(ValueError):
            chaine.demande_icones("x", {"x": "a pokeball-like badge"}, "commun")


class DecoupeIcones(unittest.TestCase):
    def decoupe(self, **planche) -> list[np.ndarray]:
        return chaine.decouper_icones(*chaine.detourer(planche_icones(**planche), poussieres=0.0), 5)

    def test_cinq_icones_dans_l_ordre_de_lecture(self):
        parts = self.decoupe()
        for k, (part, couleur) in enumerate(zip(parts, [ROUGE_IA, VERT_IA, BLEU_IA, JAUNE_IA, ROUGE_IA])):
            self.assertEqual(tuple(couleur_majoritaire(part)), couleur, f"icône {k + 1}")
        haut = [chaine.boite(p[..., 3] > 0)[0] for p in parts]
        self.assertLess(max(haut[:2]), min(haut[2:]), "attaques en haut, passifs en bas")

    def test_l_eclat_reste_avec_son_outil(self):
        parts = self.decoupe()
        self.assertGreater(parts[0][115, 665, 3], 0, "l'étoile collée à la 1re attaque")
        self.assertEqual(parts[0][700, 230, 3], 0, "rien du 1er passif")
        self.assertGreater(parts[1][165, 1200, 3], 0, "l'étoile détachée rejoint l'attaque la plus proche")
        self.assertFalse(any(p[485, 765, 3] for p in parts), "la poussière lointaine tombe")

    def test_deux_rangees_qui_se_frolent_restent_separees(self):
        image = planche_icones()
        ImageDraw.Draw(image).rectangle((300, 330, 340, 586), fill=ROUGE_IA)  # la 1re attaque descend à 4 px du disque
        parts = chaine.decouper_icones(*chaine.detourer(image, poussieres=0.0), 5)
        self.assertEqual(tuple(couleur_majoritaire(parts[2])), BLEU_IA)
        self.assertEqual(parts[0][700, 230, 3], 0, "le disque reste à part")

    def test_refuse_une_icone_qui_touche_le_bord(self):
        image = planche_icones()
        ImageDraw.Draw(image).ellipse((-40, 590, 260, 890), fill=BLEU_IA, outline=CONTOUR_IA, width=10)
        with self.assertRaisesRegex(ValueError, "bord"):
            chaine.decouper_icones(*chaine.detourer(image, poussieres=0.0), 5)

    def test_refuse_un_autre_nombre_d_icones(self):
        for nombre_bas in (2, 4):
            with self.assertRaises(ValueError):
                self.decoupe(nombre_bas=nombre_bas)

    def test_cadrage_meme_taille_centre_bords_lisses(self):
        utile = chaine.TAILLE_ICONE - 2 * chaine.MARGE_ICONE
        for part in self.decoupe():
            icone = chaine.cadrer_icone(part)
            self.assertEqual(icone.shape, (128, 128, 4))
            alpha = icone[..., 3]
            haut, bas, gauche, droite = chaine.boite(alpha > 0)
            self.assertIn(max(bas - haut, droite - gauche), (utile, utile + 1), "plus grand côté au bord utile")
            self.assertLessEqual(abs((haut + bas) - 128), 2, "centrée en hauteur")
            self.assertLessEqual(abs((gauche + droite) - 128), 2, "centrée en largeur")
            self.assertTrue(((alpha > 0) & (alpha < 255)).any(), "bords lissés, pas de pixel art")
            self.assertFalse(icone[alpha == 0, :3].any(), "aucune couleur sous la transparence")

    def test_disque_couvert(self):
        couverts = [chaine.disque_couvert(chaine.cadrer_icone(p)[..., 3]) for p in self.decoupe()]
        self.assertLess(couverts[1], chaine.DISQUE_COUVERT, "le triangle n'est pas un disque")
        for c in couverts[2:]:
            self.assertGreater(c, 0.97)


class Originaux(unittest.TestCase):
    """Les trois séries archivées et leurs planches doivent redonner les PNG distribués."""

    sources = chaine.RACINE / "art" / "sources"
    series = ("souterrains", "rivages", "hauteurs")

    def especes(self, serie: str) -> set[str]:
        fichier = self.sources / serie / "especes.json"
        self.assertTrue(fichier.is_file(), f"Archive absente ou incomplète : {fichier}")
        ids = {e["id"] for e in json.loads(fichier.read_text("utf-8"))["especes"]}
        self.assertEqual(len(ids), 10, serie)
        return ids

    def comparer_png(self, source: Path, chemin_livre: str):
        livre = chaine.RACINE / "assets" / chemin_livre
        self.assertEqual(hashlib.sha256(source.read_bytes()).hexdigest(),
                         hashlib.sha256(livre.read_bytes()).hexdigest(), str(source))

    def test_pelages_recales_sur_les_portraits_du_stade_1(self):
        # Les PNG livrés sont réduits après coloration. En inversant ces deux opérations,
        # les bords lissés peuvent différer, mais les mêmes zones doivent changer de couleur.
        for espece in chaine.CORPS_STADE1:
            dossier = chaine.RACINE / "assets" / "creatures" / espece
            with Image.open(dossier / "stade1.png") as image:
                base = np.asarray(image)
            corps, masque = chaine.pelage(espece, base)
            for rang in (1, 2, 3):
                with self.subTest(espece=espece, rang=rang):
                    with Image.open(dossier / f"stade1-v{rang}.png") as image:
                        livre = np.asarray(image)
                    regenere = chaine.variante(base, corps, rang, masque)
                    np.testing.assert_array_equal(regenere[..., 3], livre[..., 3])
                    self.assertLess(chaine.ecart_moyen(regenere, livre), 3)

    def test_archives_identiques_aux_png_livres(self):
        competences = chaine.lire_competences()
        for serie in self.series:
            with self.subTest(serie=serie):
                dossier = self.sources / serie
                ids = self.especes(serie)
                portraits = {f"creatures/{e}/stade{s}{v}.png" for e in ids
                             for s in (1, 2) for v in ("", "-v1", "-v2", "-v3")}
                icones = {f"icones/{i}.png" for e in ids for i in competences[e].values()}
                self.assertEqual(len(icones), 50)
                documents = {"especes.json", "competences.json", "demandes.json", "ressemblance.md"}
                fichiers = {p.relative_to(dossier).as_posix() for p in dossier.rglob("*") if p.is_file()}
                self.assertEqual(fichiers, documents | portraits | icones)
                for nom in sorted(portraits | icones):
                    self.comparer_png(dossier / nom, nom.replace("icones/", "competences/"))

    def test_planches_reproduisent_les_150_icones(self):
        with tempfile.TemporaryDirectory() as temporaire:
            racine = Path(temporaire)
            (racine / "donnees").mkdir()
            shutil.copyfile(chaine.RACINE / "donnees/competences.json", racine / "donnees/competences.json")
            # Ne copier que les planches : une icône individuelle serait prioritaire sur la découpe.
            dossier = racine / "art/sources/competences"
            dossier.mkdir(parents=True)
            ids = sorted(e for serie in self.series for e in self.especes(serie))
            self.assertEqual(len(set(ids)), 30)
            for espece in ids:
                planche = self.sources / "competences" / f"{espece}.png"
                self.assertTrue(planche.is_file(), f"Planche absente : {planche.name}")
                shutil.copyfile(planche, dossier / planche.name)

            self.assertEqual(chaine.nettoyer_icones(ids, racine), 0)
            competences = chaine.lire_competences(racine)
            attendus = {f"{i}.png" for e in ids for i in competences[e].values()}
            self.assertEqual(len(attendus), 150)
            sortie = racine / "assets/competences"
            self.assertEqual({p.name for p in sortie.iterdir()}, attendus)
            for nom in sorted(attendus):
                self.comparer_png(sortie / nom, f"competences/{nom}")


class ChaineIcones(unittest.TestCase):
    """Des planches au contrôle des icônes, dans un dépôt jetable."""

    def setUp(self):
        self.racine = Path(tempfile.mkdtemp()) / "depot"
        (self.racine / "art" / "sources" / "competences").mkdir(parents=True)
        (self.racine / "donnees").mkdir()
        especes = {}
        for espece in ("essaia", "essaib"):
            especes[espece] = {"competences": [{"id": f"{espece}_{s}", "noms": {"en": f"Skill {s}"}}
                                               for s in chaine.ORDRE_ICONES]}
            planche_icones().save(self.racine / "art" / "sources" / "competences" / f"{espece}.png")
        with open(self.racine / "donnees" / "competences.json", "w", encoding="utf-8", newline="\n") as f:
            json.dump({"especes": especes}, f)

    def tearDown(self):
        shutil.rmtree(self.racine.parent, ignore_errors=True)

    def icone(self, ident: str) -> Path:
        return self.racine / "assets" / "competences" / f"{ident}.png"

    def couleur(self, ident: str) -> tuple:
        with Image.open(self.icone(ident)) as image:
            return tuple(couleur_majoritaire(np.asarray(image)))

    def test_bout_en_bout(self):
        self.assertEqual(chaine.nettoyer_icones([], self.racine), 0)
        pngs = list((self.racine / "assets" / "competences").glob("*.png"))
        self.assertEqual(len(pngs), 10)
        for png in pngs:
            with Image.open(png) as image:
                self.assertEqual((image.size, image.mode), ((128, 128), "RGBA"), png.name)
        self.assertEqual(chaine.verifier_icones(self.racine), [])
        with Image.open(chaine.planche_icones(self.racine / "planche.png", racine=self.racine)) as planche:
            taille = planche.size
        self.assertEqual(taille, (chaine.PLANCHE_ICONE_NOMS + 5 * chaine.PLANCHE_ICONE_CASE,
                                  2 * chaine.PLANCHE_ICONE_HAUT))

    def test_icone_refaite_seule_passe_devant_la_planche(self):
        icone_seule().save(self.racine / "art" / "sources" / "competences" / "essaib_p2.png")
        self.assertEqual(chaine.nettoyer_icones(["essaib"], self.racine), 0)
        self.assertEqual(self.couleur("essaib_p2"), VERT_IA)
        self.assertEqual(self.couleur("essaib_p1"), BLEU_IA)
        self.assertFalse(self.icone("essaia_a1").exists(), "le filtre ne touche que l'espèce demandée")

    def test_planche_mal_decoupee_signalee(self):
        planche_icones(nombre_bas=2).save(self.racine / "art" / "sources" / "competences" / "essaia.png")
        self.assertEqual(chaine.nettoyer_icones([], self.racine), 1)
        self.assertFalse(self.icone("essaia_a1").exists())
        self.assertTrue(self.icone("essaib_a1").exists())

    def test_controle_voit_absente_mauvaise_taille_et_passif_sans_disque(self):
        chaine.nettoyer_icones([], self.racine)
        self.icone("essaia_p3").unlink()
        Image.new("RGBA", (64, 64)).save(self.icone("essaib_a1"))
        shutil.copyfile(self.icone("essaia_a2"), self.icone("essaia_p1"))
        problemes = chaine.verifier_icones(self.racine)
        self.assertIn("essaia_p3 : icône absente", problemes)
        self.assertTrue(any(p.startswith("essaib_a1 : (64, 64)") for p in problemes), problemes)
        self.assertTrue(any(p.startswith("essaia_p1 : passif sans disque rond") for p in problemes), problemes)
        self.assertEqual(len(problemes), 3, problemes)

    def test_controle_voit_un_fond_opaque(self):
        chaine.nettoyer_icones([], self.racine)
        with Image.open(self.icone("essaia_a1")) as image:
            opaque = Image.new("RGBA", image.size, (255, 255, 255, 255))
            opaque.alpha_composite(image.convert("RGBA"))
        opaque.save(self.icone("essaia_a1"))
        problemes = chaine.verifier_icones(self.racine)
        self.assertTrue(any(p.startswith("essaia_a1 : dessin dans la marge") for p in problemes), problemes)


if __name__ == "__main__":
    unittest.main()
