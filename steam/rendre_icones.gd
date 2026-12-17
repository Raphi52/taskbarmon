## Rendu hors partie, sans sauvegarde. Commandes et bureau caché dans steam/CATALOGUE.md.
extends SceneTree

const Jeu := preload("res://scripts/jeu/jeu.gd")
const Creature := preload("res://scripts/jeu/creature_jeu.gd")
const GRANDE := 2048
const PETITE := 200
## Un pixel du portrait de 512 px occupe 3 × 3 pixels. La marge laisse passer l’étoile et l’ombre.
const SOURCE := 512
const ZOOM := 3
const MARGE := (GRANDE - SOURCE * ZOOM) >> 1
const CASE := Vector2i(222, 250)
const COLONNES := 6


static func taille_planche(nombre: int) -> Vector2i:
	return Vector2i(CASE.x * COLONNES, CASE.y * ceili(float(nombre) / COLONNES))


func _initialize() -> void:
	ProjectSettings.set_setting("taskbar_mon/sans_steam", true)
	process_frame.connect(_lancer, CONNECT_ONE_SHOT)


func _lancer() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 3 or args[0] != "--sans-steam" or args[1] not in ["--rendre", "--verifier"]:
		_echec("Attendu : -- --sans-steam (--rendre|--verifier) <dossier>")
		return
	var dossier := args[2].replace("\\", "/").simplify_path()
	var rendu := args[1] == "--rendre"
	if not dossier.is_absolute_path() or not dossier.get_base_dir().ends_with("/.outils/preparation-steam") \
			or not RegEx.create_from_string("^[a-zA-Z0-9_-]+$").search(dossier.get_file()):
		_echec("Dossier attendu sous .outils/preparation-steam/")
		return
	if rendu:
		if DisplayServer.get_name() == "headless":
			_echec("Le rendu exige le bureau caché.")
			return
		var parent := dossier.get_base_dir()
		if DirAccess.make_dir_recursive_absolute(parent) != OK or DirAccess.make_dir_absolute(dossier) != OK \
				or DirAccess.make_dir_absolute(dossier.path_join("icones")) != OK:
			_echec("Le rendu exige un dossier neuf : " + dossier)
			return
	var jeu := Jeu.new() # Jamais ajouté à la scène : aucune lecture ni écriture de sauvegarde.
	jeu.partie = Jeu.Partie.new()
	var nombre := jeu.partie.especes.size() * 3
	var erreur := await _traiter(jeu, dossier, rendu)
	jeu.free()
	if not erreur.is_empty():
		_echec(erreur)
		return
	print("CATALOGUE_OK %d variantes, %d PNG et planche" % [nombre, 2 * nombre])
	quit(0)


func _echec(message: String) -> void:
	printerr("CATALOGUE_ERREUR " + message)
	quit(1)


static func portrait(jeu: Jeu, item: Dictionary) -> Creature:
	var fiche: Dictionary = jeu.partie.especes[item.espece]
	var visuel := Creature.new()
	visuel.configurer(fiche, item, jeu.decalage_teinte(fiche, int(item.variante)))
	visuel.process_mode = Node.PROCESS_MODE_DISABLED
	visuel._etincelles.process_mode = Node.PROCESS_MODE_DISABLED
	visuel._etincelles.temps = PI / 6.0 # Première étoile à son éclat maximal.
	visuel.position = Vector2(GRANDE * 0.5, GRANDE - MARGE)
	visuel.scale = Vector2.ONE * (SOURCE * ZOOM / Creature.HAUTEUR_IMAGE)
	return visuel


static func miniature(grande: Image) -> Image:
	var petite := grande.duplicate() as Image
	# Les niveaux intermédiaires préservent les aplats du jeu à cette réduction de 10,24×.
	petite.resize(PETITE, PETITE, Image.INTERPOLATE_TRILINEAR)
	return petite


static func meme_paire(grande: Image, petite: Image) -> bool:
	return miniature(grande).get_data() == petite.get_data()


