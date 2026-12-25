## Vraie bande et clics du banc compact, deux parties locales à l'horloge identique.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Essai := preload("res://tests/interface/test_bande_compacte.gd")
const Vue := preload("res://scripts/jeu/affichage_aventure.gd")
const Mon := Vue.CreatureJeu


func _carte_deux(largeur: int) -> Essai:
	var essai := Essai.new()
	essai._monter()
	essai._vue("aventure", largeur)
	var jeu := essai.jeu
	jeu._process(jeu.partie.aventure.repos)
	verifier(jeu.partie.aventure.rejouer(2), "seconde carte ouverte")
	jeu._process(0.0)
	return essai


func _corps(v: Mon) -> Rect2:
	var h := Mon.HAUTEUR_IMAGE
	return v.global_transform * Rect2(-h / 2, -h, h, h)


## Part dessinée d'une cible : à l'arrivée, ce qui dépasse coupe_droite n'est pas tracé.
func _visible(vue: Vue, corps: Rect2) -> Rect2:
	if vue.adversaire.coupe_droite != INF:
		corps.size.x = minf(corps.end.x, vue.position.x + vue.adversaire.coupe_droite) - corps.position.x
	return corps


## Bord gauche de la nouvelle cible à l'écran, INF tant qu'elle est entièrement cachée.
func _bord_gauche(vue: Vue) -> float:
	if vue.adversaire.visible:
		var cible := _visible(vue, _corps(vue.adversaire))
		return cible.position.x if cible.size.x > 0 else INF
	if (vue._sortant != null and vue._impact > Vue.FIN_SORTIE) or not vue._cadre_objet.has_area():
		return INF
	return vue.position.x + vue._cadre_objet.position.x


func _geometrie(vue: Vue, cas: String) -> void:
	# Sous le titre posé, les Mons restent sous sa rangée ; titre rangé, ils montent jusqu'à PLAFOND_LIBRE.
	var haut := 18.0 if vue.bandeau else lerpf(Vue.PLAFOND_LIBRE, 15.0, vue._part_titre)
	var scene := Rect2(vue.position + Vector2(0, haut), Vector2(vue._terrain, 43 - haut))
	var chiffre := vue._cadre_coup
	chiffre.position += vue.position
	if chiffre.has_area():
		verifier(scene.encloses(chiffre) and chiffre.size.x >= 14, cas + " place du nombre " + str(chiffre))
	if vue._cadre_objet.has_area():
		var objet := vue._cadre_objet
		objet.position += vue.position
		verifier(scene.encloses(objet) and not objet.intersects(chiffre), cas + " gisement ou cible sortante")
	var droite := scene.end.x
	if vue.adversaire.visible:
		var coupe := vue.adversaire.coupe_droite
		verifier(coupe == INF or vue.position.x + coupe < scene.end.x, cas + " la cible qui arrive reste derrière les cartels")
		var cible := _visible(vue, _corps(vue.adversaire))
		if cible.size.x > 0:
			verifier(scene.encloses(cible) and not cible.intersects(chiffre), cas + " cible hors des textes " + str(cible))
			droite = cible.position.x
		verifier(is_equal_approx(absf(vue.adversaire.scale.x), vue.adversaire.scale.y), cas + " cible sans écrasement")
	for v: Mon in vue.heros.values():
		var corps := _corps(v)
		verifier(not corps.intersects(chiffre), cas + " corps hors du chiffre")
		if vue._recolte and vue._elan + vue._frappe > 0:
			var outil := vue._maillet(v) * Vue.TETE_MAILLET
			outil.position += vue.position
			verifier(scene.encloses(outil) and not outil.grow(0.99).intersects(chiffre), cas + " maillet dégagé")
		verifier(scene.encloses(corps) and corps.end.x <= droite, cas + " silhouette distincte sous le titre " + str(corps))
		verifier(v.scale.x == v.scale.y and v.intervalle_clic().x >= scene.position.x, cas + " proportions et poignée")
		droite = corps.position.x


