## Couveuse (scripts/jeu/partie.gd) : elle consomme des ressources, l'œuf éclot en heures réelles, plus vite jeu
## ouvert. Seule la vraie naissance en jeu ouvert permet une demande d'apparence.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Partie := preload("res://scripts/jeu/partie.gd")


func _partie_riche() -> Partie:
	var partie: Partie = Partie.new()
	partie.hasard.seed = 11
	DepartTrio.nouvelle(partie)
	partie.ressources.merge({"minerai": 100.0, "recolte": 100.0, "outils": 100.0, "plats": 0.0}, true)
	return partie


func _secondes_incubation(clics: bool) -> int:
	var p := _partie_riche()
	sans_chance(p)
	var attente := int(p.reglages.coup_de_pouce.attente_secondes)
	var duree: float = p.reglages.couveuse.duree_heures * 3600.0
	p.oeuf = {"espece": "capioche", "avancement": 0.0, "duree": duree}
	var depart := p.creatures.size()
	for seconde: int in ceili(duree):
		if clics and seconde % attente == 0:
			verifier(p.rechauffer_oeuf(), "œuf réchauffé")
		p._travailler_et_couver(1.0, true)
		if p.creatures.size() > depart:
			return seconde + 1
	return 0


func test_le_rechauffage_soutenu_reste_un_appoint() -> void:
	var seul := _secondes_incubation(false)
	var aide := _secondes_incubation(true)
	print("Incubation ouverte : %d s sans clic, %d s avec clics" % [seul, aide])
	verifier(aide > 0 and aide < seul and seul <= 1.2 * aide, "un clic à chaque délai : vitesse accrue de 20 % maximum")


func test_les_40_especes_naissent_travaillent_evoluent_et_se_capturent() -> void:
	var p := Partie.new()
	var relue := Partie.new()
	var oeufs := {}
	var captures := {}
	var passages: Array[Dictionary] = []
	p.sauvage_apparue.connect(func(s: Dictionary) -> void: passages.append(s))
	# Les graines ne choisissent pas l'espèce. Le vrai tirage et les chances de capture
	# du jeu doivent couvrir les deux voies, sans victoire préalable sur un boss.
	for graine: int in 2048:
		if captures.size() == 40 and oeufs.size() == 40:
			break
		p.hasard.seed = graine
		DepartTrio.nouvelle(p)
		p.ressources.merge(p.reglages.couveuse.cout, true)
		# Une sauvage ne passe que dans son décor : l'équipe explore toutes les cartes tour à tour.
		p.aventure.niveau = 1 + graine % p.aventure.niveaux.size()
		p.prochain_sauvage = 1.0
		p.avancer(1.0, true)
		if p.oeuf.is_empty() or passages.is_empty():
			verifier(false, "un œuf et une rencontre attendus")
			return
		var sauvage: Dictionary = passages.pop_back()
		var espece: String = p.oeuf.espece
		if not oeufs.has(espece):
			p.oeuf.avancement = p.oeuf.duree - 1.0
			var uid := p.prochain_uid
			p.avancer(1.0, true)
			var mon := p.trouver(uid)
			verifier_egal([mon.espece, mon.stade, mon.variante, mon.boss], [espece, 1, 0, false], espece)
			var poste: String = p.especes[espece].metier
			verifier_egal(mon.poste, poste, "métier de " + espece)
			var stock := p.ressource_du_poste(poste)
			var avant: float = p.ressources[stock]
			p.avancer(1.0, true)
			verifier(p.ressources[stock] > avant and mon.xp > 0, "production et expérience de " + espece)
			for niveau: int in range(1, int(p.reglages.niveaux.niveau_evolution)):
				p.gagner_xp(mon, p.xp_pour_niveau(niveau))
			verifier_egal(mon.stade, 2, "évolution de " + espece)
			relue.depuis_dict(JSON.parse_string(JSON.stringify(p.vers_dict())))
			var retour := relue.trouver(uid)
			verifier_egal([retour.espece, retour.stade, retour.niveau, retour.rangs, retour.poste],
				[espece, 2, mon.niveau, mon.rangs, poste], "reprise de " + espece)
			oeufs[espece] = true
		if not captures.has(sauvage.espece) and p.tenter_capture(sauvage):
			var prise: Dictionary = p.creatures.back()
			verifier_egal([prise.espece, prise.variante, prise.boss], [sauvage.espece, 0, false], "capture")
			captures[prise.espece] = true
	verifier_egal([oeufs.size(), captures.size()], [40, 40], "deux accès aux quatre séries")
	for id: String in p.especes:
		verifier(oeufs.has(id) and captures.has(id), "espèce obtenable " + id)
	print("ACCÈS ", oeufs.size(), " éclosions, métiers, évolutions et reprises, ", captures.size(), " captures distinctes")


