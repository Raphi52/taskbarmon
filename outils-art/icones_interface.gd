## Rend les icônes de l'interface : art/sources/interface/<nom>.svg (trait blanc, repère 24 × 24) → assets/interface/<nom>.png.
## Le jeu leur donne leur couleur (scripts/interface/style.gd, `icone`).
## Lancer : Godot --headless --path . --script outils-art/icones_interface.gd, puis --import.
extends SceneTree

const SOURCES := "res://art/sources/interface/"
const IMAGES := "res://assets/interface/"
const COTE := 96


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(IMAGES)
	for fichier: String in DirAccess.get_files_at(SOURCES):
		if fichier.get_extension() != "svg":
			continue
		var image := Image.new()
		var erreur := image.load_svg_from_string(FileAccess.get_file_as_string(SOURCES + fichier), COTE / 24.0)
		if erreur == OK:
			# Les pixels vides gardent la couleur du trait : aucun liseré sombre quand le jeu réduit l'image.
			for y: int in image.get_height():
				for x: int in image.get_width():
					image.set_pixel(x, y, Color(1, 1, 1, image.get_pixel(x, y).a))
			erreur = image.save_png(IMAGES + fichier.get_basename() + ".png")
		if erreur != OK:
			push_error("%s : %s" % [fichier, error_string(erreur)])
			quit(1)
			return
		print(fichier, " → ", IMAGES + fichier.get_basename() + ".png")
	quit()