func test_coups_et_recoltes_jusqu_a_la_capture_sans_changer_la_partie() -> void:
	for w: int in [320, 365]:
		var essai := _carte_deux(w)
		var jeu := essai.jeu
		var p := jeu.partie
		var a := p.aventure
		var vue := jeu.affichage
		var temoin := Vue.Partie.new()
		temoin.depuis_dict(p.vers_dict())
		temoin.hasard.state = p.hasard.state
		temoin.hasard_butin.state = p.hasard_butin.state
		var gains := {}
		for image: int in 1800:
			var id := a.id_rencontre
			var restant := a.restant
			var type: String = a.cible.type
			jeu._process(0.05)
			temoin.avancer(0.05, true)
			var cas := "%d px, %s, image %d" % [w, type, image]
			_geometrie(vue, cas)
			if id == a.id_rencontre and restant > a.restant:
				verifier(vue._cadre_coup.has_area() and vue._sortant == null, cas + " impact réel")
				if type == "ressource":
					verifier(vue._cadre_objet.end.y < vue._point.y - 3, cas + " gisement soulevé")
				else:
					verifier(vue.adversaire.rotation > 0.1, cas + " recul de la cible")
			if id == a.id_rencontre:
				continue
			gains[type] = true
			verifier(vue._cadre_coup.has_area() and vue._recolte == (type == "ressource"), cas + " bon geste sur le dernier coup")
			if type != "boss":
				verifier(vue._sortant != null and vue._cadre_objet.has_area(), cas + " c'est l'ancienne cible qui réagit")
			verifier_egal(vue._degats, restant, cas + " dernier coup plafonné")
			var chef: Mon = vue.heros[1]
			var milieu: Mon = vue.heros[2]
			var arriere: Mon = vue.heros[3]
			verifier(chef.rotation != milieu.rotation and milieu.rotation != arriere.rotation, cas + " trois gestes")
			verifier(chef.rotation < -0.10 if type == "ressource" else chef.rotation > 0.10, cas + " geste du chef")
			verifier_egal(p.vers_dict(), temoin.vers_dict(), cas + " même horloge, mêmes gains et stocks")
			if a.repos > 0:
				break
		verifier_egal(gains.size(), 3, "victoires sur ennemi, gisement et boss")
		verifier(a.repos > 0 and a.dernier_gain.capture, "première prise")
		var origine := vue._point.x
		for i: int in 26:
			jeu._process(0.1)
			_geometrie(vue, "ralliement %d px, image %d" % [w, i])
			if i == 11:
				verifier(vue.adversaire.position.x < origine - 7 and vue.adversaire.scale.x > 0,
					"le boss rejoint le trio et regarde dans le même sens")
		verifier(is_equal_approx(vue.adversaire.position.x, origine) and vue.adversaire.scale.x < 0, "retour au repos")
		essai._demonter()
		echecs.append_array(essai.echecs)


## Comme dans un jeu de barre des tâches : le trio avance, le paysage défile,
## la cible suivante entre par la droite. Seul l'affichage bouge, jamais la partie.
func test_le_trio_avance_et_la_cible_entre_par_la_droite() -> void:
	for w: int in [320, 365]:
		var essai := _carte_deux(w)
		var jeu := essai.jeu
		var p := jeu.partie
		var a := p.aventure
		var vue := jeu.affichage
		var temoin := Vue.Partie.new()
		temoin.depuis_dict(p.vers_dict())
		temoin.hasard.state = p.hasard.state
		temoin.hasard_butin.state = p.hasard_butin.state
		var arrivees := {}
		for image: int in 2400:
			var id := a.id_rencontre
			jeu._process(0.05)
			temoin.avancer(0.05, true)
			if id == a.id_rencontre or a.repos > 0:
				continue
			var type: String = a.cible.type
			var cas := "%d px, %s, rencontre %d" % [w, type, a.id_rencontre]
			verifier(_bord_gauche(vue) == INF and vue._arrivee == 0.0, cas + " la cible attend hors champ")
			var parcours := vue._parcours
			var fond := vue._verger.uv
			var gauche := INF
			var marche := false
			while a.secondes + p.fraction_seconde < a.secondes_par_coup * Vue.FIN_MARCHE:
				jeu._process(0.05)
				temoin.avancer(0.05, true)
				_geometrie(vue, cas)
				verifier(vue._parcours >= parcours, cas + " le chemin avance toujours vers la droite")
				parcours = vue._parcours
				marche = marche or vue._marche > 0.5
				var bord := _bord_gauche(vue)
				verifier(bord <= gauche, cas + " la cible vient de la droite")
				gauche = bord
			verifier(vue._verger.uv != fond and marche, cas + " paysage défilé et trio en marche")
			verifier(vue._arrivee == 1.0 and vue.adversaire.coupe_droite == INF and vue._part_objet == 1.0
				and gauche < INF, cas + " face à face, cible entière")
			verifier_egal(a.restant, int(a.cible.total), cas + " aucun coup pendant la marche")
			fond = vue._verger.uv
			jeu._process(0.25)
			temoin.avancer(0.25, true)
			verifier(vue._verger.uv == fond and vue._marche == 0.0, cas + " arrêt pendant le combat")
			verifier_egal(p.vers_dict(), temoin.vers_dict(), cas + " même partie qu'à l'arrêt")
			arrivees[type] = true
			if arrivees.size() == 2:
				break
		verifier_egal(arrivees.size(), 2, "%d px : un ennemi et un gisement arrivent" % w)
		essai._demonter()
		echecs.append_array(essai.echecs)


