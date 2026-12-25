extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Partie := preload("res://scripts/jeu/partie.gd")


func _neuve() -> Partie:
	var p := Partie.new()
	p.hasard.seed = 2989
	p.hasard_butin.seed = 2989
	p.atelier.hasard.seed = 2989
	DepartTrio.nouvelle(p)
	return p


func _stock(p: Partie) -> Array:
	return [p.ressources.minerai, p.ressources.recolte, p.ressources.outils, p.ressources.plats]


func _acheter(p: Partie, id: String) -> void:
	var offre := p.consulter_talent_village(id)
	verifier_egal(offre.refus, "", "achat possible " + id)
	var attendu := p.ressources.duplicate()
	for nom: String in offre.prix:
		attendu[nom] = Partie._quantite(attendu[nom] - offre.prix[nom])
	verifier(p.acheter_talent_village(id), "achat " + id)
	verifier_egal(p.ressources, attendu, "débit exact et unique " + id)
	verifier_egal(p.consulter_talent_village(id).rang, offre.rang + 1, "un seul rang " + id)


func _refuser(p: Partie, id: String, motif: String) -> void:
	var avant := p.vers_dict()
	verifier_egal(p.consulter_talent_village(id).refus, motif, id)
	verifier(not p.acheter_talent_village(id), "refus " + motif)
	verifier_egal(p.vers_dict(), avant, "aucun changement sur refus " + motif)


## Une seconde de production réellement encaissée, avec l'équipe de départ en aventure.
func _mesurer_mine(p: Partie) -> float:
	var stock := _stock(p)
	var taux: float = p.revenus().mine
	var projection: Dictionary = p.prevoir_aventure()
	verifier_egal(projection.revenus_bruts.mine, taux, "le taux de l'aperçu suit la mine")
	p.avancer(1.0, true)
	var gain := Partie._quantite(p.ressources.minerai - stock[0])
	verifier_egal(gain, Partie._quantite(taux / 3600.0), "minerai reçu en une seconde")
	print("Stocks M/R/O/P ", stock, " → mine ", taux, "/h, encaissé en 1 s ", gain)
	return gain


func test_rythme_depart_achat_et_relecture() -> void:
	var p := _neuve()
	p.avancer(89.0, true)
	verifier_egal(p.vers_dict().talents_village, DepartTrio.TALENTS, "aucun achat automatique")
	var initial := _mesurer_mine(p)
	verifier(initial > 0.0, "une mine active avant l'achat")
	_refuser(p, "mine_atelier", "parent")
	_refuser(p, "ferme_cuisine", "parent")
	print("90 s avant achat ", _stock(p))
	_acheter(p, "production")
	var base := _mesurer_mine(p)
	verifier(is_equal_approx(base, initial * 1.02), "premier achat +2 %")
	for id: String in ["mine_atelier", "ferme_cuisine"]:
		var offre := p.consulter_talent_village(id)
		verifier_egal([offre.parent, offre.refus, offre.bonus_actuel, offre.bonus_suivant],
			["production", "", 0, 4], "spécialité débloquée " + id)
	_acheter(p, "mine_atelier")
	var specialite := _mesurer_mine(p)
	verifier(is_equal_approx(specialite, initial * 1.06), "2 + 4 % appliqués une seule fois")
	verifier_egal(p.bonus_talent_village("ferme"), 2, "la ferme garde le seul bonus commun")
	var chemin := "user://tests/talents_village_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	verifier(p.sauvegarder(chemin, 1000.0), "écriture du fichier isolé")
	var relue := Partie.new()
	verifier(not relue.charger(chemin, 1000.0).is_empty(), "relecture réelle")
	verifier_egal(relue.vers_dict().talents_village, DepartTrio.TALENTS.merged({"production": 1, "mine_atelier": 1}),
		"rangs relus")
	verifier_egal(relue.ressources, p.ressources, "aucune nouvelle facturation")
	verifier_egal(relue.revenus(), p.revenus(), "taux relus")
	print("Relecture ", relue.vers_dict().talents_village, " stocks ", _stock(p), " → ", _stock(relue))
	var absence := Partie.new()
	var bilan := absence.charger(chemin, 1060.0)
	p.simuler_hors_ligne(60.0)
	verifier_egal(bilan.secondes, 60.0, "absence appliquée")
	verifier_egal(absence.ressources, p.ressources, "talents actifs dès le rattrapage")
	verifier_egal(DirAccess.remove_absolute(ProjectSettings.globalize_path(chemin)), OK, "retrait du fichier de test")


