## Icônes des compétences (art/fiche-de-style.md, « Icônes des compétences ») : une image par id de
## donnees/competences.json dans res://assets/competences/<id>.png, sortie de outils-art/chaine.py nettoyer-icones.
## Chacune existe, s'importe avec ses mipmaps (réduction lissée, jamais Nearest), mesure 128 × 128 et a un fond
## transparent : coins et marge vides.
extends "res://tests/cas_de_test.gd"

const DOSSIER := "res://assets/competences/"
const TAILLE := 128
const MARGE := 3  # outils-art/chaine.py MARGE_ICONE


func _ids() -> Array[String]:
	var donnees: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://donnees/competences.json"))
	var ids: Array[String] = []
	for espece: String in donnees.especes:
		for fiche: Dictionary in donnees.especes[espece].competences:
			ids.append(String(fiche.id))
	return ids


func test_une_icone_par_competence_et_rien_de_plus() -> void:
	var ids := _ids()
	verifier_egal(ids.size(), 200, "200 compétences dans donnees/competences.json")
	var attendus: Array[String] = []
	for id: String in ids:
		attendus.append(id + ".png")
	attendus.sort()
	var presents: Array[String] = []
	for fichier: String in DirAccess.get_files_at(DOSSIER):
		if fichier.get_extension() == "png":
			presents.append(fichier)
	presents.sort()
	verifier_egal(presents, attendus, "les PNG de assets/competences/")


func test_chaque_icone_s_importe_en_128_avec_ses_mipmaps() -> void:
	verifier_egal(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter"), 2,
		"filtre par défaut des images 2D : linéaire avec mipmaps")
	for id: String in _ids():
		var chemin := DOSSIER + id + ".png"
		var reglages := FileAccess.get_file_as_string(chemin + ".import")
		verifier(reglages.contains("mipmaps/generate=true"), id + " : mipmaps à l'import")
		verifier(not reglages.to_lower().contains("nearest"), id + " : jamais Nearest")
		var texture := load(chemin) as Texture2D
		verifier(texture != null, id + " : chargée par Godot")
		if texture == null:
			continue
		verifier_egal(Vector2i(texture.get_size()), Vector2i(TAILLE, TAILLE), id + " : taille")
		var image := texture.get_image()
		verifier(image != null and image.has_mipmaps(), id + " : mipmaps générées")


func test_chaque_icone_a_un_fond_transparent_et_un_dessin() -> void:
	for id: String in _ids():
		var texture := load(DOSSIER + id + ".png") as Texture2D
		if texture == null:
			verifier(false, id + " : introuvable")
			continue
		var image := texture.get_image()
		image.clear_mipmaps()
		if image.is_compressed():
			image.decompress()
		verifier(image.detect_alpha() != Image.ALPHA_NONE, id + " : canal de transparence")
		var visibles_au_bord := 0
		for i: int in TAILLE:
			for j: int in MARGE:
				for p: Vector2i in [Vector2i(i, j), Vector2i(i, TAILLE - 1 - j), Vector2i(j, i), Vector2i(TAILLE - 1 - j, i)]:
					if image.get_pixelv(p).a > 0.0:
						visibles_au_bord += 1
		verifier_egal(visibles_au_bord, 0, id + " : coins et marge transparents")
		var opaques := 0
		for y: int in range(0, TAILLE, 4):
			for x: int in range(0, TAILLE, 4):
				if image.get_pixel(x, y).a > 0.5:
					opaques += 1
		verifier(opaques > 64, id + " : un dessin au milieu (%d points opaques sur 1024)" % opaques)