## Contrôle la version 2048 à partir du dessin du jeu, même sans processeur graphique.
## Le centre de chaque bloc de 3 × 3 correspond exactement au pixel original.
## Le carré central exclut les étincelles, l’ombre et le bord transparent du dessin.
static func teinte_fidele(grande: Image, dessin: Image, teinte: Color) -> bool:
	if dessin.get_size() != Vector2i(SOURCE, SOURCE) or grande.get_size() != Vector2i(GRANDE, GRANDE):
		return false
	var compares := 0
	var erreurs := Vector3.ZERO
	for y: int in range(144, 369, 16):
		for x: int in range(144, 369, 16):
			var couleur := dessin.get_pixel(x, y) * teinte
			# Le cœur du dessin est lui aussi légèrement translucide.
			if couleur.a < 0.5:
				continue
			var pixel := grande.get_pixel(MARGE + x * ZOOM + 1, MARGE + y * ZOOM + 1)
			if pixel.a8 != couleur.a8:
				return false
			var ecart := Vector3(pixel.r - couleur.r, pixel.g - couleur.g, pixel.b - couleur.b) * 255.0
			erreurs += ecart * ecart
			compares += 1
	# Les deux conversions d’alpha arrondissent les canaux sur 8 bits. Sur chaque canal,
	# exiger une erreur quadratique moyenne d’au plus un cran, sans compensation des signes.
	return compares > 0 and erreurs[erreurs.max_axis_index()] <= compares


static func defaut(image: Image, taille: int, vus: Dictionary) -> String:
	if image == null or image.get_size() != Vector2i(taille, taille) or image.get_format() != Image.FORMAT_RGBA8:
		return "dimensions ou canal alpha"
	var zone := image.get_used_rect()
	if zone.size.x < taille * 0.5 or zone.size.y < taille * 0.5:
		return "dessin absent ou trop petit"
	if not Rect2i(1, 1, taille - 2, taille - 2).encloses(zone):
		return "fond opaque ou dessin coupé"
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(image.get_data())
	var empreinte := h.finish().hex_encode()
	if vus.has(empreinte):
		return "pixels en double"
	vus[empreinte] = true
	return ""


func _traiter(jeu: Jeu, dossier: String, rendu: bool) -> String:
	var items: Array = Jeu.Partie.lire_json("res://steam/itemdefs.json").get("items", [])
	var rares: Array = items.filter(func(i: Dictionary) -> bool: return i.type == "item" and i.has("espece"))
	if rares.is_empty() or rares.size() != 3 * jeu.partie.especes.size() or jeu.partie.reglages.get("rares", {}).get("teintes", []).size() != 3:
		return "Trois variantes par espèce et trois teintes attendues"
	var taille_attendue := taille_planche(rares.size())
	var variantes := {}
	rares.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.itemdefid < b.itemdefid)
	var icones := dossier.path_join("icones")
	var vus: Dictionary = {}
	var empreintes: Dictionary = {}
	var ids: Dictionary = {}
	var planche: SubViewport
	if rendu:
		planche = _surface(taille_attendue)
		var fond := ColorRect.new()
		fond.color = Color(rares[0].background_color)
		fond.size = taille_attendue
		planche.add_child(fond)
	for index: int in rares.size():
		var item: Dictionary = rares[index]
		if ids.has(int(item.itemdefid)) or variantes.has([item.espece, item.variante]) \
				or not jeu.partie.especes.has(item.espece) \
				or item.variante not in [1.0, 2.0, 3.0]:
			return "identifiant en double, espèce ou variante inconnue"
		ids[int(item.itemdefid)] = true
		variantes[[item.espece, item.variante]] = true
		var visuel := portrait(jeu, item)
		var dessin := Image.new()
		if visuel.texture == null or dessin.load_png_from_buffer(FileAccess.get_file_as_bytes(visuel.texture.resource_path)) != OK:
			visuel.free()
			return "illustration du jeu absente : " + item.name
		var teinte := visuel.self_modulate
		empreintes[str(int(item.itemdefid))] = item.name
		var chemin := icones.path_join("%d-" % int(item.itemdefid))
		if rendu:
			var image := await _dessiner(visuel)
			if image.save_png(chemin + "2048.png") != OK or miniature(image).save_png(chemin + "200.png") != OK:
				return "écriture impossible : " + chemin
		else:
			visuel.free()
		var paire: Array[Image] = []
		for taille: int in [GRANDE, PETITE]:
			var fichier := chemin + str(taille) + ".png"
			if not FileAccess.file_exists(fichier):
				return "PNG absent : " + fichier
			var png := Image.new()
			if png.load_png_from_buffer(FileAccess.get_file_as_bytes(fichier)) != OK:
				return "PNG illisible : " + fichier
			var erreur := defaut(png, taille, vus)
			if erreur != "":
				return fichier + " : " + erreur
			if taille == GRANDE and not teinte_fidele(png, dessin, teinte):
				return fichier + " : illustration ou teinte différente du jeu"
			empreintes[fichier.get_file()] = FileAccess.get_sha256(fichier)
			paire.append(png)
		if not meme_paire(paire[0], paire[1]):
			return "miniature différente du grand format : " + chemin + "200.png"
		if rendu:
			_case(planche, index, item, paire[1])
	if vus.size() != 2 * rares.size() or DirAccess.get_files_at(icones).size() != 2 * rares.size() or not DirAccess.get_directories_at(icones).is_empty():
		return "%d fichiers exactement attendus dans icones/" % (2 * rares.size())
	var fichier_planche := dossier.path_join("planche.png")
	if rendu:
		planche.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		if planche.get_texture().get_image().save_png(fichier_planche) != OK:
			return "écriture de la planche impossible"
		planche.free()
	var controle := Image.new()
	if not FileAccess.file_exists(fichier_planche) or controle.load(fichier_planche) != OK or controle.get_size() != taille_attendue:
		return "planche absente ou incorrecte"
	# Une paire remplacée ensemble ou une planche périmée ne doivent pas passer pour le rendu relu.
	empreintes["planche.png"] = FileAccess.get_sha256(fichier_planche)
	var manifeste := dossier.path_join("rendu.json")
	if rendu:
		var fichier := FileAccess.open(manifeste, FileAccess.WRITE)
		if fichier == null:
			return "écriture du manifeste impossible"
		fichier.store_string(JSON.stringify(empreintes, "\t") + "\n")
		fichier.close()
	if Jeu.Partie.lire_json(manifeste) != empreintes:
		return "empreintes du rendu incohérentes"
	return ""