func test_prix_et_premieres_recoltes() -> void:
	var p := _neuve()
	p.avancer(60.0, true)
	var catalogue := p.catalogue_talents_village()
	verifier_egal(catalogue.size(), 10, "trois branches, six spécialités et Renfort")
	var branches := {}
	for id: String in catalogue:
		var fiche: Dictionary = catalogue[id]
		# Renfort : deux places à ouvrir, vérifiées par tests/jeu/test_places_equipe.gd. Le décor les possède déjà.
		var rangs := 2 if id == "renfort" else 3
		verifier_egal([fiche.maximum, fiche.prix.size()], [rangs, rangs], "rangs " + id)
		if fiche.parent != "":
			branches[fiche.parent] = branches.get(fiche.parent, 0) + 1
		elif id != "renfort":
			verifier_egal(p.consulter_talent_village(id).refus, "", "accessible en une minute " + id)
		var precedent := 0
		for i: int in fiche.maximum:
			var prix: Dictionary = fiche.prix[i]
			var total := 0
			for nom: String in prix:
				verifier(nom in ["minerai", "recolte", "outils", "plats"], "ressource du village " + nom)
				verifier(prix[nom] > 0 and prix[nom] <= p.plafond_ressource(nom) * p.carburant.seuil(), "prix accessible")
				total += prix[nom]
			verifier(total > precedent, "prix non nul et croissant " + id)
			precedent = total
			if fiche.parent != "":
				var parent: Dictionary = catalogue[fiche.parent].prix[i]
				for nom: String in parent:
					verifier(prix[nom] > parent[nom], "spécialité plus chère " + id)
	verifier_egal(branches, {"production": 2, "apprentissage": 2, "couveuse": 2}, "trois branches indépendantes")
	p.avancer(30.0, true)
	for id: String in branches:
		_acheter(p, id)
	verifier_egal(p.ressources.plats, 0.0, "trois premiers rangs cumulables en 90 s sans plat")


func test_tous_les_rangs_cumulables_et_actifs() -> void:
	var p := _neuve()
	for nom: String in p.cout_couveuse_2():
		p.crediter(nom, p.cout_couveuse_2()[nom])
	verifier(p.debloquer_couveuse_2(), "deux places payées")
	# Même le stock disponible avec le trop-plein actif au niveau 1 peut financer tout l'arbre.
	for nom: String in ["minerai", "recolte", "outils", "plats"]:
		p.crediter(nom, p.plafond_ressource(nom) * p.carburant.seuil())
	var catalogue := p.catalogue_talents_village()
	for id: String in catalogue:
		# Le décor possède déjà Renfort ; ses places n'ont pas de bonus en pourcentage.
		if DepartTrio.TALENTS.has(id):
			continue
		for i: int in catalogue[id].maximum:
			_acheter(p, id)
	for cible: String in ["mine", "atelier", "ferme", "cuisine", "xp_travail", "xp_aventure", "jeu_ouvert", "hors_ligne"]:
		verifier_egal(p.bonus_talent_village(cible), 18, "maximum cumulé " + cible)
	var temoin := _neuve()
	temoin.avancer(6.0, true)
	p.avancer(6.0, true)
	var xp: float = p.trouver(1).xp
	verifier(temoin.trouver(1).xp > 0.0 and is_equal_approx(xp, temoin.trouver(1).xp * 1.18), "XP d'aventure")
	p.simuler_hors_ligne(1.0)
	var travail := float(p.reglages.travail.xp_par_heure) / 3600.0
	verifier_egal(p.trouver(1).xp, Partie._quantite(xp + travail * 1.18), "XP du travail au retour")
	var duree: float = 6.0 * p.reglages.couveuse.acceleration_jeu_ouvert + 1.0
	for oeuf: Dictionary in p.oeufs:
		verifier_egal(oeuf.avancement, Partie._quantite(duree * 1.18), "vitesse en jeu et hors ligne sur chaque place")


