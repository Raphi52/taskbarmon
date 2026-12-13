## Sans fenêtre, ni Steam. Les PNG de test sont fabriqués en mémoire.
extends "res://tests/cas_de_test.gd"

const Rendu := preload("res://steam/rendre_icones.gd")
const Jeu := preload("res://scripts/jeu/jeu.gd")


func test_les_trente_portraits_emploient_la_teinte_du_jeu() -> void:
	var jeu := Jeu.new()
	jeu.partie = Jeu.Partie.new()
	var couleurs: Dictionary = {}
	var schema := Jeu.Partie.lire_json("res://steam/itemdefs.json")
	for item: Dictionary in schema.items:
		if not item.has("espece"):
			continue
		var fiche: Dictionary = jeu.partie.especes[item.espece]
		var reference := Jeu.CreatureJeu.new()
		reference.configurer(fiche, item, jeu.decalage_teinte(fiche, int(item.variante)))
		var portrait := Rendu.portrait(jeu, item)
		verifier_egal(portrait.couleur, reference.couleur, item.name)
		verifier_egal(portrait.forme, reference.forme, item.name)
		verifier_egal(portrait.outil, reference.outil, item.name)
		verifier_egal(portrait.poele, reference.poele, item.name)
		couleurs[portrait.couleur.to_html()] = true
		portrait.free()
		reference.free()
	jeu.free()
	verifier_egal(couleurs.size(), 30, "30 teintes distinctes")


func test_refus_des_images_non_exploitables_et_des_doublons() -> void:
	var image := Image.create_empty(200, 200, false, Image.FORMAT_RGBA8)
	var vus: Dictionary = {}
	verifier(not Rendu.defaut(image, 200, Color.RED, vus).is_empty(), "transparent vide")
	image.fill(Color.RED)
	verifier(not Rendu.defaut(image, 200, Color.RED, vus).is_empty(), "fond opaque")
	image.fill(Color.TRANSPARENT)
	image.fill_rect(Rect2i(40, 40, 120, 120), Color.RED)
	verifier(not Rendu.defaut(image, 2048, Color.RED, vus).is_empty(), "mauvaise taille")
	verifier(not Rendu.defaut(image, 200, Color.BLUE, vus).is_empty(), "variante intervertie")
	verifier_egal(Rendu.defaut(image, 200, Color.RED, vus), "", "image synthétique correcte")
	verifier(not Rendu.defaut(image, 200, Color.RED, vus).is_empty(), "mêmes pixels")
	image.set_pixel(0, 100, Color.RED)
	verifier(not Rendu.defaut(image, 200, Color.RED, vus).is_empty(), "dessin coupé")


func test_la_miniature_correspond_exactement_au_grand_format() -> void:
	var grande := Image.create_empty(2048, 2048, false, Image.FORMAT_RGBA8)
	grande.fill_rect(Rect2i(400, 400, 1200, 1200), Color.BLUE)
	var petite := Rendu.miniature(grande)
	verifier_egal(petite.get_size(), Vector2i(200, 200), "miniature")
	verifier_egal(grande.get_size(), Vector2i(2048, 2048), "original intact")
	verifier(Rendu.meme_paire(grande, petite), "paire correcte")
	petite.set_pixel(100, 100, Color.RED)
	verifier(not Rendu.meme_paire(grande, petite), "miniature retouchée")
