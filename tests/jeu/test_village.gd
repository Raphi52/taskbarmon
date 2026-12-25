extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Partie := preload("res://scripts/jeu/partie.gd")


func test_besoin_de_la_mine_et_paiement_du_dernier_outil() -> void:
	var p := Partie.new()
	sans_chance(p)
	DepartTrio.nouvelle(p)
	p.village.niveaux.mine = 4
	p.aventure.niveau_debloque = 2
	var cartes := {1: {"numero": 1, "accessible": true, "defaite": false,
			"par_minute": {"minerai": 9.0, "outils": 0.0, "recolte": 1.0, "plats": 0.0}},
		2: {"numero": 2, "accessible": true, "defaite": false,
			"par_minute": {"minerai": 1.0, "outils": 5.0, "recolte": 0.0, "plats": 0.0}}}
	var offre_initiale: Dictionary = p._besoins(cartes).mine
	verifier_egal([offre_initiale.ressource, offre_initiale.manque, offre_initiale.carte],
		["minerai", 450.0, 1], "priorité au minerai quand les deux ressources manquent")
	p.ressources.minerai = 450.0
	for outils: float in [0.0, 149.0, 150.0 - 1.0 / Partie.PRECISION, 150.0]:
		p.ressources.outils = outils
		var avant := p.ressources.duplicate()
		var offre: Dictionary = p._besoins(cartes).mine
		var pret := outils == 150.0
		verifier_egal(offre.cout, {"minerai": 450, "outils": 150}, "prix du niveau 5")
		verifier_egal(offre.manque == 0.0, p.peut_payer(offre.cout), "même seuil que la caisse à %s outils" % outils)
		if not pret:
			verifier_egal([offre.ressource, offre.stock, offre.carte], ["outils", outils, 2], "carte des outils")
			verifier_egal(offre.manque, Partie._quantite(150.0 - outils), "montant manquant exact")
		else:
			verifier_egal(offre.carte, 0, "aucun conseil superflu")
		verifier_egal(p.ressources, avant, "aucun débit en consultant")
		verifier_egal(p.ameliorer("mine"), pret, "achat au dernier outil")
		if not pret:
			verifier_egal(p.ressources, avant, "refus sans aucun prélèvement")
	verifier_egal([p.village.niveaux.mine, p.ressources.minerai, p.ressources.outils], [5, 0.0, 0.0], "prix intégral")


## Même mineur pendant une heure. On ne compte ni le butin des combats ni les captures.
## Le poste et chaque créature ont leur propre délai dans jeu.gd.
func _heure_de_mine(poste: bool, caresse: bool) -> Dictionary:
	var p := Partie.new()
	sans_chance(p)
	p.hasard.seed = 13
	DepartTrio.nouvelle(p)
	var mineur := p.ajouter_creature("capioche", 5, 0, "capture")
	var attente := int(p.reglages.coup_de_pouce.attente_secondes)
	var xp := 0.0
	for seconde: int in 3600:
		if seconde % attente == 0:
			if poste:
				p.recolter_poste("mine")
			if caresse:
				p.coup_de_pouce(mineur.uid)
		p._travailler_et_couver(1.0, true)
	for niveau: int in range(5, mineur.niveau):
		xp += p.xp_pour_niveau(niveau)
	return {"minerai": p.ressources.minerai, "xp": xp + mineur.xp}


