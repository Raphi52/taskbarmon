"""Décors de la page Aventure, un par carte : ChatGPT -> <dossier d'essais>/<lieu>.png -> assets/paysages/<lieu>.png.

Commandes (depuis la racine du dépôt) :
  python outils-art/paysages.py generer <dossier> [lieu...]    demande les images (gratuit, compte ChatGPT), 2 à la fois
  python outils-art/paysages.py preparer <dossier> [lieu...]   les met aux cotes du jeu, légères ; « nuage » est détouré
  python outils-art/paysages.py planche <fichier>              les dix décors côte à côte, pour les relire
  python outils-art/paysages.py controler                      taille, poids, opacité, sol calme ; code 1 si l'un cloche

À REGARDER avant « preparer » : lieu reconnaissable, rien de coupé, ni personnage, ni texte, ni hachure.
"""
from __future__ import annotations

import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageStat

RACINE = Path(__file__).resolve().parent.parent
IMAGES = RACINE / "assets" / "paysages"
CIBLE = RACINE / "art" / "cible" / "v2" / "decor-combat.png"
OUTIL = Path("D:/AutoWinOS/scripts/image-chatgpt.mjs")
# Les cotes de la page (1200 x 602), un cinquième plus fines pour les grands écrans.
TAILLE = (1440, 722)
POIDS_MAX = 1_600_000
RENDU = (
    "Game background in the exact rendering style of the reference image, but a completely different place: high-end stylised "
    "cartoon 3D environment render, clearly sculpted chunky toy-like volumes, soft cel shading in two or three broad light "
    "steps, gentle rim light, saturated colours, thin clean black ink outline around every main shape, outlines getting "
    "thinner and paler and colours lighter and hazier with distance. No hatching, no scratches, no grime, no sketch texture, "
    "no pixel art, no realistic textures. Absolutely no character, no animal, no face, no text, no letter, no interface. "
    "Wide 3:2 landscape, slightly elevated camera with real depth, one continuous painted world. LAYOUT, as in the reference: "
    "the scenery fills the top 45 percent; the rest is a wide empty clearing seen in perspective, like a natural arena floor. "
    "The back edge of the clearing is a soft irregular curve where the scenery melts into the ground (small plants, pebbles or "
    "mounds of the place overlapping it), and the scenery comes forward a little along the far left and far right edges. NEVER a "
    "straight horizontal line between scenery and ground, never a flat colour panel. The ground has broad, soft, low-contrast "
    "painted light patches exactly like the floor of the reference, slightly lighter at the back, with no object, no path, no "
    "tile and no strong shadow in the middle, down to the bottom edge. The great landmark is near the "
    "centre, entirely visible, its top well below the top edge. Do not reuse the houses, the water wheel, the crystals or the "
    "village of the reference. THE PLACE: "
)
LIEUX = {
    "mine_miel": "the Honey Mine. One gigantic hill shaped like a plump domed golden beehive, as wide as a third of the image, built of huge glossy hexagonal honeycomb "
        "cells, some brimming with glowing amber honey; a wide timber mine entrance with a small rail cart at its foot, and a "
        "thick shiny honey waterfall pouring from its top into an amber pool. Rolling meadow, sunflowers and small beehives "
        "around, no big tree. Warm bright morning, clear turquoise sky, soft golden light. Ground: light lemon-honey yellow packed earth, clearly yellow, not orange.",
    "forge_lucioles": "the Firefly Forge, at night in an enchanted deep teal forest. One colossal blacksmith forge shaped like a "
        "giant glass lantern dome held by dark iron arches, filled with a swirling cloud of glowing yellow-green firefly light, "
        "sitting on a huge black anvil, with a stone chimney and an ember-orange furnace mouth. Giant round trees and glowing "
        "mushrooms around, small lanterns hanging from branches, starry blue-green night sky. Teal and emerald palette with warm "
        "yellow light. Ground: smooth medium blue-teal stone moss, clearly teal and not grass green, well lit.",
    "baie_brioches": "Brioche Bay, a sunny tropical bay. One colossal island-rock that is a golden glazed brioche bun with its "
        "round top knob, sugar pearls on its crust, rising from a bright turquoise sea, with a small red and white striped "
        "lighthouse on its top; smaller bun and croissant sea stacks around, palm trees, foamy little waves, a wooden jetty. "
        "Midday light, bright cyan sky with puffy white clouds. Ground: very pale cream sand beach.",
    "pres_mochi": "the Mochi Meadows, in spring. One colossal hill made of three smooth, powdery, squishy mochi rice cakes stacked "
        "like a pagoda, pink, white and pistachio green, wrapped at the base in a giant dark green leaf, the mochi pile being the star, with one small "
        "blooming pink cherry tree on its top, its whole crown inside the image with sky above it. Soft round pastel mochi hills in the distance, pink blossom trees, a small red arched "
        "wooden bridge over a brook. Tender pink and lavender morning sky. Ground: soft smooth mint-green short grass.",
    "caverne_sucre": "the Sugar Cavern, inside an enormous magical cave. One gigantic swirled lollipop-like spiral rose window of "
        "translucent pink sugar crystal glowing at the back of the cave, framed by huge striped candy-cane pillars; big faceted "
        "candy crystals, magenta, violet and aqua, icing dripping like stalactites from the ceiling, rock-sugar lumps. Violet "
        "and hot-pink palette with aqua glow, magical inner light. Ground: smooth pale lilac powdered sugar.",
    "vergers_suspendus": "the Hanging Orchards, high in the air. One colossal floating island in the centre of the sky, a rocky "
        "upside-down cone underneath, carrying a gigantic apple tree loaded with huge shiny red apples, the whole round tree crown inside the image with "
        "clear sky above it, with a long thin "
        "waterfall falling from the island into the void; smaller floating orchard islands around, linked by rope bridges and "
        "hanging vines, big oranges and pears. Fresh vivid blue sky, white sea of clouds far below at the horizon. Ground: "
        "smooth fresh lime-green grass terrace.",
    "marmite_nuages": "the Cloud Cauldron, at sunset. One gigantic hammered copper cooking pot with two big round handles, as "
        "large as a mountain, standing on three stone feet over a glowing fire, overflowing with puffy pink and cream clouds "
        "that boil over its rim and spread across the sky; a huge wooden ladle leaning on it, stone kitchen-shaped cliffs around "
        "with ladders and little pipes puffing steam. Peach, coral and lilac sunset sky. Ground: smooth dusty rose-beige stone "
        "plateau.",
    "moulin_rouages": "the Clockwork Mill, in autumn, seen from far enough to have open sky above it. One big squat windmill of red "
        "brick and brass, small enough that even its highest sail tip stays well under the top edge: at least 8 percent of the "
        "image height is empty sky above the sails. It turns a wall of enormous interlocking brass and copper cogwheels visible in "
        "its open side; giant cogs half buried in the hills like rising suns, belts, copper pipes, red and orange maple trees, "
        "haystacks. Crisp late-afternoon light, pale jade green sky with long cream clouds. Ground: smooth pale dusty sage grass, "
        "light grey-green and slightly golden, not lime, not orange, no leaves on it.",
    "volcan_fondue": "the Fondue Volcano. One gigantic round volcano with a crater like an enamel red fondue pot, overflowing with "
        "thick, glossy, stretchy bright-yellow melted cheese running down its dark purple flanks in heavy drips into a bubbling "
        "cheese lake; giant long fondue forks holding toasted bread cubes stuck in the rock like flags, big swiss cheese "
        "boulders with holes. Dramatic but cheerful crimson and orange sky with purple smoke puffs. Ground: smooth medium "
        "mauve-plum volcanic rock.",
    "pic_etoiles": "Star Peak, a clear night in the high mountains. One immense snowy pointed mountain with a colossal faceted "
        "golden five-pointed star resting on its summit, shining with soft rays; a brass observatory dome with a telescope on a "
        "ledge, smaller fallen glowing stars stuck in the snow, snowy fir trees, ribbons of green and violet aurora, big "
        "crescent moon. Indigo and royal blue palette. Ground: smooth pale icy-blue snow, softly lit.",
}
NUAGE = (
    "One single puffy white cartoon cloud, wide and low, high-end stylised cartoon 3D render, sculpted round toy-like puffs, "
    "soft cel shading in two light steps with pale blue-grey undersides, very thin soft grey outline, no face, no text, whole "
    "cloud visible with a generous empty margin on every side."
)


