extends "res://tests/cas_de_test.gd"

const Partie := preload("res://scripts/jeu/partie.gd")


func test_du_premier_boss_au_minerai_et_aux_outils() -> void:
	var p := Partie.new()
	sans_chance(p)
	p.nouvelle()
	for i: int in 150:
		if not p.aventure.boss_vaincus.is_empty():
			break
		p.avancer(1.0, true)
	var uid: int = p.aventure.boss_vaincus.tricopaga
	var avant := p.vers_dict()
	var taux: float = p.revenus().mine
	var prevision := p.prevoir(uid, "mine")
	verifier_egal(p.vers_dict(), avant, "l'aperçu ne déplace ni ne dépense rien")
	verifier(p.deplacer(uid, "mine"), "le boss quitte son métier pour la mine")
	verifier_egal(p.revenus(), prevision.revenus, "les quatre revenus prévus sont appliqués")
	verifier(p.revenus().mine > taux, "le boss rapporte du minerai")
	var stock: float = p.ressources.minerai
	p.avancer(5.0, true)
	var gain: float = p.ressources.minerai - stock
	verifier(is_equal_approx(gain, prevision.revenus.mine * 5.0 / 3600.0), "gain réel pendant le repos")
	print("Village : %.3f -> %.3f minerai/h, crédit en 5 s = %.7f" % [taux, p.revenus().mine, gain])
	verifier(p.fabriquer("brassard"), "le butin et le travail alimentent la même recette")


func test_choix_repartis_une_seule_fois_et_conserves() -> void:
	var p := Partie.new()
	sans_chance(p)
	p.nouvelle()
	verifier(p.choisir_aventuriers([3]), "un seul aventurier par choix")
	verifier_egal(p.prevoir(3, "mine").refus, "dernier", "garder un combattant")
	verifier(not p.deplacer(3, "reserve"), "pas de dernier aventurier au repos")
	verifier(not p.deplacer(42, "ferme") and not p.deplacer(2, "inconnu"), "cible et Mon réels")
	var projet := p.prevoir(1, "aventure")
	verifier(projet.duree < p.duree_parcours(), "le duo accélère le niveau")
	verifier(p.deplacer(1, "aventure"), "renfort")
	verifier_egal(p.duree_parcours(), projet.duree, "même estimation après déplacement")
	verifier(p.deplacer(2, "reserve"), "le duo suffit sans résident")
	verifier_egal(p.revenus().ferme, 0.0, "la réserve ne produit rien")
	verifier(p.deplacer(3, "mine"), "le premier aventurier est remplacé")
	verifier(p.deplacer(2, "reserve"), "réserve explicite")
	for i: int in 5:
		p.ajouter_creature("capioche", 5, 0, "capture")
	verifier_egal(p.prevoir(2, "mine").refus, "plein", "mine complète")
	var avant := p.vers_dict()
	verifier(not p.deplacer(2, "mine"), "aucun remplacement silencieux")
	verifier_egal(p.vers_dict(), avant, "refus atomique")
	verifier(p.deplacer(4, "aventure") and p.deplacer(5, "aventure"), "trio")
	verifier_egal(p.prevoir(6, "aventure").refus, "trio", "quatrième refusé")
	p.gagner_xp(p.trouver(3), 500.0)
	p.ajouter_creature("tricopaga", 10, 0, "boss")
	p.affecter()
	p.simuler_hors_ligne(65.0)
	var suite := Partie.new()
	suite.depuis_dict(JSON.parse_string(JSON.stringify(p.vers_dict(), "", true, true)))
	verifier_egal(suite.vers_dict(), p.vers_dict(), "restauration exacte")
	verifier_egal(suite.aventuriers, [1, 4, 5], "les trois mêmes")
	for uid: int in [1, 2, 4, 5]:
		verifier_egal(suite.trouver(uid).poste, "", "ni aventurier ni réserve au travail")
	verifier_egal(suite.trouver(3).poste, "mine", "hors métier maintenu")
	suite.automatique()
	verifier_egal(suite.trouver(2).consigne, "auto", "réserve libérée")
	verifier_egal(suite.aventuriers, [1, 2, 3], "retour à l'équipe initiale")


func test_remplacement_direct_et_prevision_sans_eviction_implicite() -> void:
	var p := Partie.new()
	p.nouvelle()
	var c := p.ajouter_creature("capioche", 3, 0, "capture")
	verifier(p.deplacer(c.uid, "cuisine"), "poste explicite")
	var etat := p.vers_dict()
	verifier_egal(p.prevoir(c.uid, "aventure").refus, "trio", "aucune éviction implicite")
	verifier(not p.remplacer_aventurier(2, 1) and not p.remplacer_aventurier(0, c.uid)
		and not p.remplacer_aventurier(42, c.uid) and not p.remplacer_aventurier(2, 42), "UID distincts et réels")
	var projet := p.prevoir(c.uid, "aventure", 2)
	verifier_egal(projet.equipe, [1, c.uid, 3], "même rang")
	verifier_egal(p.vers_dict(), etat, "aucun effet avant le dépôt")
	verifier(p.remplacer_aventurier(2, c.uid), "remplacement en un geste")
	verifier_egal([p.aventuriers, p.revenus(), p.duree_parcours()], [projet.equipe, projet.revenus, projet.duree],
		"revenus du seul Mon rentré et durée du nouveau trio")
	verifier_egal([c.poste, p.trouver(2).poste], ["", "ferme"], "un seul rôle par Mon")
	verifier(p.revenus().ferme > 0 and p.revenus().cuisine == 0, "aucun revenu du poste quitté")
	verifier(p.deplacer(c.uid, "auto") and p.deplacer(2, "aventure"), "rappel et retour par les commandes du village")
	verifier_egal(p.aventuriers, [1, 3, 2], "ordre choisi")


