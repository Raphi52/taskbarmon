## Sans fenêtre, ni Steam. Les PNG de test sont fabriqués en mémoire.
extends "res://tests/cas_de_test.gd"

const Rendu := preload("res://steam/rendre_icones.gd")
const Jeu := preload("res://scripts/jeu/jeu.gd")


func test_les_120_portraits_emploient_la_teinte_du_jeu() -> void:
	var jeu := Jeu.new()
	jeu.partie = Jeu.Partie.new()
	var textures: Dictionary = {}
	var couleurs: Dictionary = {}
	var schema := Jeu.Partie.lire_json("res://steam/itemdefs.json")
	for item: Dictionary in schema.items:
		if item.type != "item" or not item.has("espece"):
			continue
		var fiche: Dictionary = jeu.partie.especes[item.espece]
		var reference := Jeu.CreatureJeu.new()
		reference.configurer(fiche, item, jeu.decalage_teinte(fiche, int(item.variante)))
		var portrait := Rendu.portrait(jeu, item)
		verifier(portrait.texture != null and portrait.texture == reference.texture, "illustration du jeu : " + item.name)
		verifier_egal(portrait.self_modulate, reference.self_modulate, "teinte du portrait : " + item.name)
		verifier_egal(portrait.couleur, reference.couleur, item.name)
		verifier_egal(portrait.forme, reference.forme, item.name)
		verifier_egal(portrait.outil, reference.outil, item.name)
		verifier_egal(portrait.poele, reference.poele, item.name)
		textures[portrait.texture.resource_path] = true
		if int(item.itemdefid) <= 1103:
			couleurs[portrait.couleur.to_html()] = true
		portrait.free()
		reference.free()
	jeu.free()
	verifier_egal(couleurs.size(), 30, "30 teintes historiques distinctes")
	verifier_egal(textures.size(), 120, "120 illustrations distinctes")


func test_la_planche_reserve_une_case_par_variante() -> void:
	verifier_egal(Rendu.taille_planche(120), Vector2i(1332, 5000), "vingt rangées de six")
	verifier_egal(Rendu.taille_planche(121), Vector2i(1332, 5250), "dernière rangée incomplète")


func test_refus_des_images_non_exploitables_et_des_doublons() -> void:
	var image := Image.create_empty(200, 200, false, Image.FORMAT_RGBA8)
	var vus: Dictionary = {}
	verifier(not Rendu.defaut(image, 200, vus).is_empty(), "transparent vide")
	image.fill(Color.RED)
	verifier(not Rendu.defaut(image, 200, vus).is_empty(), "fond opaque")
	image.fill(Color.TRANSPARENT)
	image.fill_rect(Rect2i(40, 40, 120, 120), Color.RED)
	verifier(not Rendu.defaut(image, 2048, vus).is_empty(), "mauvaise taille")
	verifier_egal(Rendu.defaut(image, 200, vus), "", "image synthétique correcte")
	verifier(not Rendu.defaut(image, 200, vus).is_empty(), "mêmes pixels")
	image.set_pixel(0, 100, Color.RED)
	verifier(not Rendu.defaut(image, 200, vus).is_empty(), "dessin coupé")


func test_une_variante_doit_correspondre_au_dessin_et_a_la_teinte() -> void:
	var grande := Image.create_empty(2048, 2048, false, Image.FORMAT_RGBA8)
	grande.fill_rect(Rect2i(256, 256, 1536, 1536), Color.RED)
	var dessin := Image.create_empty(512, 512, false, Image.FORMAT_RGBA8)
	dessin.fill(Color.TRANSPARENT)
	verifier(not Rendu.teinte_fidele(grande, dessin, Color.RED), "illustration vide")
	dessin.fill(Color.WHITE)
	verifier(Rendu.teinte_fidele(grande, dessin, Color.RED), "dessin teinté")
	verifier(not Rendu.teinte_fidele(grande, dessin, Color.BLUE), "variante intervertie")
	dessin.set_pixel(256, 256, Color.BLACK)
	verifier(not Rendu.teinte_fidele(grande, dessin, Color.RED), "illustration différente")
	dessin.fill(Color8(255, 255, 255, 249))
	verifier(not Rendu.teinte_fidele(grande, dessin, Color.RED), "opacité différente")
	grande.fill_rect(Rect2i(256, 256, 1536, 1536), Color8(255, 0, 0, 249))
	verifier(Rendu.teinte_fidele(grande, dessin, Color.RED), "illustration translucide fidèle")


func test_la_miniature_correspond_exactement_au_grand_format() -> void:
	var grande := Image.create_empty(2048, 2048, false, Image.FORMAT_RGBA8)
	grande.fill_rect(Rect2i(400, 400, 1200, 1200), Color.BLUE)
	var petite := Rendu.miniature(grande)
	verifier_egal(petite.get_size(), Vector2i(200, 200), "miniature")
	verifier_egal(grande.get_size(), Vector2i(2048, 2048), "original intact")
	verifier(Rendu.meme_paire(grande, petite), "paire correcte")
	petite.set_pixel(100, 100, Color.RED)
	verifier(not Rendu.meme_paire(grande, petite), "miniature retouchée")