def _demander(dossier: Path, lieu: str) -> int:
    nuage = lieu == "nuage"
    demande = ["node", str(OUTIL), "--prompt", NUAGE if nuage else RENDU + LIEUX[lieu], "--reference", str(CIBLE),
               "--ratio", "3:2", "--sortie", str(dossier / f"{lieu}.png")]
    code = subprocess.run(demande + (["--fond", "transparent"] if nuage else [])).returncode
    print(f"{lieu} : code {code}", flush=True)
    return code


def generer(dossier: Path, lieux: list[str]) -> int:
    dossier.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(2) as file:
        return max(file.map(lambda lieu: _demander(dossier, lieu), lieux))


def preparer(dossier: Path, lieux: list[str]) -> int:
    for lieu in lieux:
        image = Image.open(dossier / f"{lieu}.png")
        if lieu == "nuage":
            image = image.convert("RGBA")
            # ChatGPT l'entoure d'un halo : seul le nuage, presque opaque, reste.
            image.putalpha(image.getchannel("A").point(lambda a: min(255, max(0, a - 200) * 5)))
            image = image.crop(image.getbbox())
            # À 90 px de large, ses ombres le feraient paraître gris dans un ciel clair.
            alpha = image.getchannel("A")
            image = Image.blend(image, Image.new("RGBA", image.size, "white"), 0.55)
            image.putalpha(alpha)
            image.resize((360, round(360 * image.height / image.width)), Image.LANCZOS).save(IMAGES / "nuage.png", optimize=True)
            continue
        # Le bas en trop n'est que du sol : on garde le haut de l'image.
        haut = round(image.width * TAILLE[1] / TAILLE[0])
        image = image.convert("RGB").crop((0, 0, image.width, haut)).resize(TAILLE, Image.LANCZOS)
        # Pas de palette : 256 couleurs marquent le ciel de paliers ou de grain. Le jeu livré est compressé à l'import.
        image.save(IMAGES / f"{lieu}.png", optimize=True)
    return 0


