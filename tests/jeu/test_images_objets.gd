## Chaque objet du jeu a son image de la fabrique (outils-art/objets.py), et aucune image n'est orpheline.
extends "res://tests/cas_de_test.gd"

const Partie := preload("res://scripts/jeu/partie.gd")
const Objets := preload("res://scripts/interface/objets_equipement.gd")
const Style := preload("res://scripts/interface/style.gd")
const Talents := preload("res://scripts/interface/talents_village.gd")
const COTE := 256


func _json(chemin: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(chemin))


func _images(dossier: String) -> Array[String]:
	var noms: Array[String] = []
	for fichier: String in DirAccess.get_files_at(dossier):
		if fichier.ends_with(".png"):
			noms.append(fichier.get_basename())
	noms.sort()
	return noms


## Recettes, ressources, essences des biomes et œuf de chaque métier.
func _attendus() -> Array[String]:
	var partie := Partie.new()
	var noms: Array[String] = []
	noms.assign(_json("res://donnees/recettes.json").recettes.keys())
	noms.append_array(["minerai", "recolte", "outils", "plats"])
	for biome: Dictionary in _json("res://donnees/aventure.json").biomes:
		noms.append(biome.essence)
	for espece: Dictionary in partie.especes.values():
		if not noms.has("oeuf-" + espece.metier):
			noms.append("oeuf-" + espece.metier)
	noms.sort()
	return noms


## Rien de coupé, un trait noir autour, et la réduction lissée jusqu'à 48 px.
func _verifier_image(texture: Texture2D, nom: String) -> void:
	verifier(texture is CompressedTexture2D, "image absente " + nom)
	if texture == null:
		return
	var image := texture.get_image()
	verifier(image.has_mipmaps(), "mipmaps " + nom)
	if image.is_compressed():
		image.decompress()
	var cadre := image.get_used_rect()
	verifier(cadre.position.x > 0 and cadre.position.y > 0 and cadre.end.x < image.get_width()
		and cadre.end.y < image.get_height(), "rien de coupé " + nom)
	verifier(maxi(cadre.size.x, cadre.size.y) >= image.get_width() * 0.85, "lisible en petit " + nom)
	var bord := 0
	var noirs := 0
	for y: int in range(cadre.position.y, cadre.end.y, 4):
		for x: int in range(cadre.position.x, cadre.end.x):
			if image.get_pixel(x, y).a > 0.9:
				bord += 1
				noirs += int(image.get_pixel(x, y).v < 0.35)
				break
	verifier(noirs >= bord * 0.8, "contour noir %s : %d sur %d" % [nom, noirs, bord])


func test_chaque_objet_a_son_image_et_aucune_orpheline() -> void:
	var attendus := _attendus()
	verifier_egal(attendus.size(), 35, "24 équipements, 4 ressources, 3 essences, 4 œufs")
	verifier_egal(_images("res://assets/objets"), attendus, "une image par objet, aucune de trop")
	for id: String in attendus:
		var texture := Objets.illustration(id)
		_verifier_image(texture, id)
		if texture != null:
			verifier_egal(Vector2i(texture.get_size()), Vector2i(COTE, COTE), "taille " + id)


func test_accessoires_sans_orphelin() -> void:
	var fiches: Dictionary = _json("res://donnees/cosmetiques.json").objets
	var noms: Array[String] = []
	noms.assign(fiches.keys())
	noms.sort()
	verifier_egal(_images("res://assets/cosmetiques"), noms, "une image par accessoire, aucune de trop")
	for id: String in noms:
		_verifier_image(load(fiches[id].image), id)


func test_oeuf_au_motif_du_metier() -> void:
	_verifier_image(Style.oeuf(), "œuf sans métier")
	var vues: Array[Texture2D] = []
	for metier: String in ["mine", "ferme", "atelier", "cuisine"]:
		var oeuf := Style.oeuf(metier)
		verifier(oeuf != Style.oeuf() and not vues.has(oeuf), "œuf distinct " + metier)
		vues.append(oeuf)


func test_images_de_l_arbre_du_village() -> void:
	for id: String in Talents.DESSIN:
		verifier(ResourceLoader.exists("res://assets/%s.png" % Talents.DESSIN[id][2]), "image du talent " + id)
