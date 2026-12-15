## Même souris de test et même partie jouée jusqu'au premier boss que le village.
extends "res://tests/cas_de_test.gd"

const Souris := preload("res://tests/interface/test_village.gd")
const Bande := preload("res://tests/interface/test_interface.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const Langues := preload("res://scripts/interface/langues.gd")


func test_du_clic_sur_les_deux_parents_a_la_fiche_du_bebe() -> void:
	var langue := TranslationServer.get_locale()
	Langues.choisir("fr")
	var jeu := Souris.new()
	jeu._monter()
	var p := jeu.p
	verifier(p.choisir_aventuriers([3]), "les parents 1 et 2 sont au village")
	var panneau := jeu.panneau
	var mon := panneau.fiche_mon
	var n := mon.nurserie
	p.ressources.plats = 0.0
	p.trouver(1).potentiel = {"combat": 96, "mine": 10, "ferme": 22, "atelier": 33, "cuisine": 44}
	p.trouver(2).potentiel = {"combat": 12, "mine": 98, "ferme": 55, "atelier": 66, "cuisine": 77}
	p.hasard.seed = 2
	var onglet := panneau._boutons_onglets[Panneau.Onglet.NURSERIE]
	jeu._cliquer(onglet)
	verifier(n.is_visible_in_tree() and n.lancer.disabled, "entrée par l'onglet")
	jeu._cliquer(mon._boutons[1])
	jeu._cliquer(n.choix_a)
	jeu._cliquer(n.choix_b)
	verifier(n.lancer.disabled and n.aide.text == Langues.texte("NUR_IDENTIQUE"), "même individu")
	jeu._cliquer(mon._boutons[3])
	jeu._cliquer(n.choix_b)
	verifier(n.lancer.disabled and n.aide.text == Langues.texte("NUR_AVENTURE"), "aventurier protégé")
	jeu._cliquer(mon._boutons[2])
	jeu._cliquer(n.choix_b)
	verifier(n.lancer.disabled and n.aide.text == Langues.texte("NUR_PLATS"), "manque de nourriture expliqué")
	p.ressources.plats = 5.0
	panneau._process(1.0)
	verifier(n.a == 1 and n.b == 2 and not n.lancer.disabled, "les mêmes parents une fois le stock atteint")
	verifier(n.chance.text.contains("25 %") and n.chance.text.contains("96") and n.chance.text.contains("98"),
		"chance et les deux potentiels affichés")
	verifier(n.espece.text.contains("Bouloche") and n.cout.text.contains("%d s" % int(p.reglages.nurserie.duree_secondes)),
		"espèce et durée")
	jeu._cliquer(n.lancer)
	verifier(n.progression.visible and not n.lancer.visible, "œuf payé et incubation visible")
	verifier_egal(p.ressources.plats, 5.0 - p.reglages.nurserie.plats, "coût en plats")
	jeu._cliquer(panneau._boutons_onglets[Panneau.Onglet.VILLAGE])
	jeu._cliquer(mon.village.cibles.mine)
	verifier_egal(mon.village.aide.text, Langues.texte("NUR_RESERVE"), "le village explique l'indisponibilité")
	jeu._cliquer(onglet)
	p.avancer(p.reproduction.oeuf.duree, true)
	panneau._process(1.0)
	jeu._disposer(panneau)
	verifier(n.fiche.visible and n.aide.text == Langues.texte("NUR_SUCCES"), "hauts potentiels atteints")
	jeu._cliquer(n.fiche)
	var bebe := p.trouver(mon.uid)
	verifier(mon.village.visible and bebe.has("ascendance"), "ouverture de la fiche du bon individu")
	verifier(mon._detail.text.contains(Langues.texte("NUR_PARENTS", [1, 2])), "parents sur la fiche")
	verifier(mon._stats.mine.tooltip_text.contains("100/100") and mon._stats.mine.tooltip_text.contains("98"),
		"potentiel et source sur la fiche")
	jeu._cliquer(onglet)
	jeu._cliquer(n.nouveau)
	verifier(n.a == 0 and n.b == 0 and n.lancer.disabled, "nouveau duo sans nouvelle dépense")
	jeu._demonter()
	Langues.choisir(langue)


func test_resultat_de_la_seconde_naissance_apres_retour_d_un_ancien_mon_steam() -> void:
	var jeu := Souris.new()
	jeu._monter()
	var p := jeu.p
	var service := Souris.Inventaire.new()
	service.objets[0].espece = "tricopaga"
	p.steam.synchroniser(p, service)
	var ancien: int = p.steam.fiches().front().uid
	verifier(not p.trouver(ancien).is_empty(), "ancien Mon en jeu")
	p.choisir_aventuriers([3])
	p.crediter("plats", 10)
	jeu.panneau.ouvrir_fiche(1, Panneau.Onglet.NURSERIE)
	var n := jeu.panneau.fiche_mon.nurserie
	for i: int in 2:
		verifier(p.reproduire(1, 2), "incubation")
		p.avancer(p.reglages.nurserie.duree_secondes, true)
		jeu.panneau.rafraichir()
		jeu._disposer(jeu.panneau)
		verifier(n.fiche.is_visible_in_tree(), "naissance affichée")
		if i == 0:
			jeu._cliquer(n.nouveau)
	var bebe := n._bebe
	service.fiable = false
	p.steam.synchroniser(p, service)
	service.fiable = true
	p.steam.synchroniser(p, service)
	verifier_egal(p.creatures.back().uid, ancien, "réinsertion du Mon confirmé en fin de liste")
	verifier(n.fiche.is_visible_in_tree() and n._bebe == bebe, "la dernière naissance reste consultable")
	jeu._cliquer(n.fiche)
	verifier_egal(jeu.panneau.fiche_mon.uid, bebe, "fiche du nouveau-né")
	jeu._demonter()
	service.free()


func test_paiement_immediat_dans_la_fenetre_et_reprise_sur_la_vraie_bande() -> void:
	var jeu := Bande.new()
	var ui := jeu._monter()
	var bande := jeu._jeu()
	var p := bande.partie
	verifier(p.choisir_aventuriers([3]), "parents libérés avant l'ouverture de la nurserie")
	p.ajouter_creature("baobo", 1, 0, "capture")
	p.ressources.plats = 5.0
	ui.ouvrir_panneau()
	var panneau := ui.panneau()
	var n := panneau.fiche_mon.nurserie
	panneau.ouvrir_fiche(1, Panneau.Onglet.NURSERIE)
	n.choix_a.pressed.emit()
	panneau.fiche_mon.choisir(2)
	n.choix_b.pressed.emit()
	n.lancer.pressed.emit()
	var relue := Partie.new()
	relue.depuis_dict(Partie.lire_json(bande.chemin_sauvegarde))
	verifier_egal(relue.vers_dict(), p.vers_dict(), "paiement et tirages enregistrés dès le clic")
	verifier(bande.visuel(1) == null and bande.visuel(2) == null, "aucun parent au poste")
	verifier(not relue.reproduction.oeuf.is_empty(), "œuf en cours")
	p.avancer(p.reglages.nurserie.duree_secondes - 1, true)
	bande._process(1.0)
	verifier(bande.visuel(1) != null and bande.visuel(2) != null, "retour sur la bande")
	relue.depuis_dict(Partie.lire_json(bande.chemin_sauvegarde))
	verifier(relue.reproduction.oeuf.is_empty(), "naissance écrite sans attendre la sauvegarde périodique")
	verifier_egal(relue.vers_dict(), p.vers_dict(), "bébé unique et postes libérés sur disque")
	ui.fermer_panneau()
	ui.ouvrir_panneau()
	ui.panneau().montrer_onglet(Panneau.Onglet.NURSERIE)
	verifier(ui.panneau().fiche_mon.nurserie.fiche.visible, "résultat visible à la réouverture")
	jeu._demonter()


func test_la_naissance_hors_ligne_est_ecrite_des_la_reouverture() -> void:
	var chemin: String = ProjectSettings.get_setting(Bande.Jeu.REGLAGE_SAUVEGARDE)
	var p := Partie.new()
	p.nouvelle()
	verifier(p.choisir_aventuriers([3]), "parents disponibles à la fermeture")
	p.ajouter_creature("baobo", 1, 0, "capture")
	p.ressources.plats = 5.0
	verifier(p.reproduire(1, 2), "œuf avant fermeture")
	verifier(p.sauvegarder(chemin, Time.get_unix_time_from_system() - p.reproduction.oeuf.duree - 1), "jeu fermé")
	var bande := (load("res://scenes/bande.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(bande)
	var jeu := bande.get_node("Jeu") as Bande.Jeu
	var relue := Partie.new()
	relue.depuis_dict(Partie.lire_json(chemin))
	verifier(relue.reproduction.oeuf.is_empty(), "reprise enregistrée avant la première image")
	verifier_egal(relue.vers_dict(), jeu.partie.vers_dict(), "aucune naissance à rejouer au prochain chargement")
	bande.free()


func test_nurserie_et_dix_vignettes_dans_les_limites_du_panneau() -> void:
	var langue := TranslationServer.get_locale()
	var jeu := Souris.new()
	jeu._monter()
	var panneau := jeu.panneau
	var cadre := Rect2(Vector2.ZERO, Vector2(Panneau.TAILLE))
	for id: String in jeu.p.especes:
		jeu.p.ajouter_creature(id, 1, 0, "capture")
	panneau.rafraichir()
	jeu._disposer(panneau)
	verifier_egal(panneau._grille.get_child_count(), 10, "collection entière")
	for carte: Control in panneau._grille.get_children():
		var v := carte.get_child(0).get_child(0) as Panneau.Vignette
		var mon := v._creature
		var limites := Rect2(mon.position + Vector2(-17, -38) * mon.scale, Vector2(49, 42) * mon.scale)
		if mon.texture != null:
			# L'outil fait partie du PNG centré. Vérifier tout le carré, ombre comprise en dessous.
			var cote := mon.HAUTEUR_IMAGE
			limites = Rect2(mon.position - Vector2(cote * 0.5, cote) * mon.scale, Vector2(cote, cote + 4) * mon.scale)
		verifier(Rect2(Vector2.ZERO, v.size).encloses(limites), "corps et outil dans la vignette " + carte.name)
		if mon.texture != null:
			var pixels := mon.texture.get_image()
			var rapport := mon.HAUTEUR_IMAGE * mon.scale.x / pixels.get_width()
			var badge := Rect2(v.size.x - 17, 1, 16, 16)
			var zone := Rect2i(((badge.position - limites.position) / rapport).floor(), (badge.size / rapport).ceil() + Vector2.ONE)
			var commun := zone.intersection(Rect2i(Vector2i.ZERO, pixels.get_size()))
			verifier(not commun.has_area() or not pixels.get_region(commun).get_used_rect().has_area(),
				"aucun pixel de la créature sous la coche " + carte.name)
		elif mon.poele:
			var centre := mon.position + Vector2(25.5, -12) * mon.scale
			var coche := Vector2(v.size.x - 9, 9)
			verifier(centre.distance_to(coche) > 6.5 * mon.scale.x + 8.0, "poêle loin de la coche")
	panneau.montrer_onglet(Panneau.Onglet.NURSERIE)
	var n := panneau.fiche_mon.nurserie
	n.a = 1
	n.b = 2
	for code: String in Langues.CODES:
		Langues.choisir(code)
		panneau.rafraichir()
		jeu._disposer(panneau)
		for c: Control in [panneau._fermer, n, n.espece, n.chance, n.cout, n.aide, n.lancer, n._table]:
			verifier(cadre.encloses(c.get_global_rect()), "contenu visible en %s · %s" % [code, c.name])
		verifier(n.lancer.text == Langues.texte("NUR_LANCER"), "action traduite en %s" % code)
	jeu._demonter()
	Langues.choisir(langue)
