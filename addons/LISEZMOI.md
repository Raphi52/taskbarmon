# Extensions du moteur

## `godotsteam/` — GodotSteam GDExtension 4.24

Le lien entre Godot et Steam. Le jeu ne l'appelle jamais directement : tout passe par
`scripts/en_ligne/service_en_ligne.gd` (autoload `ServiceEnLigne`), qui retombe sur un faux service local quand Steam
est absent.

| | |
|---|---|
| Version | **GodotSteam 4.24**, « GodotSteam GDExtension 4.4+ », basée sur le **Steamworks SDK 1.65** |
| Godot | 4.4 et plus (`compatibility_minimum = "4.4"`) ; essayée ici avec Godot 4.7.2 |
| Fiche | bibliothèque d'extensions de Godot, asset 2445 : <https://godotengine.org/asset-library/asset/2445> (publiée le 2026-11-10) |
| Archive téléchargée le 2026-12-02 | <https://codeberg.org/godotsteam/godotsteam/archive/363010b702c34a454178c80ead87f45127608460.zip> |
| SHA-256 de l'archive | `d21d7b7a85afedf3cc3294d27bdaf0748c1e70c50f443de4926dc5af04679d8c` |
| Dépôt | <https://codeberg.org/godotsteam/godotsteam>. L'ancien <https://github.com/GodotSteam/GodotSteam> est archivé depuis le 2026-11-10 (« This repository has been moved to Codeberg ») |
| Documentation | <https://godotsteam.com> |
| Licence | MIT (`godotsteam/license.md`) ; `steam_api64.dll` est la bibliothèque de Valve livrée avec le Steamworks SDK |

### Ce qui a été gardé de l'archive

Le jeu vit sur la barre des tâches de **Windows 64 bits** : seuls ces fichiers sont dans le dépôt, tels quels.

| Fichier | SHA-256 |
|---|---|
| `godotsteam/godotsteam.gdextension` (non modifié) | `f02059cdf3199a97ab2abfb88ba226af500402f7f9053daa09c158d6b47eda77` |
| `godotsteam/win64/libgodotsteam.windows.template_debug.x86_64.dll` | `c9ef4ddac020505bc6b609a85458998ae41c498c2f55246585decab23e4e93ab` |
| `godotsteam/win64/libgodotsteam.windows.template_release.x86_64.dll` | `176a0cc3b9c8e0f29c58126a98f0ed28eb772d0c859aaa8f894011bd54c94873` |
| `godotsteam/win64/steam_api64.dll` | `8de54d32508e216c9135b8bf025749243d44e404c1c22a8e5fe35acecabe7a9c` |
| `godotsteam/license.md`, `godotsteam/readme.md` | textes de l'archive |

Laissés de côté : les bibliothèques Linux, macOS, Android et Windows 32 bits, et le greffon d'éditeur « GodotSteam
GDExtension Updater » (il ne sert qu'à mettre l'extension à jour, pas à utiliser Steam). Pour une autre plateforme,
reprendre son dossier dans la même archive : `godotsteam.gdextension` le liste déjà.

### Vérifier

- Sans Steam (faux Steam) : `powershell -NoProfile -ExecutionPolicy Bypass -File lancer-tests.ps1` (code 0).
  `tests/steam/test_service_steam.gd` vérifie aussi que le faux Steam a les mêmes méthodes, arguments et signaux que
  la vraie classe `Steam` chargée depuis ce dossier.
- Avec le vrai Steam (client lancé et connecté), app de test 480 :
  `.outils/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path . -s res://tests/steam/sonde_steam.gd`
  (code 0). Ne pas recopier sa sortie brute : la ligne `SetMinidumpSteamID` de Steam montre l'identifiant du compte.

### Mettre à jour

Prendre la nouvelle archive sur la fiche 2445 (ou les versions de <https://codeberg.org/godotsteam/godotsteam/releases>),
remplacer les fichiers ci-dessus, noter ici version, adresse et empreintes, puis rejouer les deux vérifications.
