## Les dessins importés et le parcours de la patte jusqu'au bon exemplaire.
extends "res://tests/cas_de_test.gd"

const Bande := preload("res://scripts/bande.gd")
const Jeu := preload("res://scripts/jeu/jeu.gd")
const Parcours := preload("res://tests/interface/test_parcours_carnet.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")

var parcours := Parcours.new()


func test_320_portraits_importes_et_distincts() -> void:
	var partie := Jeu.Partie.new()
	var dessins := {}
	for id: String in partie.especes:
		var fiche: Dictionary = partie.especes[id]
		verifier_egal(fiche.get("variantes", []).size(), 3, "trois variantes " + id)
		for stade: int in [1, 2]:
			var cle := "stade%d" % stade
			var racine := "res://assets/creatures/%s/%s" % [id, cle]
			var original := (load(racine + ".png") as Texture2D).get_image()
			for indice: int in 4:
				var chemin := racine + ("" if indice == 0 else "-v%d" % indice) + ".png"
				var source: Dictionary = fiche.images if indice == 0 else fiche.variantes[indice - 1]
				verifier_egal(source[cle], chemin, "référence " + chemin)
				if indice > 0:
					verifier_egal([int(source.indice), source.brillante], [indice, indice == 3], chemin)
					verifier(partie.decalage_teinte(fiche, indice) > 0, "teinte de repli " + chemin)
				var texture := CreatureJeu.charger_image(fiche, stade, indice)
				verifier_egal(texture.resource_path, chemin, "PNG réellement choisi")
				var image := texture.get_image()
				verifier_egal(image.get_size(), Vector2i(512, 512), chemin)
				verifier(image.has_mipmaps() and image.detect_alpha() != Image.ALPHA_NONE, "alpha et lissage")
				verifier_egal(image.get_used_rect(), original.get_used_rect(), "cadrage " + chemin)
				var h := HashingContext.new()
				h.start(HashingContext.HASH_SHA256)
				h.update(image.get_data())
				var empreinte := h.finish().hex_encode()
				verifier(not dessins.has(empreinte), "pixels identiques " + chemin)
				dessins[empreinte] = true
	verifier_egal(dessins.size(), 320, "40 espèces × 2 stades × 4 dessins")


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
	verifier(ui.panneau().fiche_mon.detaillee.is_visible_in_tree() and ui.panneau().fiche_mon.uid == mon.uid, "la fiche du second exemplaire")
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


func test_collection_et_fiche_separent_apparences_et_capture_dans_les_trois_langues() -> void:
	const Souris := preload("res://tests/interface/test_village.gd")
	var langue := TranslationServer.get_locale()
	for code: String in Souris.Langues.CODES:
		Souris.Langues.choisir(code)
		var cas := Souris.new()
		cas._monter()
		var p := cas.p
		var uid: int = p.aventure.boss_vaincus.tricopaga
		var mon := p.trouver(uid).duplicate(true)
		var service := Souris.Inventaire.new()
		service.objets[0].espece = "tricopaga"
		service.objets.append({"objet": "18446744073709551614", "espece": "tricopaga", "variante": 3})
		var vue := cas.panneau
		var f := vue.fiche_mon
		f.service = service
		p.steam.synchroniser(p, service)
		var aspect: int = p.steam.fiches()[1].uid
		cas._disposer(vue)
		var pile := vue._grille.get_node("Carte_tricopaga") as Souris.Panneau.Carte
		verifier_egal(pile.find_child("Quantite", true, false).text, "×1 · Steam ×2", code + " comptes séparés")
		cas._cliquer(pile)
		verifier_egal(vue._guide_collection.text, Souris.Langues.texte("ASPECT_PILE",
			[Souris.Langues.nom_espece(p.especes.tricopaga), 1, 2]), code + " titre")
		cas._cliquer(vue._grille.get_node("Carte_%d" % aspect))
		verifier(not vue._stats_collection.visible, code + " aucun score sur un objet")
		cas._cliquer(vue._ouvrir)
		verifier_egal(f.uid, aspect, code + " fiche de la bonne instance")
		verifier(f.statut.text.contains("18446744073709551614") and f._ligne_aspect.visible, code + " numéro exact")
		verifier_egal(f._porter.text, Souris.Langues.texte("ASPECT_PORTER"), code + " action explicite")
		cas._cliquer(f._porter)
		verifier_egal([p.steam.portee(uid).get("uid"), f._apercu.variante], [aspect, 3], code + " habillé")
		cas._cliquer(f._boutons[uid])
		cas._cliquer(f.propriete)
		verifier_egal([f._choix.item_count, f._choix.selected, f._porter.text], [2, 1, Souris.Langues.texte("ASPECT_RETIRER")],
			code + " depuis le Mon capturé")
		cas._cliquer(f._porter)
		verifier_egal([p.trouver(uid), p.steam.portee(uid)], [mon, {}], code + " retrait sans altération")
		cas._demonter()
		service.free()
		echecs.append_array(cas.echecs)
	TranslationServer.set_locale(langue)