func test_une_variante_hors_aventure_ne_devient_pas_un_boss() -> void:
	var p := _partie_riche()
	verifier(p.ajouter_creature("moussel", 1, 0, "boss").is_empty(), "pas de capture de boss hors carte")
	var mon := p.ajouter_creature("moussel", 1, 0, "capture")
	var sauvegarde := p.vers_dict()
	sauvegarde.creatures.back().boss = true
	p.depuis_dict(sauvegarde)
	verifier(not p.trouver(mon.uid).boss, "aucun statut de boss indu à la reprise")
	p.demonstration = true
	verifier(not p.ajouter_rare("moussel", 2).boss, "la démo respecte les dix cartes")
	verifier(p.ajouter_rare("bouloche", 2).boss, "le boss de démo reste disponible")


func test_sans_ressources_la_couveuse_attend() -> void:
	var partie: Partie = Partie.new()
	DepartTrio.nouvelle(partie)
	partie.ressources = {"minerai": 0.0, "recolte": 0.0, "outils": 0.0, "plats": 0.0}
	partie.creatures.clear()
	partie.avancer(60.0, true)
	verifier(partie.oeuf.is_empty(), "pas d'œuf sans ressources")
	verifier_egal(partie.avancement_oeuf(), -1.0, "couveuse vide")
	verifier_egal(partie.secondes_avant_eclosion(true), -1, "aucun délai sans œuf")


func test_le_compte_a_rebours_annonce_la_seconde_de_la_naissance() -> void:
	var p := _partie_riche()
	p.oeuf = {"espece": "capioche", "avancement": 3.75, "duree": 11.0}
	var naissances: Array[String] = []
	p.creature_ajoutee.connect(func(_c: Dictionary, origine: String) -> void: naissances.append(origine))
	verifier_egal(p.secondes_avant_eclosion(false), 8, "hors ligne arrondi à la seconde supérieure")
	var restant := p.secondes_avant_eclosion(true)
	verifier_egal(restant, 3, "vitesse de la couveuse en jeu")
	p.avancer(restant - 0.1, true)
	verifier(naissances.is_empty() and p.secondes_avant_eclosion(true) == 1, "dernière seconde")
	p.avancer(0.1, true)
	verifier_egal(naissances, ["eclosion"], "une seule naissance au moment annoncé")


func test_hors_ligne_l_oeuf_attend_le_dernier_ingredient() -> void:
	var p := _partie_riche()
	# Il faut exactement 45 s au mineur pour réunir le prix du premier œuf.
	verifier(p.deplacer(1, "mine"), "affectation à la mine")
	var debit := p.production_par_seconde(p.trouver(1))
	verifier(debit > 0.0, "mineur affecté")
	p.ressources.minerai = p.reglages.couveuse.cout.minerai - debit * 45.0
	var suite := Partie.new()
	suite.depuis_dict(p.vers_dict())
	p.simuler_hors_ligne(60.0)
	suite.simuler_hors_ligne(45.0)
	suite.simuler_hors_ligne(15.0)
	verifier_egal(p.oeuf.get("avancement"), 15.0, "seules les secondes après le paiement comptent")
	verifier_egal(suite.oeuf.get("avancement"), 15.0, "même progression après deux absences")
	verifier_egal(p.ressources, suite.ressources, "un seul paiement")


