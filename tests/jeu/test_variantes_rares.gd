## Les dessins importés et le parcours de la patte jusqu'au bon exemplaire.
extends "res://tests/cas_de_test.gd"

const Bande := preload("res://scripts/bande.gd")
const Jeu := preload("res://scripts/jeu/jeu.gd")
const Parcours := preload("res://tests/interface/test_parcours_carnet.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")

var parcours := Parcours.new()


func test_trente_textures_rares_referencees_et_distinctes() -> void:
	var partie := Jeu.Partie.new()
	var dessins := {}
	for id: String in partie.especes:
		var fiche: Dictionary = partie.especes[id]
		var racine := "res://assets/creatures/%s/stade1" % id
		verifier_egal(fiche.get("images", {}).get("stade1"), racine + ".png", "original " + id)
		verifier_egal(fiche.get("variantes", []).size(), 3, "trois variantes " + id)
		var original := (load(racine + ".png") as Texture2D).get_image()
		for v: Dictionary in fiche.get("variantes", []):
			var chemin := racine + "-v%d.png" % v.indice
			verifier_egal(v.stade1, chemin, "référence " + chemin)
			verifier_egal(v.brillante, v.indice == 3, "brillante " + chemin)
			verifier(partie.decalage_teinte(fiche, v.indice) > 0, "teinte de repli " + chemin)
			var texture := CreatureJeu.charger_image(fiche, 1, v.indice)
			verifier_egal(texture.resource_path, chemin, "PNG réellement choisi")
			var image := texture.get_image()
			verifier_egal(image.get_size(), Vector2i(512, 512), chemin)
			verifier(image.has_mipmaps() and image.detect_alpha() != Image.ALPHA_NONE, "alpha et lissage")
			verifier_egal(image.get_used_rect(), original.get_used_rect(), "cadrage " + chemin)
			var pixels := image.get_data()
			verifier(pixels != original.get_data(), "différente du commun " + chemin)
			dessins[hash(pixels)] = true
	verifier_egal(dessins.size(), 30, "trente dessins distincts")


## Une rare ternie (corps gris, olive ou kaki) ne vaut rien : couleur franche, ou platine clair.
func test_rares_eclatantes() -> void:
	var partie := Jeu.Partie.new()
	for id: String in partie.especes:
		var fiche: Dictionary = partie.especes[id]
		var original := _pixels(CreatureJeu.charger_image(fiche, 1, 0))
		for v: Dictionary in fiche.get("variantes", []):
			var rare := _pixels(CreatureJeu.charger_image(fiche, 1, v.indice))
			var couleur := 0.0
			var clarte := 0.0
			var corps := 0
			for y: int in range(0, 512, 6):
				for x: int in range(0, 512, 6):
					var c := rare.get_pixel(x, y)
					var avant := original.get_pixel(x, y)
					if c.a > 0.5 and maxf(absf(c.r - avant.r), maxf(absf(c.g - avant.g), absf(c.b - avant.b))) > 0.06:
						corps += 1
						couleur += c.s * c.v
						clarte += c.v
			var cas := "%s %s" % [id, v.teinte]
			verifier(corps > 250, "corps recoloré " + cas)
			verifier(clarte / corps > 0.65, "corps clair %s : %.2f" % [cas, clarte / corps])
			if v.teinte != "platine":
				verifier(couleur / corps > 0.42, "couleur franche %s : %.2f" % [cas, couleur / corps])


static func _pixels(texture: Texture2D) -> Image:
	var image := texture.get_image()
	image.clear_mipmaps()
	if image.is_compressed():
		image.decompress()
	return image


