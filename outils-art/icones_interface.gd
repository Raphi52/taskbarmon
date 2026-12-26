## Découpe les icônes de l'interface dans leurs planches dessinées par ChatGPT (3D cartoon à contour noir) :
## art/sources/interface/planches/<planche>.png → assets/interface/<nom>.png, 128 px, détourée, centrée, même encombrement.
## Une planche range ses icônes en grille ; la coupe suit le couloir le plus vide, jamais une icône.
## Lancer : Godot --headless --path . --script outils-art/icones_interface.gd, puis --import.
extends SceneTree

const SOURCES := "res://art/sources/interface/planches/"
const IMAGES := "res://assets/interface/"
const COTE := 128
const MARGE := 3
## Planche → ses rangées d'icônes.
const PLANCHES := {
	"onglets": [["aventure", "equipe", "inventaire"], ["expedition", "collection", "village"], ["atelier", "ressources", "reglages"]],
	"metiers": [["metier-mine", "metier-ferme", "metier-atelier"], ["metier-cuisine", "combat", "recolte"], ["cadenas", "trophee", "carnet"]],
	"crayon": [["crayon"]],
	"talents": [["talents"]],
}
## Sous cette opacité, un pixel est une poussière du détourage.
const POUSSIERE := 0.25
const ENCRE := Color("0d0b12")


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(IMAGES)
	for planche: String in PLANCHES:
		var image := Image.load_from_file(ProjectSettings.globalize_path(SOURCES + planche + ".png"))
		if image == null:
			push_error("Planche absente : " + planche)
			quit(1)
			return
		image.convert(Image.FORMAT_RGBA8)
		_nettoyer(image)
		var rangees: Array = PLANCHES[planche]
		var y := _coupes(image, Rect2i(Vector2i.ZERO, image.get_size()), rangees.size(), true)
		for r: int in rangees.size():
			var bande := Rect2i(0, y[r], image.get_width(), y[r + 1] - y[r])
			var x := _coupes(image, bande, rangees[r].size(), false)
			for c: int in rangees[r].size():
				var icone := _cadrer(image.get_region(Rect2i(x[c], bande.position.y, x[c + 1] - x[c], bande.size.y)))
				var fichier: String = IMAGES + rangees[r][c] + ".png"
				if icone.save_png(fichier) != OK:
					push_error("Icône non écrite : " + fichier)
					quit(1)
					return
				print(planche, " → ", fichier)
	quit()


## Le bord à demi transparent prend la couleur du contour : aucun liseré clair quand le jeu réduit l'icône.
static func _nettoyer(image: Image) -> void:
	for y: int in image.get_height():
		for x: int in image.get_width():
			var p := image.get_pixel(x, y)
			if p.a < POUSSIERE:
				image.set_pixel(x, y, Color(ENCRE, 0.0))
			elif p.a < 0.98:
				image.set_pixel(x, y, Color(ENCRE, p.a))


## Les bords des `parts` cases : près de chaque limite égale, la ligne la moins couverte.
static func _coupes(image: Image, cadre: Rect2i, parts: int, horizontales: bool) -> Array[int]:
	var longueur := cadre.size.y if horizontales else cadre.size.x
	var travers := cadre.size.x if horizontales else cadre.size.y
	var coupes: Array[int] = [cadre.position.y if horizontales else cadre.position.x]
	@warning_ignore("integer_division")
	var jeu := longueur / parts / 6
	for i: int in range(1, parts):
		@warning_ignore("integer_division")
		var ideal := longueur * i / parts
		var meilleure := ideal
		var moindre := INF
		for d: int in range(-jeu, jeu + 1):
			var poids := absf(d) * 0.001
			for t: int in travers:
				var p := Vector2i(t, ideal + d) if horizontales else Vector2i(ideal + d, t)
				poids += image.get_pixelv(cadre.position + p).a
			if poids < moindre:
				moindre = poids
				meilleure = ideal + d
		coupes.append(coupes[0] + meilleure)
	coupes.append(coupes[0] + longueur)
	return coupes


## Le dessin seul, au milieu d'un carré, avec la même marge pour toutes.
static func _cadrer(case: Image) -> Image:
	var dessin := case.get_region(case.get_used_rect())
	var place := COTE - 2 * MARGE
	var echelle := place / float(maxi(dessin.get_width(), dessin.get_height()))
	dessin.resize(maxi(1, roundi(dessin.get_width() * echelle)), maxi(1, roundi(dessin.get_height() * echelle)), Image.INTERPOLATE_LANCZOS)
	var icone := Image.create_empty(COTE, COTE, false, Image.FORMAT_RGBA8)
	icone.fill(Color(ENCRE, 0.0))
	@warning_ignore("integer_division")
	icone.blit_rect(dessin, Rect2i(Vector2i.ZERO, dessin.get_size()), (Vector2i(COTE, COTE) - dessin.get_size()) / 2)
	return icone