func test_la_couveuse_tient_compte_du_niveau_gagne_pendant_l_absence() -> void:
	var p := _partie_riche()
	verifier(p.deplacer(1, "mine"), "mineur affecté")
	var mineur := p.trouver(1)
	mineur.xp = p.xp_pour_niveau(1) - p.reglages.travail.xp_par_heure * 30.0 / 3600.0
	p.ressources.minerai = p.reglages.couveuse.cout.minerai - p.production_par_seconde(mineur) * 50.0
	var suite := Partie.new()
	suite.depuis_dict(p.vers_dict())
	p.simuler_hors_ligne(60.0)
	suite.simuler_hors_ligne(30.0)
	suite.simuler_hors_ligne(30.0)
	verifier_egal(mineur.niveau, 2, "le mineur a changé de niveau")
	verifier_egal(p.oeuf.get("avancement"), suite.oeuf.get("avancement"), "même heure de paiement")
	verifier_egal(p.ressources.minerai, suite.ressources.minerai, "le nouveau rendement vaut dès le niveau gagné")


func test_oeuf_termine_par_un_clic_avant_la_fermeture() -> void:
	var p := _partie_riche()
	p.oeuf = {"espece": "capioche", "avancement": 10799.0, "duree": 10800.0}
	verifier(p.rechauffer_oeuf(), "le dernier clic a suffi")
	var bilan := p.simuler_hors_ligne(30.0)
	verifier_egal(bilan.naissances, 1, "une seule naissance")
	verifier_egal(p.oeuf.get("avancement"), 30.0, "tout le temps revient à l'œuf suivant")


func test_eclosion_acceleree_en_cours_de_seconde() -> void:
	var p := _partie_riche()
	p.oeuf = {"espece": "capioche", "avancement": 10799.0, "duree": 10800.0}
	p.avancer(1.0, true)
	verifier_egal(p.creatures.size(), 4, "une seule naissance")
	verifier_egal(p.oeuf.get("avancement"), p.reglages.couveuse.acceleration_jeu_ouvert - 1.0,
		"le temps après l'éclosion revient à l'œuf suivant")
	verifier_egal(p.ressources.recolte, 100.0 - p.reglages.couveuse.cout.recolte, "nouvel œuf payé une fois")


func test_le_paiement_libere_de_la_place_dans_un_stock_plein() -> void:
	for attente: float in [0.0, 45.0]:
		var p := _partie_riche()
		verifier(p.deplacer(1, "mine") and p.deplacer(2, "ferme"), "deux travailleurs en poste")
		var debit := p.production_par_seconde(p.trouver(1))
		p.ressources.minerai = p.reglages.plafond_stock
		p.ressources.recolte = p.reglages.couveuse.cout.recolte - p.production_par_seconde(p.trouver(2)) * attente
		p.simuler_hors_ligne(60.0)
		var attendu: float = p.reglages.plafond_stock - p.reglages.couveuse.cout.minerai + debit * (60.0 - attente)
		verifier_egal(p.ressources.minerai, Partie._quantite(attendu), "le mineur produit dès le paiement à %s s" % attente)
		verifier_egal(p.oeuf.get("avancement"), 60.0 - attente, "même instant de départ pour l'œuf")


func test_l_oeuf_consomme_les_ressources_puis_eclot_en_heures_reelles() -> void:
	var partie: Partie = _partie_riche()
	var cout: Dictionary = partie.reglages["couveuse"]["cout"]
	var duree: float = float(partie.reglages["couveuse"]["duree_heures"]) * 3600.0
	partie.creatures.clear()  # personne ne travaille : seules les dépenses comptent
	var naissances: Array[String] = []
	partie.creature_ajoutee.connect(func(_c: Dictionary, origine: String) -> void: naissances.append(origine))
	partie.avancer(1.0, false)
	verifier(not partie.oeuf.is_empty(), "un œuf est pondu tout seul")
	for nom: String in cout:
		verifier_egal(float(partie.ressources[nom]), 100.0 - float(cout[nom]), "coût payé en %s" % nom)
	partie.avancer(duree - 2.0, false)
	verifier(naissances.is_empty(), "pas encore éclos juste avant la durée (hors ligne : temps réel)")
	partie.avancer(2.0, false)
	verifier_egal(",".join(naissances), "eclosion","éclos après %d h réelles" % int(duree / 3600.0))
	verifier_egal(partie.creatures.size(), 1, "le nouveau-né rejoint l'équipe")
	verifier_egal(int(partie.creatures[0]["niveau"]), 1, "il naît niveau 1")
	verifier_egal(int(partie.creatures[0]["variante"]), 0, "une naissance normale n'est pas rare")


