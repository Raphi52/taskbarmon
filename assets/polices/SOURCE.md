# Polices de l'interface : Nunito, puis Noto Sans SC

`scripts/interface/style.gd` (`fonte`) écrit tout avec Nunito, ronde et de graisse variable. Ce qu'elle n'a pas (les
sinogrammes) passe à Noto Sans SC.

## Nunito

| | |
|---|---|
| Fichier | `Nunito.ttf` (axe de graisse 200 à 1000) |
| Auteurs | The Nunito Project Authors |
| Source | <https://github.com/googlefonts/nunito>, copie de la maquette `art/cible/Nunito.ttf` |
| SHA-256 | `bb55a5ca5c2042335b3991af27c4d0705d0ef41cac6164ac737fd8f2a1e85207` |
| Licence | SIL Open Font License 1.1 — texte complet dans [`OFL-nunito.txt`](OFL-nunito.txt) |
| Ajoutée le | 2026-12-25 |

## Noto Sans SC

Ses glyphes couvrent les sinogrammes simplifiés et le latin accentué. `tests/interface/test_traductions.gd` vérifie qu'elle a chaque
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
garder la licence avec elle et de ne pas vendre la police seule. Le gras chinois est fait par Godot (`FontVariation`,
épaississement) ; celui de Nunito vient de son axe de graisse.