func test_repli_hsv_isole_et_retour_au_materiau_initial() -> void:
	var fiche := {"id": "essai", "images": {"stade1": "res://assets/creatures/bouloche/stade1.png"}}
	for encrer: bool in [true, false]:
		var mon := CreatureJeu.new()
		var initial := Bande.encrage() if encrer else null
		mon.material = initial
		mon.configurer(fiche, {"variante": 2}, 0.6)
		var rendu := mon.material as ShaderMaterial
		verifier(mon.self_modulate == Color.WHITE and rendu != null and rendu != initial, "aucun filtre RVB")
		if rendu != null:
			verifier_egal(rendu.get_shader_parameter("encrer"), encrer, "contour de la bande uniquement")
			verifier(is_equal_approx(rendu.get_shader_parameter("rotation_hsv"), 0.6), "rotation demandée")
		verifier_egal(Bande.encrage().get_shader_parameter("rotation_hsv"), 0.0, "aucune fuite aux voisines")
		mon.configurer({"id": "bouloche"}, {"variante": 1}, 0.33)
		verifier_egal(mon.material, initial, "pas de filtre sur une rare dédiée")
		mon.configurer(fiche, {}, 0.0)
		verifier_egal(mon.material, initial, "retour à la commune")
		mon.free()


func _scene() -> void:
	parcours.essai._monter_neuve()
	parcours.essai._vue("aventure")


func _patte() -> void:
	var ui := parcours.essai.ui
	var point := ui.centre_du_bouton() + Vector2(-7, -7)
	verifier(ui.sur_le_bouton(point), "l'étoile appartient à la patte")
	parcours.essai._clic(point)
	# Même souris que pour le carnet : la fenêtre Windows n'a pas de curseur sans écran.
	parcours.vue = ui.panneau()
	parcours.souris = SubViewport.new()
	parcours.souris.size = Parcours.Panneau.TAILLE
	ui.fenetre_panneau().add_child(parcours.souris)
	parcours.vue.reparent(parcours.souris)
	parcours.souris.notify_mouse_entered()
	parcours._disposer(parcours.vue)


func _fin() -> void:
	parcours._fin()
	echecs.append_array(parcours.echecs)


func test_alerte_persistante_et_fiche_du_bon_exemplaire() -> void:
	_scene()
	var jeu := parcours.essai.jeu
	var ui := parcours.essai.ui
	jeu.partie.ajouter_rare("bouloche", 3)
	var mon := jeu.partie.ajouter_rare("bouloche", 3)
	jeu.affichage.reveler("bouloche", 3, true, mon.uid)
	jeu.affichage.animer(6.0)
	verifier(not jeu.affichage.revelation.visible and not ui.panneau_ouvert(), "aucune fenêtre au travail")
	verifier_egal(ui._decouvertes.size(), 1, "alerte après la fin des cinq secondes")
	_patte()
	var vue := ui.panneau().revelation
	verifier(vue != null and vue.is_visible_in_tree() and vue.portrait.variante == 3, "variante III en grand")
	ui.fermer_panneau()
	_patte()
	vue = ui.panneau().revelation
	verifier(not vue.voir_fiche.disabled, "un clic ailleurs ne perd pas l'annonce")
	parcours._clic(vue.voir_fiche)
	verifier(ui.panneau().fiche_mon.visible and ui.panneau().fiche_mon.uid == mon.uid, "le second exemplaire")
	verifier(ui._decouvertes.is_empty(), "alerte acquittée")
	_fin()


func test_premiere_eclosion_et_annonces_successives() -> void:
	_scene()
	var jeu := parcours.essai.jeu
	var ui := parcours.essai.ui
	for id: String in jeu.partie.especes:
		if not ui.collection.est_obtenue(id):
			jeu.partie.ajouter_creature(id, 1, 0, "eclosion")
			jeu.partie.ajouter_creature(id, 1, 0, "eclosion")
			break
	verifier_egal(ui._decouvertes.size(), 1, "une seule alerte de découverte")
	jeu.affichage.reveler("capioche", 1, false, 0, "instance-en-attente")
	verifier(not ui.panneau_ouvert(), "la seconde annonce ne prend pas le focus")
	_patte()
	verifier_egal(ui.panneau().revelation.portrait.variante, 0, "l'éclosion en premier")
	parcours._clic(ui.panneau().revelation.continuer)
	var rare := ui.panneau().revelation
	verifier(rare.portrait.variante == 1 and rare.voir_fiche.disabled, "pas de fiche Steam inventée")
	parcours._clic(rare.continuer)
	verifier(not ui.panneau_ouvert() and ui._decouvertes.is_empty(), "retour à la bande")
	_fin()
