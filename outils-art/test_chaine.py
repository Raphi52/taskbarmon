"""Test de la chaîne d'images, sans réseau : images sources fabriquées ici.

Lancer : python -I -m unittest discover -s outils-art -p "test_*.py"   (code 0 = vert)
"""
from __future__ import annotations

import json
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import chaine  # noqa: E402

ORANGE_IA = (238, 136, 58)  # proche de « orange » sans y être : la réduction à la palette doit l'y ranger
CONTOUR_IA = (40, 30, 50)


def creature(dessin: ImageDraw.ImageDraw, cx: int, cy: int, r: int, outil: bool) -> None:
    """Un corps rond orange cerné de sombre, un gros œil blanc à pupille ; un outil gris si `outil`."""
    if outil:
        dessin.rectangle((cx + r - 10, cy - 20, cx + r + 40, cy - 8), fill=(138, 135, 163), outline=CONTOUR_IA, width=5)
    dessin.ellipse((cx - r, cy - r, cx + r, cy + r), fill=ORANGE_IA, outline=CONTOUR_IA, width=7)
    oeil = r // 3
    dessin.ellipse((cx + r // 4, cy - r // 2, cx + r // 4 + 2 * oeil, cy - r // 2 + 2 * oeil), fill=(255, 250, 240),
                   outline=CONTOUR_IA, width=4)
    dessin.ellipse((cx + r // 4 + oeil, cy - r // 2 + oeil // 2, cx + r // 4 + 2 * oeil - 4, cy - r // 2 + oeil + 6),
                   fill=CONTOUR_IA)


def source(fond: str = "uni") -> Image.Image:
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
    creature(d, 140, 300, 60, outil=False)
    creature(d, 420, 270, 95, outil=True)
    return image


class Palette(unittest.TestCase):
    def test_24_couleurs_uniques_au_plus(self):
        self.assertLessEqual(len(chaine.PALETTE), 24)
        self.assertEqual(len({h for _, h in chaine.PALETTE}), len(chaine.PALETTE))

    def test_image_de_reference_conforme(self):
        with tempfile.TemporaryDirectory() as d:
            chemin = Path(d) / "palette.png"
            chaine.ecrire_palette(chemin)
            couleurs = np.unique(np.asarray(Image.open(chemin).convert("RGB")).reshape(-1, 3), axis=0)
        self.assertEqual({tuple(c) for c in couleurs}, {tuple(c) for c in chaine.RGB})

    def test_fichier_du_depot_a_jour(self):
        couleurs = np.unique(np.asarray(Image.open(chaine.RACINE / "art" / "palette.png").convert("RGB")).reshape(-1, 3),
                             axis=0)
        self.assertEqual({tuple(c) for c in couleurs}, {tuple(c) for c in chaine.RGB})

    def test_familles_dans_la_palette_et_disjointes(self):
        vues = [i for f in chaine.FAMILLES.values() for i in f if i is not None]
        self.assertEqual(len(vues), len(set(vues)))
        self.assertNotIn(chaine.CONTOUR, vues)
        self.assertTrue(all(0 <= i < len(chaine.RGB) for i in vues))


class Demandes(unittest.TestCase):
    def test_texte_commun_lu_dans_la_fiche(self):
        texte = chaine.texte_commun()
        self.assertIn("facing RIGHT", texte)
        self.assertIn("transparent", texte)

    def test_refuse_un_nom_de_franchise(self):
        with self.assertRaises(ValueError):
            chaine.demande_complete("x", {"x": "a cute pokemon-like mouse"}, "commun")
        with self.assertRaises(ValueError):
            chaine.demande_complete("x", {"x": "like the Pals of that game"}, "commun")

    def test_accepte_une_demande_propre(self):
        texte = chaine.demande_complete("x", {"x": "a cute round potato with a straw hat"}, "commun")
        self.assertTrue(texte.startswith("commun"))

    def test_demandes_du_depot_propres(self):
        demandes = json.loads((chaine.RACINE / "art" / "demandes.json").read_text("utf-8"))
        commun = chaine.texte_commun()
        for espece in (k for k in demandes if not k.startswith("_")):
            chaine.demande_complete(espece, demandes, commun)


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
        self.assertFalse(chaine.detourer(image)[1][21, 21])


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


class PixelArt(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        rgb, masque = chaine.detourer(source())
        (g0, g1), (d0, d1) = chaine.separer(masque)
        cls.sprites = {}
        for stade, (x0, x1) in ((1, (g0, g1)), (2, (d0, d1))):
            sous = np.zeros_like(masque)
            sous[:, x0:x1] = masque[:, x0:x1]
            cls.sprites[stade] = chaine.vers_pixel_art(rgb, sous, chaine.TAILLES[stade])

    def test_taille_fixe(self):
        self.assertEqual(self.sprites[1].shape, (32, 32))
        self.assertEqual(self.sprites[2].shape, (40, 40))

    def test_couleurs_de_la_palette_seulement(self):
        for s in self.sprites.values():
            self.assertTrue(((s >= -1) & (s < len(chaine.RGB))).all())
            image = chaine.en_image(s)
            np.testing.assert_array_equal(chaine.depuis_image(image), s)  # aller-retour exact, sans demi-teinte

    def test_orange_ia_range_dans_orange(self):
        self.assertEqual(chaine.famille_dominante(self.sprites[1]), "orange")
        self.assertIn(8, self.sprites[1])

    def test_pieds_en_bas_et_centree(self):
        for s in self.sprites.values():
            plein = s >= 0
            self.assertTrue(plein[-1].any(), "les pieds touchent la dernière ligne")
            self.assertTrue((s[0][plein[0]] == chaine.CONTOUR).all(), "en haut, rien de coupé : seul le contour")
            colonnes = np.flatnonzero(plein.any(0))
            self.assertLessEqual(abs(colonnes[0] - (s.shape[1] - 1 - colonnes[-1])), 1)

    def test_contour_tout_autour(self):
        for s in self.sprites.values():
            plein = np.pad(s >= 0, 1)
            vide_a_cote = ~plein[:-2, 1:-1] | ~plein[2:, 1:-1] | ~plein[1:-1, :-2] | ~plein[1:-1, 2:]
            bordure = (s >= 0) & vide_a_cote
            self.assertTrue((s[bordure] == chaine.CONTOUR).all())

    def test_bloc_a_moitie_vide_reste_transparent(self):
        """Un poil de 3 px qui dépasse d'un corps carré couvre moins de la moitié de ses blocs : il disparaît."""
        image = Image.new("RGBA", (400, 200), (0, 0, 0, 0))
        d = ImageDraw.Draw(image)
        d.rectangle((50, 50, 150, 150), fill=ORANGE_IA + (255,))
        d.rectangle((151, 98, 390, 100), fill=ORANGE_IA + (255,))
        rgb, masque = chaine.detourer(image)
        s = chaine.vers_pixel_art(rgb, masque, 32)
        self.assertTrue((s[:, -6:] == -1).all(), "le bout du poil ne doit pas faire de pixels")
        self.assertTrue((s[:, 1:5] >= 0).any(), "le corps reste")

    def test_gros_oeil_garde(self):
        self.assertIn(1, self.sprites[2], "le blanc de l'œil survit à la réduction")

    def test_stade_2_plus_grand(self):
        self.assertGreater((self.sprites[2] >= 0).sum(), (self.sprites[1] >= 0).sum())


class Variantes(unittest.TestCase):
    def test_teintes_et_brillante(self):
        base = PixelArt.sprites[1] if hasattr(PixelArt, "sprites") else None
        if base is None:
            PixelArt.setUpClass()
            base = PixelArt.sprites[1]
        teintes = []
        for rang in (1, 2, 3):
            table, teinte = chaine.table_variante("orange", rang)
            v = chaine.appliquer(base, table)
            teintes.append(teinte)
            np.testing.assert_array_equal(v >= 0, base >= 0)  # même silhouette
            self.assertFalse((v == base).all())
            self.assertTrue((v[v >= 0] < len(chaine.RGB)).all())
            self.assertNotIn(8, v, "l'orange du corps a changé de famille")
        self.assertEqual(teintes, ["vert", "violet", "or"])
        table, _ = chaine.table_variante("orange", 3)
        self.assertEqual(table[chaine.CONTOUR], chaine.CONTOUR_BRILLANT)
        self.assertEqual(tuple(table[i] for i in (7, 8, 9)), (10, 11, 12), "corps orange -> or")
        table, _ = chaine.table_variante("jaune", 3)
        self.assertEqual(tuple(table[i] for i in (10, 11, 12)), (11, 12, 1), "corps déjà jaune -> or clair")

    def test_yeux_et_metal_inchanges_sur_teinte_rare(self):
        for dominante in chaine.CYCLE + ["brun"]:
            for rang in (1, 2):
                table, _ = chaine.table_variante(dominante, rang)
                for fixe in (0, 1, 2, 3):
                    self.assertEqual(table[fixe], fixe, f"{dominante} rang {rang} indice {fixe}")

    def test_corps_brun_et_blanc(self):
        self.assertEqual(chaine.table_variante("brun", 1)[1], "bleu")
        table, teinte = chaine.table_variante("pale", 2)
        self.assertEqual(teinte, "vert")
        self.assertEqual((table[2], table[1]), (14, 15))

    def test_les_trois_variantes_different_entre_elles(self):
        for dominante in chaine.FAMILLES:
            tables = [tuple(chaine.table_variante(dominante, r)[0]) for r in (1, 2, 3)]
            self.assertEqual(len(set(tables)), 3, dominante)


class ChaineComplete(unittest.TestCase):
    """De l'image source à especes.json, la planche et le contrôle, dans un dépôt jetable."""

    def setUp(self):
        self.racine = Path(tempfile.mkdtemp())
        (self.racine / "art" / "sources").mkdir(parents=True)
        (self.racine / "donnees").mkdir()
        especes, avis = [], ["# Ressemblance"]
        for k in range(10):
            ident = f"essai{k}"
            source(["uni", "damier", "transparent"][k % 3]).save(self.racine / "art" / "sources" / f"{ident}.png")
            especes.append({"id": ident, "noms": {"en": "A", "fr": "B", "zh": "丙"},
                            "noms_stade2": {"en": "C", "fr": "D", "zh": "丁"}, "metier": "mine"})
            avis.append(f"## {ident}\n**Avis** : original.\n")
        chaine.ecrire_especes({"version": 1, "metiers": chaine.METIERS, "especes": especes}, self.racine)
        (self.racine / "art" / "ressemblance.md").write_text("\n".join(avis), "utf-8")

    def tearDown(self):
        shutil.rmtree(self.racine, ignore_errors=True)

    def test_bout_en_bout(self):
        self.assertEqual(chaine.nettoyer([], self.racine), 0)
        donnees = chaine.lire_especes(self.racine)
        e = donnees["especes"][0]
        self.assertEqual(e["images"]["stade1"], "res://assets/creatures/essai0/stade1.png")
        self.assertEqual([v["indice"] for v in e["variantes"]], [1, 2, 3])
        self.assertTrue(e["variantes"][2]["brillante"])
        self.assertEqual(len(list((self.racine / "assets" / "creatures" / "essai0").glob("*.png"))), 8)
        self.assertEqual(chaine.verifier(self.racine), [])
        planche = Image.open(chaine.planche(self.racine))
        self.assertEqual(planche.size[1], 28 + 10 * (40 * 3 + 12))

    def test_controle_voit_une_image_manquante(self):
        chaine.nettoyer([], self.racine)
        (self.racine / "assets" / "creatures" / "essai3" / "stade2-v2.png").unlink()
        self.assertTrue(any("essai3" in p and "absente" in p for p in chaine.verifier(self.racine)))

    def test_controle_voit_une_couleur_hors_palette(self):
        chaine.nettoyer([], self.racine)
        chemin = self.racine / "assets" / "creatures" / "essai1" / "stade1.png"
        image = Image.open(chemin).convert("RGBA")
        image.putpixel((16, 31), (1, 2, 3, 255))
        image.save(chemin)
        self.assertTrue(any("hors palette" in p for p in chaine.verifier(self.racine)))

    def test_controle_voit_un_avis_manquant(self):
        chaine.nettoyer([], self.racine)
        texte = (self.racine / "art" / "ressemblance.md").read_text("utf-8").replace("## essai7", "## autre")
        (self.racine / "art" / "ressemblance.md").write_text(texte, "utf-8")
        self.assertIn("essai7 : pas d'avis dans art/ressemblance.md", chaine.verifier(self.racine))

    def test_source_absente_signalee(self):
        (self.racine / "art" / "sources" / "essai5.png").unlink()
        self.assertEqual(chaine.nettoyer([], self.racine), 1)


if __name__ == "__main__":
    unittest.main()