func test_les_quatre_batiments_et_les_dix_boss() -> void:
	var p := Partie.new()
	p.nouvelle()
	verifier_egal(p.village.niveau_max(), 10, "dix niveaux de bâtiment")
	for id: String in p.village.niveaux:
		var ressource := p.ressource_du_poste(id)
		verifier_egal(p.plafond_ressource(ressource), 9999.0, "plafond de départ " + id)
		for palier: int in range(2, 11):
			var offre := p.village.amelioration(id)
			verifier(not offre.is_empty(), "%s offre niveau %d" % [id, palier])
			var places := p.village.places(id)
			var ancien := p.village.bonus(id)
			var ancien_plafond := p.plafond_ressource(ressource)
			for nom: String in p.ressources:
				p.ressources[nom] = 0.0
			verifier(not p.ameliorer(id), "aucune amélioration gratuite %s niv %d" % [id, palier])
			if offre.cout.size() > 1:
				# La ressource locale seule ne suffit pas si une ressource secondaire est demandée.
				p.ressources[ressource] = float(offre.cout[ressource])
				verifier(not p.ameliorer(id), "ressource secondaire exigée %s niv %d" % [id, palier])
				verifier_egal(p.ressources[ressource], float(offre.cout[ressource]), "refus atomique %s niv %d" % [id, palier])
			for nom: String in offre.cout:
				p.ressources[nom] = float(offre.cout[nom])
			verifier(p.ameliorer(id), "palier payé %s niv %d" % [id, palier])
			for nom: String in offre.cout:
				verifier_egal(p.ressources[nom], 0.0, "prix exact %s %s niv %d" % [id, nom, palier])
			verifier_egal(p.village.niveaux[id], palier, "niveau %d atteint pour %s" % [palier, id])
			verifier(p.village.bonus(id) > ancien and p.village.places(id) >= places, "places et rendement %s niv %d" % [id, palier])
			verifier(p.plafond_ressource(ressource) > ancien_plafond, "plafond en hausse %s niv %d" % [id, palier])
		verifier_egal(p.village.places(id), 7, "sept places au niveau 10 pour " + id)
		verifier(is_equal_approx(p.village.bonus(id), 2.0), "+200 % au niveau 10 pour " + id)
		verifier_egal(p.plafond_ressource(ressource), 40000.0, "plafond 40 000 au niveau 10 pour " + id)
		verifier(p.village.amelioration(id).is_empty() and not p.ameliorer(id), "maximum atteint pour " + id)
	for niveau: Dictionary in p.aventure.niveaux:
		var id: String = p.especes[niveau.boss].metier
		var ancien := p.village.bonus(id)
		p.aventure.boss_vaincus[niveau.boss] = 100
		verifier(p.village.bonus(id) > ancien, "bénéfice permanent %s" % niveau.boss)
	var suite := Partie.new()
	suite.depuis_dict(p.vers_dict())
	verifier_egal(suite.village.niveaux, p.village.niveaux, "bâtiments conservés")
	verifier_egal(suite.revenus(), p.revenus(), "rendements restaurés")
	for id: String in suite.village.niveaux:
		verifier_egal(suite.plafond_ressource(suite.ressource_du_poste(id)), 40000.0, "plafond restauré " + id)


func test_plafond_stock_evolutif_par_ressource_et_excedent_ancien() -> void:
	var p := Partie.new()
	p.nouvelle()
	verifier_egal(p.plafond_ressource("minerai"), 9999.0, "mine niv 1 à 9 999")
	verifier_egal(p.plafond_ressource("recolte"), 9999.0, "ferme niv 1 à 9 999")
	verifier_egal(p.crediter("minerai", 15000.0), 9999.0, "plafonné à 9 999 au niv 1")
	verifier_egal(p.ressources.minerai, 9999.0, "stock minerai à 9 999")
	verifier(p.ameliorer("mine"), "passage mine niv 2")
	var plafond_niv2 := p.plafond_ressource("minerai")
	verifier(plafond_niv2 > 9999.0 and p.plafond_ressource("recolte") == 9999.0, "plafond propre à chaque bâtiment")
	p.crediter("minerai", 5000.0)
	verifier_egal(p.ressources.minerai, plafond_niv2, "nouveau plafond utilisable aussitôt")
	# Un ancien excédent au-dessus du plafond reste dépensable sans bloquer ni fondre.
	p.ressources.recolte = 15000.0
	verifier_egal(p.crediter("recolte", 25.0), 0.0, "aucun gain au-delà du plafond")
	verifier_egal(p.ressources.recolte, 15000.0, "ancien excédent préservé")
	verifier(p.payer({"recolte": 50}), "excédent dépensable")
	verifier_egal(p.ressources.recolte, 14950.0, "dépense débitée de l'excédent")
