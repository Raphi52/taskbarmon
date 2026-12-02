# Police de l'interface : Noto Sans SC

Une seule police pour les trois langues du jeu (anglais, chinois simplifié, français) : ses glyphes couvrent le
latin accentué et les sinogrammes simplifiés. `tests/interface/test_traductions.gd` vérifie qu'elle a chaque
caractère affiché (textes traduits et noms des espèces) : pas de carré vide à l'écran.

| | |
|---|---|
| Fichier | `NotoSansSC-Regular.otf` (Noto Sans SC, version 2.004, sous-ensemble chinois simplifié, OpenType CFF) |
| Auteurs | Adobe et Google (projet Noto CJK) |
| Source | <https://github.com/notofonts/noto-cjk/raw/main/Sans/SubsetOTF/SC/NotoSansSC-Regular.otf> |
| Version amont | commit `165c01b46ea533872e002e0785ff17e44f6d97d8` du dépôt notofonts/noto-cjk (2021-04-30) |
| SHA-256 | `faa6c9df652116dde789d351359f3d7e5d2285a2b2a1f04a2d7244df706d5ea9` |
| Licence | SIL Open Font License 1.1 — texte complet dans [`OFL.txt`](OFL.txt), copié de <https://raw.githubusercontent.com/notofonts/noto-cjk/main/Sans/LICENSE> |
| Téléchargée le | 2026-12-02 |

L'OFL permet d'utiliser, d'embarquer et de redistribuer la police avec un jeu, gratuit ou payant, à condition de
garder la licence avec elle (`OFL.txt`) et de ne pas vendre la police seule. Le gras des titres est fait par Godot
(`FontVariation`, épaississement) : un seul fichier de police à charger.