func test_une_heure_de_clics_reste_un_appoint_meme_en_cumulant_les_caresses() -> void:
	var seul := _heure_de_mine(false, false)
	var poste := _heure_de_mine(true, false)
	var caresse := _heure_de_mine(false, true)
	var cumul := _heure_de_mine(true, true)
	print("Mine 1 h : auto %.3f, poste %.3f (×%.3f), caresses %.3f, cumul %.3f (×%.3f), XP %.3f → %.3f" %
		[seul.minerai, poste.minerai, poste.minerai / seul.minerai, caresse.minerai, cumul.minerai,
		cumul.minerai / seul.minerai, seul.xp, cumul.xp])
	verifier(seul.minerai > 0 and seul.xp > 0, "travail automatique sans clic")
	verifier(poste.minerai > seul.minerai and caresse.minerai > seul.minerai, "les deux gestes aident")
	verifier(cumul.minerai > maxf(poste.minerai, caresse.minerai) and cumul.minerai <= seul.minerai * 1.2,
		"poste et caresses ensemble : au plus 20 % de minerai en plus")
	verifier_egal(poste.xp, seul.xp, "pas d'XP au clic sur le poste")
	verifier(cumul.xp > seul.xp and cumul.xp <= seul.xp * 1.2, "caresses : au plus 20 % d'XP en plus")


func test_du_premier_boss_au_minerai_et_aux_outils() -> void:
	var p := Partie.new()
	sans_chance(p)
	DepartTrio.nouvelle(p)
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
	DepartTrio.nouvelle(p)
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
	DepartTrio.nouvelle(p)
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


func test_dix_niveaux_par_credits_avec_maitrise_et_voisins_au_niveau_un() -> void:
	for poste: Dictionary in Partie.new().postes():
		var p := Partie.new()
		DepartTrio.nouvelle(p)
		p.activer_maitrise_auto(true)
		verifier_egal(p.carburant.seuil(), 0.8, "seuil de Maîtrise inchangé")
		var id: String = poste.id
		for niveau: int in range(2, 11):
			var cout: Dictionary = p.village.amelioration(id).cout
			var cas := "%s niv %d" % [id, niveau]
			verifier(cout.has(poste.ressource) and (niveau < 5 or cout.has(poste.ressource_secondaire)),
				cas + " deux ressources à partir du niveau 5")
			for nom: String in cout:
				var avant: float = p.ressources[nom]
				var verse := p.carburant.verse
				var plafond := p.plafond_ressource(nom)
				var seuil := plafond * p.carburant.seuil()
				verifier(cout[nom] <= seuil, "%s : %s coûte %d pour %.1f disponibles" % [cas, nom, cout[nom], seuil])
				var ajoute := p.crediter(nom, plafond)
				verifier(is_equal_approx(avant + ajoute, seuil), cas + " stock au seuil " + nom)
				verifier(is_equal_approx(ajoute + p.carburant.verse - verse, plafond),
					cas + " tout le surplus rejoint la Maîtrise " + nom)
			var stocks := p.ressources.duplicate()
			if niveau == 10:
				print("Maîtrise 80 %% : %s, prix %s, disponibles %.1f / %.1f" %
					[cas, cout, stocks[poste.ressource], stocks[poste.ressource_secondaire]])
			verifier(p.ameliorer(id) and p.village.niveaux[id] == niveau and p.carburant.maitrise_auto,
				cas + " acheté sans couper la Maîtrise")
			for nom: String in cout:
				verifier(is_equal_approx(p.ressources[nom], stocks[nom] - cout[nom]), cas + " solde exact " + nom)
		verifier(p.village.amelioration(id).is_empty(), id + " au maximum")


func test_les_quatre_batiments_et_les_dix_boss() -> void:
	var p := Partie.new()
	DepartTrio.nouvelle(p)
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
	DepartTrio.nouvelle(p)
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
	var ancienne := p.vers_dict()
	ancienne.ressources.recolte = 15000.0
	p.depuis_dict(ancienne)
	verifier_egal(p.crediter("recolte", 25.0), 0.0, "aucun gain au-delà du plafond")
	p.activer_maitrise_auto(true)
	verifier_egal(p.crediter("recolte", 25.0), 0.0, "seul le nouveau gain part à la Maîtrise")
	verifier_egal(p.carburant.verse, 25.0, "le stock ancien ne se convertit pas")
	verifier_egal(p.ressources.recolte, 15000.0, "ancien excédent préservé")
	verifier(p.payer({"recolte": 50}), "excédent dépensable")
	verifier_egal(p.ressources.recolte, 14950.0, "dépense débitée de l'excédent")
