## La boucle de jeu montée sur la bande (scenes/bande.tscn, scripts/jeu/jeu.gd) : vraies créatures aux postes,
## révélation de démo sur le boss, sauvage qui traverse et se fait attraper, caresse, zones visibles.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Bande := preload("res://scripts/bande.gd")
const Jeu := preload("res://scripts/jeu/jeu.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const Croisement := preload("res://scripts/croisement/croisement.gd")
const IMAGE := 1.0 / 15.0

var _bande: Node2D = null


func _monter() -> Jeu:
	effacer_partie_de_test()
	_bande = (load("res://scenes/bande.tscn") as PackedScene).instantiate() as Node2D
	(Engine.get_main_loop() as SceneTree).root.add_child(_bande)
	DepartTrio.completer(_bande.get_node("Jeu").partie)
	var jeu: Jeu = _bande.get_node("Jeu") as Jeu
	jeu._sur_place_changee(Vector2i(1920, Bande.HAUTEUR))  # sans écran, la zone utile n'a pas de taille
	return jeu


func _demonter() -> void:
	(Engine.get_main_loop() as SceneTree).root.remove_child(_bande)
	_bande.free()


func _visuels() -> Array[CreatureJeu]:
	var liste: Array[CreatureJeu] = []
	for enfant: Node in _bande.get_node("Creatures").get_children():
		if enfant is CreatureJeu and not enfant.is_queued_for_deletion():
			liste.append(enfant as CreatureJeu)
	return liste


func test_le_trio_visible_du_premier_ennemi_au_gain_du_gisement() -> void:
	var jeu: Jeu = _monter()
	verifier_egal(jeu.chemin_sauvegarde, "user://tests/sauvegarde.json", "le banc n'écrit jamais la partie du joueur")
	var visuels: Array[CreatureJeu] = _visuels()
	verifier_egal(visuels.size(), 3, "l'équipe de départ sur la bande")
	verifier_egal(jeu.affichage.heros.keys(), [1, 2, 3], "les trois mêmes UID en aventure")
	for v: CreatureJeu in visuels:
		var creature: Dictionary = jeu.partie.trouver(v.uid)
		verifier(jeu.partie.especes.has(v.espece_id), "espèce de especes.json : %s" % v.espece_id)
		verifier_egal(creature.poste, "", "pas de second poste")
		verifier(jeu.affichage.heros[v.uid] == v and jeu.visuel(v.uid) == null, "un seul corps, indisponible au village")
	var stock := 0.0
	for etape: int in 3:
		for i: int in 15:
			if jeu.partie.aventure.etape == etape:
				break
			jeu._process(1.0)
		var a := jeu.partie.aventure
		verifier_egal([a.etape, jeu.affichage.adversaire.visible], [etape, etape != 1], "ennemi, filon, ennemi")
		var positions := {}
		for v: CreatureJeu in visuels:
			verifier(v.visible and v.position.x > jeu.centre_couveuse(), "aventurier à droite")
			positions[v.position.x] = v.uid
		verifier_egal(positions.size(), 3, "trois positions distinctes")
		if etape == 1:
			stock = jeu.partie.ressources.minerai
		if etape == 2:
			verifier_egal(a.dernier_gain.quantite, jeu.partie.ressources.minerai - stock, "le gain affiché rejoint le stock")
	verifier(jeu.partie.choisir_aventuriers([3]), "les deux autres rentrent au village")
	for uid: int in [1, 2]:
		var c := jeu.partie.trouver(uid)
		var v := jeu.visuel(uid)
		verifier_egal(c.poste, jeu.partie.metier(c), "retour au métier")
		for image: int in 150:
			v._process(IMAGE)
		var zone := jeu.zone_du_poste(c.poste)
		verifier(v.position.x >= zone.x and v.position.x <= zone.y, "retour dans la zone du poste")
	_demonter()


func test_fichier_de_victoire_complet_avant_la_prochaine_sauvegarde() -> void:
	var jeu := _monter()
	var p := jeu.partie
	p.butin_actif = true
	p.hasard_butin.seed = 13
	p.aventure.regles_butin.chance_piece_boss = 1.0
	p.aventure.regles_butin.chance_piece_ennemi = 0.0
	p.aventure.regles_butin.chance_essence_ennemi = 0.0
	var signaux := []
	p.butin_obtenu.connect(func(details: Dictionary) -> void: signaux.append("butin " + details.type))
	p.creature_ajoutee.connect(func(_mon: Dictionary, origine: String) -> void: signaux.append(origine))
	p.victoire_boss.connect(func(_espece: String, _id: int, _mon: Dictionary) -> void: signaux.append("victoire"))
	# Le jeu est abonné à la victoire. Seule la simulation tourne, sans l'enregistrement périodique de Jeu.
	p.avancer(p.duree_parcours(), true)
	verifier_egal(signaux, ["boss", "butin boss", "victoire"], "capture et butin acquis avant le signal de victoire")
	var suite := Partie.new()
	verifier(not suite.charger(jeu.chemin_sauvegarde, 0.0).is_empty(), "fichier écrit par la victoire seule")
	var essence := p.aventure.essence_de_carte(1)
	verifier_egal(p.ressources[essence], p.aventure.regles_butin.essence_boss, "Essences du boss")
	verifier_egal(p.atelier.pieces.size(), 1, "une pièce sur la première victoire")
	verifier_egal(suite.ressources, p.ressources, "tous les stocks, Essences comprises")
	verifier_egal(suite.atelier.pieces, p.atelier.pieces, "même pièce, recette et qualité")
	verifier_egal(suite.atelier.vers_dict(), p.atelier.vers_dict(), "qualité et prochain identifiant déjà écrits")
	verifier_egal(suite.vers_dict().creatures, p.vers_dict().creatures, "XP, niveau et capture relus à l'identique")
	verifier_egal(suite.aventure.vers_dict(), p.aventure.vers_dict(), "carte, capture, carnet et reçu")
	verifier_egal([suite.hasard.state, suite.hasard_butin.state], [p.hasard.state, p.hasard_butin.state], "tirages déjà consommés")
	suite.avancer(suite.aventure.repos, true)
	verifier_egal([suite.ressources[essence], suite.atelier.pieces, suite.creatures.size()],
		[p.ressources[essence], p.atelier.pieces, p.creatures.size()], "aucun second gain à la reprise")
	_demonter()


func test_postes_et_couveuse_sont_visibles_donc_dans_la_region_de_la_fenetre() -> void:
	var jeu: Jeu = _monter()
	var zones: Array[Vector2] = jeu.intervalles_clic()
	verifier_egal(zones.size(), jeu.partie.postes().size() + 1, "une zone par poste, plus la couveuse")
	_bande._rect_bande = Rect2i(0, 0, 1920, Bande.HAUTEUR)
	_bande._mettre_a_jour_clics()
	var polygone: PackedVector2Array = _bande.get_window().mouse_passthrough_polygon
	for x: float in [jeu.centre_du_poste("mine"), jeu.centre_du_poste("cuisine"), jeu.centre_couveuse()]:
		verifier(Geometry2D.is_point_in_polygon(Vector2(x + 0.5, 32.5), polygone), "x = %d dans la région" % int(x))
	_demonter()


func test_la_demo_revele_le_boss_sans_objet_ni_sauvegarde() -> void:
	_bande = (load("res://scenes/bande.tscn") as PackedScene).instantiate()
	var jeu := _bande.get_node("Jeu") as Jeu
	jeu.demo = true
	(Engine.get_main_loop() as SceneTree).root.add_child(_bande)
	DepartTrio.completer(_bande.get_node("Jeu").partie)
	jeu._sur_place_changee(Vector2i(1280, Bande.HAUTEUR))
	for i: int in 1200:
		jeu._process(IMAGE)
		if jeu.affichage.revelation.visible:
			break
	var visuel := jeu.affichage.revelation
	verifier(visuel.visible and visuel.variante > 0, "variante montrée sur la rencontre")
	verifier_egal(visuel.espece_id, "tricopaga", "le véritable premier boss en démo")
	verifier(jeu.service_inventaire() == null and jeu.partie.steam.fiches().is_empty(), "aucune possession")
	verifier_egal((_bande.get_node("Interface")).collection.chemin, "", "collection isolée")
	_demonter()


func test_les_quatre_stocks_restent_lisibles_pendant_le_croisement() -> void:
	var jeu := _monter()
	var croisement := jeu.croisement
	jeu._sur_sauvage_apparue({"espece": "ornisoc", "niveau": 2})
	verifier(croisement.commencer_passage(), "départ du premier ami")
	var langue := TranslationServer.get_locale()
	for code: String in Croisement.Langues.CODES:
		Croisement.Langues.choisir(code)
		for largeur: int in [640, 800, 1280, 1920]:
			_bande._rect_bande = Rect2i(0, 0, largeur, Bande.HAUTEUR)
			_bande.place_changee.emit(_bande._rect_bande.size)
			jeu._sauvage.position.x = jeu.centre_du_poste("mine") - 12.0
			croisement.visuels[0].position.x = jeu.centre_du_poste("cuisine")
			for ressource: String in jeu.partie.ressources:
				jeu.partie.ressources[ressource] = 128.0
			croisement.phase = Croisement.Phase.ARRIVEE
			croisement.avancer(0.0)
			verifier(not croisement.bandeau.nom.is_empty(), "nom visible à l'arrivée")
			_verifier_village(jeu, "%s %d ami" % [code, largeur])
			croisement._commencer_duel()
			croisement.avancer(0.0)
			_verifier_village(jeu, "%s %d duel" % [code, largeur])
			croisement.montrer_classement()
			verifier(croisement.bandeau.scores.has_area() and croisement.bandeau.passage.has_area(),
				"le classement demandé laisse les deux jauges du duel")
			_verifier_village(jeu, "%s %d classement pendant le duel" % [code, largeur])
			croisement._conclure()
			croisement.avancer(0.0)
			_verifier_village(jeu, "%s %d récompense et classement" % [code, largeur])
			croisement.avancer(Croisement.CLASSEMENT_AU_CLIC)
			verifier_egal(croisement.bandeau.lignes.size(), 4, "les quatre rangs locaux ensemble")
			_verifier_village(jeu, "%s %d classement automatique" % [code, largeur])
	TranslationServer.set_locale(langue)
	_demonter()


func _verifier_village(jeu: Jeu, cas: String) -> void:
	var cadres := jeu.cadres_stocks()
	verifier_egal(cadres.size(), 4, "%s : quatre stocks" % cas)
	var vue := jeu.croisement.bandeau
	var alerte := jeu.cadre_alerte(cadres)
	verifier(alerte.has_area(), "%s : bulle de la sauvage" % cas)
	verifier(vue.passage.has_area() or vue.scores.has_area(), "%s : bandeau affiché" % cas)
	var zones: Array[Rect2] = [jeu.cadre_couveuse(), alerte]
	for cadre: Rect2 in cadres:
		verifier(cadre.size.x >= 35.0, "%s : place pour les trois chiffres et la pastille" % cas)
		zones.append(cadre.grow(1.0))
	for zone: Rect2 in [vue.passage, vue.scores]:
		if zone.has_area():
			zones.append(zone.grow(1.0))
	_bande._mettre_a_jour_clics()
	var polygone: PackedVector2Array = _bande.get_window().mouse_passthrough_polygon
	for i: int in zones.size():
		var zone := zones[i]
		verifier(zone.position.x >= 0 and zone.end.x < jeu.affichage.position.x, "%s : avant l'aventure" % cas)
		for x: float in [zone.position.x + 0.5, zone.end.x - 0.5]:
			verifier(Geometry2D.is_point_in_polygon(Vector2(x, zone.get_center().y), polygone), "%s : visible à %f" % [cas, x])
		for j: int in i:
			verifier(not zone.intersects(zones[j]), "%s : recouvrement %s / %s" % [cas, zone, zones[j]])


func test_sur_640_le_clic_suit_le_compteur_deplace_et_respecte_le_classement() -> void:
	var jeu := _monter()
	verifier(jeu.partie.choisir_aventuriers([3]), "mineur et fermier en poste")
	_bande.place_changee.emit(Vector2i(640, Bande.HAUTEUR))
	jeu._sur_sauvage_apparue({"espece": "ornisoc", "niveau": 2})
	jeu._sauvage.position.x = 0.0
	# Avec le village élargi, il faut quatre chiffres pour que le compteur empiète sur le poste voisin.
	jeu.partie.ressources.minerai = 1280.0
	jeu.croisement.montrer_classement()
	var mine := jeu.cadres_stocks()[0]
	var mineur := jeu.visuel(1)
	var xp: float = jeu.partie.trouver(1).xp
	var stocks := jeu.partie.ressources.duplicate()
	var clic := InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_LEFT
	clic.pressed = true
	clic.position = Vector2(mineur.position.x, jeu.croisement.bandeau.scores.get_center().y)
	verifier(jeu.croisement.bandeau.scores.has_point(clic.position), "classement au-dessus du mineur")
	_bande.get_viewport().push_input(clic, true)
	verifier_egal(jeu.partie.ressources, stocks, "pas de récolte à travers le classement")
	verifier_egal(jeu.partie.trouver(1).xp, xp, "pas de caresse à travers le classement")
	clic.position = Vector2(mine.end.x - 3.0, mine.get_center().y)
	verifier(clic.position.x > jeu.centre_du_poste("mine") + jeu._demi_poste(), "le compteur déborde du poste")
	_bande.get_viewport().push_input(clic, true)
	verifier(jeu.partie.ressources.minerai > stocks.minerai, "le compteur décalé donne du minerai")
	verifier_egal(jeu.partie.ressources.recolte, stocks.recolte, "aucun gain de la ferme voisine")
	verifier_egal(jeu.partie.trouver(1).xp, xp, "seule la caresse donne de l'XP")
	clic.position = mineur.position - Vector2(0, 6)
	_bande.get_viewport().push_input(clic, true)
	verifier(jeu.partie.trouver(1).xp > xp, "la caresse reste possible sous le compteur")
	_demonter()


func test_classement_avec_cinq_noms_longs_sur_640() -> void:
	var jeu := _monter()
	jeu._sur_place_changee(Vector2i(640, Bande.HAUTEUR))
	var croisement := jeu.croisement
	croisement.montrer_classement()
	croisement.classement = []
	for rang: int in range(1, 6):
		croisement.classement.append({"rang": rang, "nom": "WWWWWWWWWWWWWWWW", "score": 12345})
	var lus := {}
	for image: int in 60:
		croisement.avancer(0.1)
		var vue := croisement.bandeau
		verifier(vue.scores.end.x < jeu.affichage.position.x, "aucun débordement sur le niveau")
		for ligne: Dictionary in vue.lignes:
			lus[ligne.texte] = true
	for rang: int in range(1, 6):
		verifier(lus.has("%d. WWWWWWWWWWWWWWWW 12345" % rang), "rang et score %d accessibles sans autre clic" % rang)
	_demonter()


func test_une_sauvage_traverse_et_l_equipe_l_attrape() -> void:
	var jeu: Jeu = _monter()
	jeu.partie.reglages["capture"]["chance_min"] = 1.0
	var avant: int = jeu.partie.creatures.size()
	jeu._sur_sauvage_apparue({"espece": "ornisoc", "niveau": 2})
	verifier(jeu._sauvage != null, "elle entre sur la bande")
	verifier_egal(jeu.intervalles_clic().size(), jeu.partie.postes().size() + 2, "elle est visible pendant sa traversée")
	var images: int = 0
	while jeu._sauvage != null and images < 15 * 60:
		jeu._sauvage._process(IMAGE)
		jeu._process(IMAGE)
		images += 1
	verifier(jeu._sauvage == null, "traversée finie en %.1f s" % (images * IMAGE))
	verifier_egal(jeu.partie.creatures.size(), avant + 1, "attrapée par l'équipe, sans objet lancé")
	verifier_egal(str(jeu.partie.creatures[-1]["espece"]), "ornisoc", "elle rejoint l'équipe")
	var nouvelle: Array[CreatureJeu] = _visuels().filter(func(v: CreatureJeu) -> bool: return v.espece_id == "ornisoc")
	verifier_egal(nouvelle.size(), 1, "et travaille sur la bande")
	_demonter()


func test_une_caresse_aide_la_creature() -> void:
	var jeu: Jeu = _monter()
	var v: CreatureJeu = _visuels()[0]
	var creature: Dictionary = jeu.partie.trouver(v.uid)
	var xp: float = float(creature["xp"])
	var niveau: int = int(creature["niveau"])
	v.coup_de_pouce()
	verifier(float(creature["xp"]) > xp or int(creature["niveau"]) > niveau, "un peu d'XP")
	var apres: float = creature.xp
	v.coup_de_pouce()
	verifier_egal(creature.xp, apres, "deux caresses immédiates ne cumulent pas les gains")
	var delai := int(jeu.partie.reglages.coup_de_pouce.attente_secondes * 1000)
	jeu._derniers_coups["c%d" % v.uid] -= delai
	v.coup_de_pouce()
	verifier_egal(creature.xp, Partie._quantite(apres + jeu.partie.reglages.coup_de_pouce.xp), "une caresse de nouveau permise")
	verifier(v._joie > 0.0, "un saut de joie")
	_demonter()


func test_l_enregistrement_a_la_fermeture() -> void:
	_monter()
	_demonter()
	verifier(FileAccess.file_exists("user://tests/sauvegarde.json"), "partie écrite en quittant")


func test_demo_sur_la_vraie_bande_etroite_et_rejeu() -> void:
	_bande = (load("res://scenes/bande.tscn") as PackedScene).instantiate() as Node2D
	var jeu := _bande.get_node("Jeu") as Jeu
	jeu.demo = true
	(Engine.get_main_loop() as SceneTree).root.add_child(_bande)
	DepartTrio.completer(_bande.get_node("Jeu").partie)
	_bande._rect_bande = Rect2i(0, 0, 640, Bande.HAUTEUR)
	_bande.place_changee.emit(_bande._rect_bande.size)
	var vue := jeu.affichage
	var a := jeu.partie.aventure
	var gauche: float = vue.position.x
	var droite: float = gauche + vue.largeur
	verifier(jeu.centre_couveuse() + 27 < gauche, "aucun chevauchement avec la couveuse")
	verifier_egal(_bande.get_node("Interface")._cadre_equipe().position.x - droite, 9.0, "l'aventure va jusqu'à la patte")
	_bande._mettre_a_jour_clics()
	var polygone: PackedVector2Array = _bande.get_window().mouse_passthrough_polygon
	for x: float in [gauche + 3, vue.adversaire.global_position.x, droite - 3]:
		verifier(Geometry2D.is_point_in_polygon(Vector2(x, 32), polygone), "cible et jauge dans la région visible")
	var sequence: Array[String] = []
	var capture := false
	var position_avant: Vector2 = vue.adversaire.position
	var anime := false
	for i: int in 15 * 30:
		jeu._process(IMAGE)
		if a.niveau == 1 and a.etape == sequence.size():
			sequence.append(a.cible.type)
			verifier_egal(a.restant, int(a.cible.total), "chaque cible apparaît avec sa jauge pleine avant le premier coup")
			verifier_egal(vue.adversaire.visible, a.cible.type != "ressource", "cible adaptée à chaque étape")
			verifier(not vue.titre().is_empty(), "nom de la cible")
		if a.niveau == 1 and a.etape == 0 and vue.adversaire.position != position_avant:
			anime = true
		if a.repos > 0 and a.dernier_gain.capture:
			capture = vue.titre().contains(jeu.affichage.Langues.nom_espece(jeu.partie.especes.tricopaga))
			var uid: int = a.boss_vaincus.tricopaga
			verifier(jeu.visuel(uid) != null and jeu.partie.trouver(uid).poste == "atelier", "boss au travail sur la bande")
			break
	verifier_egal(sequence, ["ennemi", "ressource", "ennemi", "ressource", "boss"], "cinq cibles terminées sans clic")
	verifier(anime and capture and a.niveau == 2, "cible animée, première capture et niveau suivant en moins de 30 s")
	var clic := InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_LEFT
	clic.pressed = true
	clic.position = vue.position + vue._bouton().get_center()
	jeu._unhandled_input(clic)
	verifier_egal([a.niveau, a.etape, a.niveau_debloque], [1, 0, 2], "rejeu depuis la bande sans perdre le niveau 2")
	var membres := jeu.partie.creatures
	verifier(jeu.partie.choisir_aventuriers([membres[0].uid, membres[1].uid, membres[2].uid]), "trio choisi")
	verifier_egal(vue.heros.size(), 3, "trois aventuriers visibles sur écran étroit")
	var places := {}
	for v: CreatureJeu in vue.heros.values():
		verifier(v.position.x > gauche and v.position.x < vue.adversaire.global_position.x, "un emplacement par aventurier")
		places[v.position.x] = v.uid
	verifier_egal(places.size(), 3, "trois positions différentes")
	_demonter()


func test_sur_640_chaque_travailleur_retrouve_sa_place_apres_une_aventure_ou_une_naissance() -> void:
	var jeu := _monter()
	jeu._sur_place_changee(Vector2i(640, Bande.HAUTEUR))
	var p := jeu.partie
	verifier(p.choisir_aventuriers([3]), "mineur et fermier de retour")
	var mineur := jeu.visuel(1)
	var ferme := jeu.visuel(2)
	verifier(p.choisir_aventuriers([1]), "le mineur part")
	verifier(p.choisir_aventuriers([3]), "le mineur revient")
	verifier_egal(mineur.position.y, Bande.SOL, "retour au sol")
	var bebe := p.ajouter_creature("bouloche", 1, 0, "eclosion")
	var autre := jeu.visuel(bebe.uid)
	verifier_egal(autre.position, Vector2(jeu.centre_couveuse(), Bande.SOL), "naissance à la couveuse")
	for i: int in 15 * 10:
		for v: CreatureJeu in [mineur, autre, ferme]:
			v._process(IMAGE)
	for v: CreatureJeu in [mineur, autre]:
		verifier(absf(v.position.x - jeu.centre_du_poste("mine")) < jeu._demi_poste(), "retour à la mine")
	verifier(mineur.x_max < autre.x_min, "chaque mineur garde un emplacement distinct")
	verifier(absf(mineur.position.x - autre.position.x) >= CreatureJeu.TAILLE * (mineur.scale.x + autre.scale.x),
		"les corps restent séparés au travail")
	verifier(absf(ferme.position.x - jeu.centre_du_poste("ferme")) < jeu._demi_poste(), "la ferme reste active")
	_demonter()
