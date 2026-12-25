## Même souris de test et même partie jouée jusqu'au premier boss que le village.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Souris := preload("res://tests/interface/test_village.gd")
const Bande := preload("res://tests/interface/test_interface.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Nurserie := preload("res://scripts/interface/nurserie.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const Langues := preload("res://scripts/interface/langues.gd")


## Raphaël, 2026-12-16 : « nursery ça doit être dans collection ». Troisième vue, après les stats et le combinateur.
func _ouvrir(jeu: Souris) -> Nurserie:
	var vue := jeu.panneau
	jeu._cliquer(vue._boutons_onglets[Panneau.Onglet.COLLECTION])
	jeu._cliquer(vue._vues_collection[Panneau.Vue.NURSERIE])
	jeu._disposer(vue)
	return vue.nurserie


func _carte(jeu: Souris, id: Variant) -> Panneau.Carte:
	return jeu.panneau._grille.get_node("Carte_" + str(id)) as Panneau.Carte


func _choisir(jeu: Souris, uid: int) -> void:
	jeu._cliquer(_carte(jeu, jeu.p.trouver(uid).espece))
	jeu._disposer(jeu.panneau)


func test_du_clic_sur_les_deux_parents_a_la_fiche_du_bebe() -> void:
	var langue := TranslationServer.get_locale()
	Langues.choisir("fr")
	var jeu := Souris.new()
	jeu._monter()
	var p := jeu.p
	verifier(p.choisir_aventuriers([3]), "les parents 1 et 2 sont au village")
	var panneau := jeu.panneau
	var mon := panneau.fiche_mon
	p.ressources.plats = 0.0
	p.trouver(1).potentiel = {"combat": 96, "mine": 10, "ferme": 22, "atelier": 33, "cuisine": 44}
	p.trouver(2).potentiel = {"combat": 12, "mine": 98, "ferme": 55, "atelier": 66, "cuisine": 77}
	p.hasard.seed = 2
	var n := _ouvrir(jeu)
	verifier_egal(panneau._boutons_onglets.size(), 8, "plus d'onglet à part en haut")
	verifier(n.is_visible_in_tree() and n.lancer.disabled, "à droite de la grille de la Collection")
	verifier(not panneau._cadre_portrait.visible and not panneau.combinateur.is_visible_in_tree(), "une seule vue à la fois")
	_choisir(jeu, 3)
	verifier_egal(n.choix, [0, 0], "un aventurier n'entre pas")
	verifier(not _carte(jeu, p.trouver(3).espece).motif.is_empty(), "sa carte est grisée")
	_choisir(jeu, 1)
	verifier_egal(n.choix, [1, 0], "le premier clic donne le parent A")
	verifier(_carte(jeu, p.trouver(1).espece).choisie, "sa carte est marquée")
	jeu._bouger(_carte(jeu, p.trouver(2).espece).get_global_rect().get_center())
	verifier_egal(n._lignes[1][2].text, "98", "le survol essaie le parent B")
	verifier_egal([n.choix, n.resultat[2].text], [[1, 0], "15/100"], "et montre ce que donnerait le bébé")
	_choisir(jeu, 1)
	verifier_egal(n.choix, [0, 0], "un deuxième clic le ressort")
	_choisir(jeu, 1)
	_choisir(jeu, 2)
	verifier_egal(n.choix, [1, 2], "les deux parents")
	verifier(n.lancer.disabled and n.aide.text == Langues.texte("NUR_PLATS"), "manque de nourriture expliqué")
	jeu._cliquer(n.places[0])
	verifier_egal(n.choix, [0, 2], "un clic sur la place en sort le Mon, B ne devient pas A")
	_choisir(jeu, 1)
	p.ressources.plats = 5.0
	panneau._process(1.0)
	verifier(n.choix == [1, 2] and not n.lancer.disabled, "les mêmes parents une fois le stock atteint")
	verifier(n.chance.text.contains("25 %") and n.chance.text.contains("96") and n.chance.text.contains("98"),
		"chance et les deux potentiels affichés")
	verifier(n.regle.text.contains("Bouloche") and n.cout.text.contains("%d s" % int(p.reglages.nurserie.duree_secondes)),
		"espèce et durée")
	jeu._cliquer(n.lancer)
	verifier(n.progression.visible and not n.lancer.visible, "œuf payé et incubation visible")
	verifier_egal(p.ressources.plats, 5.0 - p.reglages.nurserie.plats, "coût en plats")
	verifier(panneau._grille.get_children().all(func(c: Panneau.Carte) -> bool: return not c.motif.is_empty()),
		"aucune carte à cliquer pendant l'incubation")
	jeu._cliquer(panneau._boutons_onglets[Panneau.Onglet.VILLAGE])
	mon.choisir(2)
	jeu._cliquer(mon.village.cibles.mine)
	verifier_egal(mon.village.aide.text, Langues.texte("NUR_RESERVE"), "le village explique l'indisponibilité")
	jeu._cliquer(panneau._boutons_onglets[Panneau.Onglet.COLLECTION])
	verifier(n.progression.is_visible_in_tree(), "la Collection rouvre sur la nurserie")
	p.avancer(p.reproduction.oeuf.duree, true)
	panneau._process(1.0)
	jeu._disposer(panneau)
	verifier(n.fiche.visible and n.aide.text == Langues.texte("NUR_SUCCES"), "hauts potentiels atteints")
	verifier(_carte(jeu, p.trouver(1).espece).motif.is_empty(), "les cartes redeviennent libres à la naissance")
	jeu._cliquer(n.fiche)
	var bebe := p.trouver(mon.uid)
	verifier(mon.village.visible and bebe.has("ascendance"), "ouverture de la fiche du bon individu")
	verifier(mon._detail.text.contains(Langues.texte("NUR_PARENTS", [1, 2])), "parents sur la fiche")
	verifier(mon._stats.mine.tooltip_text.contains("100/100") and mon._stats.mine.tooltip_text.contains("98"),
		"potentiel et source sur la fiche")
	_ouvrir(jeu)
	jeu._cliquer(n.nouveau)
	verifier(n.choix == [0, 0] and n.lancer.visible and n.lancer.disabled, "nouveau duo sans nouvelle dépense")
	jeu._demonter()
	Langues.choisir(langue)


func test_choisir_dans_une_pile_et_remplacer_le_parent_b() -> void:
	var jeu := Souris.new()
	jeu._monter()
	var p := jeu.p
	var uids: Array[int] = []
	for niveau: int in [4, 14, 9]:
		uids.append(p.ajouter_creature("ratelou", niveau, 0, "capture").uid)
	var n := _ouvrir(jeu)
	jeu._cliquer(_carte(jeu, "ratelou"))
	jeu._disposer(jeu.panneau)
	verifier_egal(jeu.panneau._pile, "ratelou", "plusieurs Râtelous : la pile s'ouvre pour choisir lequel")
	for uid: int in uids:
		jeu._cliquer(_carte(jeu, uid))
	verifier_egal(n.choix, [uids[0], uids[2]], "un troisième clic remplace B et garde A")
	verifier_egal(uids.map(func(uid: int) -> bool: return _carte(jeu, uid).choisie), [true, false, true], "cartes marquées")
	jeu._cliquer(jeu.panneau._retour_collection)
	jeu._disposer(jeu.panneau)
	verifier(_carte(jeu, "ratelou").choisie, "leur espèce reste marquée devant toutes les espèces")
	p.en_duel = func(uid: int) -> bool: return uid == uids[0]
	jeu.panneau._process(1.1)
	verifier_egal(n.choix, [0, uids[2]], "un duel reprend le parent A, B garde sa place")
	p.en_duel = Callable()
	jeu._cliquer(jeu.panneau._vues_collection[Panneau.Vue.COMBINATEUR])
	p.creatures.erase(p.trouver(uids[2]))
	jeu._cliquer(jeu.panneau._vues_collection[Panneau.Vue.NURSERIE])
	verifier_egal(n.choix, [0, 0], "un Mon combiné entre-temps n'est plus proposé comme parent")
	jeu._demonter()


func test_duel_en_vitrine_suit_le_seul_parent_libre_meme_a_nombre_constant() -> void:
	var jeu := Souris.new()
	jeu._monter()
	var p := jeu.p
	var a: int = p.ajouter_creature("ratelou", 4, 0, "capture").uid
	var b: int = p.ajouter_creature("ratelou", 9, 0, "capture").uid
	var n := _ouvrir(jeu)
	var vue := jeu.panneau
	var en_duel: Array[int] = [a]
	p.en_duel = func(uid: int) -> bool: return en_duel.has(uid)
	vue._process(1.1)
	jeu._disposer(vue)
	var carte := _carte(jeu, "ratelou")
	verifier_egal([carte.nombre, carte.uid], [1, b], "le seul libre remplace la pile")
	jeu._cliquer(carte)
	verifier(vue._pile.is_empty() and n.choix == [b, 0] and carte.choisie, "un clic place le bon parent")
	if not vue._pile.is_empty():
		jeu._demonter()
		return
	en_duel[0] = b
	vue._process(1.1)
	jeu._disposer(vue)
	carte = _carte(jeu, "ratelou")
	verifier_egal([carte.nombre, carte.uid, carte.choisie, n.choix], [1, a, false, [0, 0]],
		"à nombre constant le portrait, la marque et le parent suivent l'échange")
	jeu._cliquer(carte)
	verifier_egal(n.choix, [a, 0], "le remplaçant est sélectionnable")
	en_duel.append(a)
	vue._process(1.1)
	jeu._disposer(vue)
	carte = _carte(jeu, "ratelou")
	verifier(carte.nombre == 0 and not carte.choisie and carte.focus_mode == Control.FOCUS_NONE
		and carte.tooltip_text.contains(Langues.texte("COMBI_DUEL")), "aucun parent libre, duel expliqué")
	jeu._cliquer(carte)
	verifier_egal(n.choix, [0, 0], "clic refusé")
	p.en_duel = Callable()
	vue._process(1.1)
	jeu._disposer(vue)
	carte = _carte(jeu, "ratelou")
	verifier(carte.nombre == 2 and carte.motif.is_empty() and carte.tooltip_text.ends_with(n.etiquette(2)),
		"deux libres, plus de refus")
	jeu._cliquer(carte)
	verifier(vue._pile == "ratelou" and n.choix == [0, 0] and not n._incube(), "pile accessible sans lancer d'œuf")
	jeu._demonter()


func test_choisir_les_parents_au_clavier() -> void:
	var jeu := Souris.new()
	jeu._monter()
	var p := jeu.p
	p.choisir_aventuriers([3])
	var n := _ouvrir(jeu)
	_carte(jeu, p.trouver(1).espece).grab_focus()
	jeu._touche(KEY_ENTER)
	verifier_egal(n.choix, [1, 0], "Entrée fait entrer le Mon de la carte")
	_carte(jeu, p.trouver(2).espece).grab_focus()
	jeu._touche(KEY_ENTER)
	verifier_egal(n.choix, [1, 2], "et le second parent")
	jeu._touche(KEY_ENTER)
	verifier_egal(n.choix, [1, 0], "Entrée l'en ressort")
	jeu._demonter()


func test_un_parent_parti_pendant_l_incubation_reste_affiche() -> void:
	var jeu := Souris.new()
	jeu._monter()
	var p := jeu.p
	p.choisir_aventuriers([3])
	p.ajouter_creature("baobo", 1, 0, "capture")
	p.ressources.plats = 5.0
	verifier(p.reproduire(1, 2), "incubation")
	var potentiel: int = p.trouver(1).potentiel.combat
	p.creatures.erase(p.trouver(1))
	var n := _ouvrir(jeu)
	verifier_egal(n._lignes[0][1].text, str(potentiel), "potentiel gardé par l'œuf")
	verifier_egal(n.aide.text, Langues.texte("NUR_DEPART"), "départ expliqué")
	jeu._demonter()


func test_resultat_de_la_seconde_naissance_apres_retour_d_une_apparence_steam() -> void:
	var jeu := Souris.new()
	jeu._monter()
	var p := jeu.p
	var service := Souris.Inventaire.new()
	service.objets[0].espece = "tricopaga"
	p.steam.synchroniser(p, service)
	var ancien: int = p.steam.fiches().front().uid
	var uid: int = p.aventure.boss_vaincus.tricopaga
	verifier(p.trouver(ancien).is_empty() and p.steam.porter(p, ancien, uid), "apparence sur la capture")
	p.choisir_aventuriers([3])
	p.crediter("plats", 10)
	var n := _ouvrir(jeu)
	for i: int in 2:
		verifier(p.reproduire(1, 2), "incubation")
		p.avancer(p.reglages.nurserie.duree_secondes, true)
		jeu.panneau.rafraichir()
		jeu._disposer(jeu.panneau)
		verifier(n.fiche.is_visible_in_tree(), "naissance affichée")
		if i == 0:
			jeu._cliquer(n.nouveau)
	var bebe: int = n._bebe.uid
	service.fiable = false
	p.steam.synchroniser(p, service)
	service.fiable = true
	p.steam.synchroniser(p, service)
	verifier_egal([p.creatures.back().uid, p.steam.portee(uid).uid], [bebe, ancien], "aucune réinsertion à la confirmation")
	verifier(n.fiche.is_visible_in_tree() and n._bebe.uid == bebe, "la dernière naissance reste consultable")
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
	var n := panneau.nurserie
	panneau.montrer_collection(Panneau.Vue.NURSERIE)
	n.basculer(1)
	n.basculer(2)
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
	ui.panneau().montrer_collection(Panneau.Vue.NURSERIE)
	verifier(ui.panneau().nurserie.fiche.is_visible_in_tree(), "résultat visible à la réouverture")
	jeu._demonter()


func test_la_naissance_hors_ligne_est_ecrite_des_la_reouverture() -> void:
	var chemin: String = ProjectSettings.get_setting(Bande.Jeu.REGLAGE_SAUVEGARDE)
	var p := Partie.new()
	DepartTrio.nouvelle(p)
	verifier(p.choisir_aventuriers([3]), "parents disponibles à la fermeture")
	p.ajouter_creature("baobo", 1, 0, "capture")
	p.ressources.plats = 5.0
	verifier(p.reproduire(1, 2), "œuf avant fermeture")
	verifier(p.sauvegarder(chemin, Time.get_unix_time_from_system() - p.reproduction.oeuf.duree - 1), "jeu fermé")
	var bande := (load("res://scenes/bande.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(bande)
	DepartTrio.completer(bande.get_node("Jeu").partie)
	var jeu := bande.get_node("Jeu") as Bande.Jeu
	var relue := Partie.new()
	relue.depuis_dict(Partie.lire_json(chemin))
	verifier(relue.reproduction.oeuf.is_empty(), "reprise enregistrée avant la première image")
	verifier_egal(relue.vers_dict(), jeu.partie.vers_dict(), "aucune naissance à rejouer au prochain chargement")
	bande.free()


func test_quarante_vignettes_dans_les_limites_du_panneau() -> void:
	var langue := TranslationServer.get_locale()
	var jeu := Souris.new()
	jeu._monter()
	var panneau := jeu.panneau
	var cadre := Rect2(Vector2.ZERO, Vector2(Panneau.TAILLE))
	for id: String in jeu.p.especes:
		jeu.p.ajouter_creature(id, 1, 0, "capture")
	panneau.rafraichir()
	jeu._disposer(panneau)
	verifier_egal(panneau._grille.get_child_count(), 40, "collection entière")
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
	jeu._demonter()


## Offre refusée, prête, survol, incubation, naissance : chaque texte garde sa place, l'alerte de sauvegarde comprise.
func test_chaque_etat_tient_dans_le_cadre_et_dans_les_trois_langues() -> void:
	var langue := TranslationServer.get_locale()
	var jeu := Souris.new()
	jeu._monter()
	var p := jeu.p
	var evolue := p.ajouter_creature("tricopaga", p.reglages.niveaux.niveau_evolution, 0, "oeuf")
	p.choisir_aventuriers([3])
	var n := _ouvrir(jeu)
	_verifier_places(jeu, "vide")
	n.basculer(evolue.uid)
	_verifier_places(jeu, "un parent")
	n.basculer(1)
	p.ressources.plats = 0.0
	_verifier_places(jeu, "sans plats")
	p.ressources.plats = 9999.0
	_verifier_places(jeu, "prêt")
	jeu._cliquer(n.lancer)
	verifier(n.progression.visible, "incubation")
	_verifier_places(jeu, "incubation")
	p.avancer(p.reproduction.oeuf.duree, true)
	_verifier_places(jeu, "naissance")
	verifier(n.fiche.visible, "naissance affichée")
	jeu._demonter()
	Langues.choisir(langue)


func _verifier_places(jeu: Souris, etat: String) -> void:
	var vue := jeu.panneau
	var n := vue.nurserie
	for code: String in Langues.CODES:
		Langues.choisir(code)
		vue.rafraichir()
		jeu._disposer(vue)
		var ou := code + " · " + etat + " · "
		verifier(vue.get_combined_minimum_size().x <= Panneau.TAILLE.x, ou + "la croix reste dans le cadre")
		for label: Label in [n.chance, n.cout, vue._guide_collection] + n._entetes + n.resultat + n._lignes[0] + n._lignes[1]:
			var taille := label.get_theme_font_size("font_size")
			var largeur := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
			verifier(largeur <= label.size.x and taille >= 10, ou + "« %s » tient, lisible (%d px)" % [label.text, taille])
		for label: Label in [n.regle, n.aide]:
			verifier(label.get_line_count() * label.get_line_height() <= label.size.y, ou + "« %s » en entier" % label.text)
		for bouton: Button in [n.lancer, n.fiche, n.nouveau] + vue._vues_collection:
			verifier(not bouton.visible or bouton.get_minimum_size().x <= bouton.size.x, ou + "« %s » tient" % bouton.text)
		for carte: Panneau.Carte in vue._grille.get_children():
			verifier(carte.get_combined_minimum_size().x <= carte.size.x, ou + "carte " + carte.name)