func test_rejeu_et_reouverture_ne_rejouent_pas_la_prise() -> void:
	for w: int in [320, 365]:
		var essai := _carte_deux(w)
		var jeu := essai.jeu
		var a := jeu.partie.aventure
		var vue := jeu.affichage
		for tour: int in 2:
			for i: int in 180:
				jeu._process(1.0)
				if a.repos > 0:
					break
			verifier(a.repos > 0 and a.dernier_gain.capture == (tour == 0), "capture puis victoire simple")
			if tour == 0:
				essai._vue("village", w)
				var temps := vue._temps
				jeu._process(0.2)
				verifier_egal(vue._temps, temps, "pas d'animation cachée")
				essai._vue("aventure", w)
				verifier_egal(vue._degats, 0, "aucun impact à la réouverture")
			jeu._process(1.0)
			verifier(vue.adversaire.position.x == vue._point.x and vue.adversaire.scale.x < 0,
				"aucun ralliement à la réouverture ou au rejeu")
			var equipe := essai.ui._cadre_equipe().get_center()
			var replay := vue.position + vue._bouton().get_center()
			verifier(essai._garde(equipe) and essai._garde(replay), "Team et Replay accessibles")
			for droite: bool in [true, false]:
				var centre := Vue.Bande.cadre_poignee(w, droite, 0).get_center()
				verifier(essai._garde(centre), "poignée accessible")
				var evt := InputEventMouseButton.new()
				evt.position = centre
				evt.button_index = MOUSE_BUTTON_LEFT
				evt.pressed = true
				essai.bande.get_viewport().push_input(evt, true)
				verifier_egal(essai.ui._geste, 1 if droite else -1, "poignée de largeur ou de déplacement")
				evt.pressed = false
				essai.bande.get_viewport().push_input(evt, true)
			verifier(not essai._garde(Vector2(15, 24)), "interstice transparent")
			essai._clic(equipe)
			verifier(essai.ui.panneau_ouvert(), "Team ouvre le panneau")
			essai.ui.fermer_panneau()
			essai._clic(replay)
			verifier_egal(a.niveau, 2, "Replay 2 reste cliquable")
			jeu._process(a.repos - jeu.partie.fraction_seconde)
		essai._demonter()
		echecs.append_array(essai.echecs)


func test_recharger_la_sauvegarde_du_boss_pendant_le_repos() -> void:
	for w: int in [320, 365]:
		var essai := _carte_deux(w)
		for i: int in 180:
			essai.jeu._process(1)
			if essai.jeu.partie.aventure.repos > 0:
				break
		var avant := essai.jeu.partie.aventure
		verifier(avant.repos > 0 and avant.dernier_gain.capture and essai.jeu.affichage._accueil > 0, "capture en cours")
		# La vraie scène sauvegarde à la fermeture. Même chemin jetable à la réouverture.
		essai.bande.free()
		essai.bande = load("res://scenes/bande.tscn").instantiate()
		(Engine.get_main_loop() as SceneTree).root.add_child(essai.bande)
		DepartTrio.completer(essai.bande.get_node("Jeu").partie)
		essai.jeu = essai.bande.get_node("Jeu")
		essai.ui = essai.bande.get_node("Interface")
		essai._vue("aventure", w)
		var vue := essai.jeu.affichage
		verifier_egal(essai.jeu.partie.aventure.dernier_gain, avant.dernier_gain, "bilan retrouvé")
		for i: int in 25:
			essai.jeu._process(0.1)
			verifier(vue._accueil == 0 and vue._degats == 0 and vue.adversaire.scale.x < 0, "aucun faux événement")
		essai._demonter()
		echecs.append_array(essai.echecs)