func _surface(taille: Vector2i) -> SubViewport:
	var surface := SubViewport.new()
	surface.size = taille
	surface.disable_3d = true
	surface.transparent_bg = true
	surface.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(surface)
	return surface


func _dessiner(visuel: Creature) -> Image:
	var surface := _surface(Vector2i(GRANDE, GRANDE))
	surface.add_child(visuel)
	surface.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	# Le viewport prémultiplie les bords par l'alpha. Le PNG attend les couleurs droites.
	# https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/canvas_item_shader.html
	var sortie := _surface(surface.size)
	var copie := TextureRect.new()
	copie.texture = surface.get_texture()
	var materiau := ShaderMaterial.new()
	materiau.shader = Shader.new()
	materiau.shader.code = """shader_type canvas_item;
		render_mode blend_disabled;
		void fragment() {
			COLOR.rgb /= max(COLOR.a, 1.0 / 255.0);
		}"""
	copie.material = materiau
	sortie.add_child(copie)
	sortie.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image := sortie.get_texture().get_image()
	sortie.free()
	surface.free()
	image.convert(Image.FORMAT_RGBA8)
	return image


func _case(planche: SubViewport, index: int, item: Dictionary, image: Image) -> void:
	var origine := Vector2i(index % COLONNES, floori(float(index) / COLONNES)) * CASE
	var icone := TextureRect.new()
	icone.texture = ImageTexture.create_from_image(image)
	icone.position = origine + Vector2i(11, 6)
	planche.add_child(icone)
	var texte := Label.new()
	texte.text = "%d   %s" % [int(item.itemdefid), item.name]
	texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var police := texte.get_theme_font("font")
	var taille := 15
	while police.get_string_size(texte.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > CASE.x - 8:
		taille -= 1
		if taille <= 0:
			break
	texte.add_theme_font_size_override("font_size", taille)
	texte.position = origine + Vector2i(0, 209)
	texte.size.x = CASE.x
	planche.add_child(texte)
