## Rendu lisse des créatures (AGENTS.md, Style et Images) : une image 512 px est réduite à ~48 px avec le filtre
## linéaire et ses mipmaps, jamais en Nearest (project.godot : default_texture_filter et [importer_defaults]).
extends "res://tests/cas_de_test.gd"

## Une créature telle que la sort outils-art/chaine.py (512 × 512, bords lissés), importée par Godot comme les vraies.
const IMAGE_ESSAI := "res://tests/donnees/creature_essai.png"


func test_filtre_lineaire_avec_mipmaps_par_defaut() -> void:
	var racine: Window = (Engine.get_main_loop() as SceneTree).root
	verifier_egal(racine.canvas_item_default_texture_filter,
		Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "filtre par défaut des images 2D")


func test_une_image_importee_a_ses_mipmaps() -> void:
	var texture: Texture2D = load(IMAGE_ESSAI) as Texture2D
	verifier(texture != null, "image d'essai chargée")
	if texture == null:
		return
	verifier_egal(Vector2i(texture.get_size()), Vector2i(512, 512), "taille de l'image d'essai")
	var image: Image = texture.get_image()
	verifier(image != null and image.has_mipmaps(), "mipmaps générées à l'import")