def planche(sortie: Path) -> int:
    large, haut = 800, 401
    feuille = Image.new("RGB", (2 * large + 12, 5 * (haut + 26)), "white")
    stylo = ImageDraw.Draw(feuille)
    for i, lieu in enumerate(LIEUX):
        coin = (i % 2 * (large + 12), i // 2 * (haut + 26) + 22)
        feuille.paste(Image.open(IMAGES / f"{lieu}.png").convert("RGB").resize((large, haut), Image.LANCZOS), coin)
        stylo.text((coin[0] + 4, coin[1] - 16), f"{i + 1:02d} {lieu}", fill="black")
    feuille.save(sortie)
    return 0


def _agitation(image: Image.Image) -> float:
    """Force moyenne des bords : un sol calme en a très peu, un objet ou un motif la fait monter."""
    return ImageStat.Stat(image.convert("L").filter(ImageFilter.GaussianBlur(1.5)).filter(ImageFilter.FIND_EDGES)
                          .crop((4, 4, image.width - 4, image.height - 4))).mean[0]


def controler() -> int:
    fautes = [f"en trop : {f.name}" for f in IMAGES.glob("*.png") if f.stem not in [*LIEUX, "nuage"]]
    for lieu in LIEUX:
        fichier = IMAGES / f"{lieu}.png"
        image = Image.open(fichier).convert("RGBA")
        # Là où se tiennent les Mons et l'ennemi : des pieds au bas de la page.
        sol = _agitation(image.crop((200, 500, 1240, TAILLE[1])))
        print(f"{lieu:18} {fichier.stat().st_size // 1024:5} Ko · sol {sol:.2f}")
        if "compress/mode=1" not in Path(f"{fichier}.import").read_text("utf-8"):
            fautes.append(f"{lieu} : import sans compression, le jeu livré grossirait")
        if image.size != TAILLE:
            fautes.append(f"{lieu} : taille {image.size}")
        if fichier.stat().st_size > POIDS_MAX:
            fautes.append(f"{lieu} : trop lourd")
        if image.getextrema()[3][0] < 255:
            fautes.append(f"{lieu} : pas opaque")
        if sol > 3:
            fautes.append(f"{lieu} : sol trop chargé")
    print("\n".join(fautes) or "décors conformes")
    return int(bool(fautes))


def principal(argv: list[str]) -> int:
    if len(argv) >= 2 and argv[0] in ("generer", "preparer"):
        return {"generer": generer, "preparer": preparer}[argv[0]](Path(argv[1]), argv[2:] or [*LIEUX, "nuage"])
    if len(argv) == 2 and argv[0] == "planche":
        return planche(Path(argv[1]))
    if argv == ["controler"]:
        return controler()
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(principal(sys.argv[1:]))
