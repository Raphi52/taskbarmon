extends "res://tests/cas_de_test.gd"

const Partie := preload("res://scripts/jeu/partie.gd")


func test_du_premier_boss_au_minerai_et_aux_outils() -> void:
	var p := Partie.new()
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
	p.nouvelle()
	verifier_egal(p.prevoir(3, "mine").refus, "dernier", "garder un combattant")
	verifier(not p.deplacer(3, "reserve"), "pas de dernier aventurier au repos")
	verifier(not p.deplacer(42, "ferme") and not p.deplacer(2, "inconnu"), "cible et Mon réels")
	var projet := p.prevoir(1, "aventure")
	verifier(projet.duree < p.duree_parcours(), "le duo accélère le niveau")
	verifier(p.deplacer(1, "aventure"), "renfort")
	verifier_egal(p.duree_parcours(), projet.duree, "même estimation après déplacement")
	verifier(not p.deplacer(2, "reserve"), "le village garde un travailleur")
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
	verifier_egal(suite.trouver(2).poste, "ferme", "réserve libérée")
	verifier_egal(suite.aventuriers, [3], "retour à l'équipe initiale")


func test_les_quatre_batiments_et_les_dix_boss() -> void:
	var p := Partie.new()
	p.nouvelle()
	for id: String in p.village.niveaux:
		var ressource := p.ressource_du_poste(id)
		for i: int in 2:
			var offre := p.village.amelioration(id)
			var places := p.village.places(id)
			var ancien := p.village.bonus(id)
			verifier(not p.ameliorer(id), "aucune amélioration gratuite")
			p.ressources[ressource] = float(offre.cout[ressource])
			verifier(p.ameliorer(id), "palier payé")
			verifier_egal(p.ressources[ressource], 0.0, "prix exact")
			verifier(p.village.bonus(id) > ancien and p.village.places(id) > places, "places et rendement")
		verifier(not p.ameliorer(id), "maximum atteint")
	for niveau: Dictionary in p.aventure.niveaux:
		var id: String = p.especes[niveau.boss].metier
		var ancien := p.village.bonus(id)
		p.aventure.boss_vaincus[niveau.boss] = 100
		verifier(p.village.bonus(id) > ancien, "bénéfice permanent %s" % niveau.boss)
	var suite := Partie.new()
	suite.depuis_dict(p.vers_dict())
	verifier_egal(suite.village.niveaux, p.village.niveaux, "bâtiments conservés")
	verifier_egal(suite.revenus(), p.revenus(), "rendements restaurés")