func test_refus_et_prix_recalcule() -> void:
	var p := _neuve()
	for nom: String in ["minerai", "recolte", "outils", "plats"]:
		p.crediter(nom, 3000.0)
	_refuser(p, "inconnu", "inconnu")
	_refuser(p, "xp_aventure", "parent")
	var avant := p.vers_dict()
	var offre := p.consulter_talent_village("production")
	var catalogue := p.catalogue_talents_village()
	offre.prix.clear()
	catalogue.production.prix[0].clear()
	catalogue.production.effets.clear()
	verifier_egal(p.vers_dict(), avant, "la consultation ne modifie rien")
	var prix := {"minerai": 6, "recolte": 5, "outils": 4}
	verifier_egal(p.consulter_talent_village("production").prix, prix, "prix du moteur intact")
	p.ressources.outils = 3.99
	_refuser(p, "production", "ressources")
	p.ressources.outils = 3000.0
	for i: int in 3:
		_acheter(p, "production")
		verifier_egal(p.bonus_talent_village("mine"), 2 * (i + 1), "progression du bonus")
	_refuser(p, "production", "maximum")
	var fin := p.consulter_talent_village("production")
	verifier_egal([fin.prix, fin.bonus_actuel, fin.bonus_suivant], [{}, 6, 6], "aucun quatrième rang")


func test_nouvelle_ancienne_et_rangs_invalides() -> void:
	var p := _neuve()
	var ancienne := p.vers_dict()
	# Sans talents, c'est une partie d'avant la version 3 : elle garde ses trois places.
	ancienne.erase("talents_village")
	ancienne.version = 2
	p.avancer(90.0, true)
	_acheter(p, "production")
	DepartTrio.nouvelle(p)
	verifier_egal(p.vers_dict().talents_village, DepartTrio.TALENTS, "nouvelle partie sans rang acheté")
	verifier_egal(p.bonus_talent_village("mine"), 0, "bonus réinitialisés")
	p.avancer(90.0, true)
	_acheter(p, "production")
	p.depuis_dict(ancienne)
	verifier_egal(p.vers_dict(), _neuve().vers_dict(), "ancienne partie identique à la neuve sans achat")
	for invalide: Variant in [null, [], "1", {"inconnu": 2, "production": 4, "mine_atelier": 1,
			"ferme_cuisine": -1, "apprentissage": 1.5, "xp_aventure": true, "couveuse": "2", "hors_ligne": 3}]:
		ancienne.talents_village = invalide
		p.depuis_dict(ancienne)
		verifier_egal(p.vers_dict().talents_village, DepartTrio.TALENTS, "rangs invalides ou orphelins ignorés")
		verifier_egal(p.bonus_talent_village("mine"), 0, "aucun bonus indu")
	ancienne.talents_village = {"xp_travail": 2.0, "apprentissage": 1.0, "xp_aventure": 99, "jeu_ouvert": 1}
	p.depuis_dict(ancienne)
	verifier_egal(p.vers_dict().talents_village, DepartTrio.TALENTS.merged({"apprentissage": 1, "xp_travail": 2}),
		"rangs valides conservés")
	verifier_egal(p.bonus_talent_village("xp_travail"), 10, "les rangs relus s'additionnent")