func test_une_seule_demande_possible_pendant_la_naissance_meme_apres_un_clic() -> void:
	for clic: bool in [true, false]:
		var p := _partie_riche()
		var demandes: Array[int] = []
		var observer := func(mon: Dictionary, _origine: String) -> void:
			if p.prendre_eclosion(mon.uid):
				demandes.append(mon.uid)
			verifier(not p.prendre_eclosion(mon.uid), "impossible de consommer deux fois la naissance")
		p.creature_ajoutee.connect(observer)
		p.oeuf = {"espece": "capioche", "avancement": 10799.0, "duree": 10800.0}
		if clic:
			verifier(p.rechauffer_oeuf(), "œuf terminé par le clic")
		var uid := p.prochain_uid
		p.avancer(1.0, true)
		p.ajouter_creature("capioche", 1, 0, "eclosion")
		verifier_egal(demandes, [uid], "seule la couveuse, jamais l'origine déclarée par un ajout")
		verifier(not p.prendre_eclosion(uid), "aucune file à rejouer")
		p.creature_ajoutee.disconnect(observer)


func test_jeu_ouvert_l_oeuf_eclot_plus_vite_sans_tirage_local() -> void:
	var partie: Partie = _partie_riche()
	var duree: float = float(partie.reglages["couveuse"]["duree_heures"]) * 3600.0
	var acceleration: float = float(partie.reglages["couveuse"]["acceleration_jeu_ouvert"])
	verifier(acceleration > 1.0, "le jeu ouvert accélère la couveuse")
	partie.prochain_sauvage = 1.0e9
	# Les captures de boss agrandissent aussi l'équipe pendant cette heure.
	var origines: Array[String] = []
	partie.creature_ajoutee.connect(func(_c: Dictionary, origine: String) -> void: origines.append(origine))
	var avant: int = partie.creatures.size()
	partie.avancer(1.0, true)
	partie.avancer(duree / acceleration - 2.0, true)
	verifier_egal(origines.count("eclosion"), 0, "pas encore éclos")
	verifier_egal(partie.creatures.size(), avant + origines.count("boss"), "seuls les boss sont arrivés")
	var avant_eclosion := partie.aventure.id_rencontre
	partie.avancer(2.0, true)
	verifier_egal(origines.count("eclosion"), 1, "éclos en %d min de jeu ouvert" % int(duree / acceleration / 60.0))
	verifier_egal(partie.creatures.size(), avant + origines.count("boss") + 1, "le nouveau-né rejoint l'équipe")
	verifier_egal(partie.creatures.back().variante, 0, "bébé commun")
	verifier(not partie.steam.liee(partie.creatures.back().uid), "aucune instance Steam à l'éclosion")
	verifier(partie.aventure.dernier_gain.get("id_rencontre", 0) <= avant_eclosion, "pas de victoire créée")


func test_ancienne_rare_locale_conserve_son_travail_sans_objet_steam() -> void:
	var partie: Partie = Partie.new()
	DepartTrio.nouvelle(partie)
	# Équipe pleine à la mine : 3 créatures de niveau 5, la rare de niveau 1 passe quand même devant.
	for i: int in 3:
		partie.ajouter_creature("escarwagon", 5, 0, "capture")
	var rare: Dictionary = partie.ajouter_rare("capioche", 2)
	verifier(not partie.steam.confirmee(rare.uid), "une locale reste non échangeable")
	verifier_egal(int(rare["variante"]), 2, "variante reçue gardée")
	verifier_egal(str(rare["poste"]), "mine", "la rare travaille (elle est montrée sur la bande)")
	verifier(partie.ajouter_rare("espece_qui_n_existe_pas", 1).is_empty(), "espèce inconnue ignorée")
	verifier_egal(int(partie.ajouter_rare("capioche", 9)["variante"]), 3, "variante bornée à 1..3")
