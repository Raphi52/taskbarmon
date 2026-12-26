"""Rendu des Mons en SVG (cartoon.py). Lancer : python -I -m unittest discover -s outils-art -p "test_*.py"."""
import contextlib
import io
import json
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import cartoon
import chaine

CORPS = {"": (232, 98, 44), "-v1": (44, 232, 98), "-v2": (98, 44, 232), "-v3": (240, 190, 40)}
OUTIL = (30, 120, 200)
RARES = "".join(f"svg.v{i}{{--corps:rgb{CORPS[f'-v{i}']}}}" for i in (1, 2, 3))


def dessin(rares: str = RARES, x: int = 10) -> str:
    """Un corps orange, dont la couleur est une variable, et un outil bleu qui ne doit jamais changer."""
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><style>svg{{--corps:rgb{CORPS[""]}}}'
            f'{rares}</style><rect x="{x}" y="20" width="60" height="60" fill="var(--corps)"/>'
            f'<rect x="60" y="40" width="30" height="30" fill="rgb{OUTIL}"/></svg>')


class RenduDesSvg(unittest.TestCase):
    """Dans un dépôt jetable, d'une source SVG aux huit PNG du jeu."""

    def setUp(self):
        self.racine = Path(tempfile.mkdtemp())
        (self.racine / "donnees").mkdir()
        (self.racine / "donnees" / "especes.json").write_text(json.dumps({"especes": [{"id": "essai"}]}), "utf-8")
        self.sources = self.racine / "art" / "sources" / "cartoon" / "essai"
        self.sources.mkdir(parents=True)

    def tearDown(self):
        shutil.rmtree(self.racine, ignore_errors=True)

    def lancer(self, svg: str, ids=()) -> tuple[int, str]:
        for stade in (1, 2):
            (self.sources / f"stade{stade}.svg").write_text(svg, "utf-8")
        sortie = io.StringIO()
        with contextlib.redirect_stdout(sortie):
            code = cartoon.cartoon(list(ids), self.racine)
        return code, sortie.getvalue()

    def image(self, nom: str) -> np.ndarray:
        with Image.open(self.racine / "assets" / "creatures" / "essai" / f"{nom}.png") as image:
            self.assertEqual((image.size, image.mode), ((512, 512), "RGBA"), nom)
            return np.asarray(image)

    def test_huit_png_ou_seul_le_corps_change_de_couleur(self):
        code, journal = self.lancer(dessin())
        self.assertEqual(code, 0, journal)
        for stade, cote in ((1, 397), (2, 496)):
            base = self.image(f"stade{stade}")
            xs, ys = (np.flatnonzero((base[..., 3] > 8).any(axe)) for axe in (0, 1))
            self.assertAlmostEqual(xs[-1] - xs[0] + 1, cote, delta=2, msg="part de la case occupée")
            self.assertAlmostEqual(ys[-1], 503, delta=1, msg="pieds sur la ligne de base")
            largeur = xs[-1] - xs[0]
            corps = (ys[-1] - 20, xs[0] + 20)
            outil = (ys[-1] - round(largeur * 0.45), xs[-1] - 20)
            for suffixe, couleur in CORPS.items():
                with self.subTest(stade=stade, rare=suffixe):
                    rare = self.image(f"stade{stade}{suffixe}")
                    np.testing.assert_array_equal(rare[..., 3], base[..., 3])
                    self.assertEqual(tuple(rare[corps][:3]), couleur)
                    self.assertEqual(tuple(rare[outil][:3]), OUTIL)

    def test_refuse_un_dessin_sans_ses_trois_rares(self):
        code, journal = self.lancer(dessin(RARES.replace("svg.v2", "svg.autre")))
        self.assertEqual(code, 1)
        self.assertIn("v2", journal)

    def test_refuse_un_dessin_coupe_par_le_bord(self):
        # Le même dessin, décalé jusqu'au bord ; à 10 du bord, il passe (premier test).
        code, journal = self.lancer(dessin(x=-1))
        self.assertEqual(code, 1)
        self.assertIn("bord", journal)

    def test_refuse_une_espece_inconnue(self):
        code, journal = self.lancer(dessin(), ["inconnue"])
        self.assertEqual(code, 1)
        self.assertIn("espèce inconnue", journal)


class MonsLivres(unittest.TestCase):
    def test_les_png_du_jeu_viennent_de_leur_svg(self):
        """Un SVG retouché sans relancer « chaine.py cartoon », ou un PNG retouché à la main, se voit ici."""
        connues = {e["id"] for e in chaine.lire_especes()["especes"]}
        especes = sorted(d.name for d in cartoon.dossier_sources(chaine.RACINE).iterdir() if d.name in connues)
        self.assertTrue(especes)
        for espece in especes:
            for stade in (1, 2):
                source = cartoon.dossier_sources(chaine.RACINE) / espece / f"stade{stade}.svg"
                svg = source.read_text("utf-8")
                rendus = cartoon.rendre(svg)
                cas = [(suffixe, rendu, None) for suffixe, rendu in zip(cartoon.SUFFIXES, rendus)]
                if cartoon.COIFFE in svg:
                    nus = cartoon.rendre(cartoon.sans_coiffe(svg))
                    cas += [(f"{suffixe}-nu", nu, entier) for suffixe, nu, entier in zip(cartoon.SUFFIXES, nus, rendus)]
                for suffixe, rendu, repere in cas:
                    nom = f"{espece}/stade{stade}{suffixe}"
                    with self.subTest(image=nom):
                        with Image.open(chaine.RACINE / "assets" / "creatures" / f"{nom}.png") as image:
                            livre = np.asarray(image)
                        attendu = chaine.cadrer(rendu, stade, repere=repere)
                        # Une mise à jour de Chrome peut déplacer un lissage d'un cheveu, jamais une forme.
                        self.assertLess(chaine.ecart_moyen(attendu, livre), 1)
                        self.assertLess(np.abs(attendu[..., 3].astype(int) - livre[..., 3]).mean(), 0.5)


if __name__ == "__main__":
    unittest.main()
