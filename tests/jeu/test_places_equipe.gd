## Un seul Mon au départ ; les places 2 et 3 de l'équipe d'aventure s'achètent dans l'arbre du village (Renfort),
## comme dans Task Bar Hero (AGENTS.md, décision du 2026-12-25).
extends "res://tests/cas_de_test.gd"

const Partie := preload("res://scripts/jeu/partie.gd")
const Village := preload("res://scripts/jeu/village.gd")
const CHEMIN := "user://tests/places_equipe.json"
const MAINTENANT := 1_800_000_000.0


func _neuve() -> Partie:
	var p := Partie.new()
	p.hasard.seed = 2989
	p.hasard_butin.seed = 2989
	p.nouvelle()
	return p


## De quoi tout payer, sans toucher aux règles d'achat.
func _garnir(p: Partie) -> void:
	for nom: String in ["minerai", "recolte", "outils", "plats"]:
		p.ressources[nom] = 5000.0


func test_depart_avec_un_seul_mon_et_une_place() -> void:
	var p := _neuve()
	verifier_egal(p.creatures.size(), 1, "un seul Mon au départ")
	verifier_egal(p.creatures[0].espece, "bouloche", "le Mon de départ")
	verifier_egal(p.trouver(1).priorite, "combat", "seul, il se bat")
	verifier_egal(p.places_equipe(), 1, "une seule place")
	verifier_egal(p.aventuriers, [1] as Array[int], "il part à l'aventure")
	var second := p.ajouter_creature("patatou", 1, 0, "capture")
	verifier_egal(p.aventuriers, [1] as Array[int], "une capture travaille au village")
	verifier(second.poste != "", "au travail dès son arrivée")
	verifier_egal(p.prevoir(second.uid, Village.AVENTURE).refus, "trio", "pas de deuxième place sans Renfort")
	verifier(not p.deplacer(second.uid, Village.AVENTURE), "ajout refusé")
	verifier(not p.choisir_aventuriers([1, second.uid]), "équipe de deux refusée")
	verifier(p.deplacer(second.uid, Village.AVENTURE, 1), "un échange reste possible")
	verifier_egal(p.aventuriers, [second.uid] as Array[int], "échange fait")
	p.automatique()
	verifier_egal(p.aventuriers.size(), 1, "Tout auto ne dépasse pas la place ouverte")


func test_renfort_ouvre_et_remplit_les_places() -> void:
	var p := _neuve()
	var ferme := p.ajouter_creature("patatou", 1, 0, "capture")
	var mine := p.ajouter_creature("capioche", 1, 0, "capture")
	var choisi := p.ajouter_creature("bricolin", 1, 0, "capture")
	verifier(p.deplacer(ferme.uid, "ferme"), "un Mon placé à la main")
	var offre := p.consulter_talent_village("renfort")
	verifier_egal([offre.rang, offre.maximum, offre.parent, offre.refus], [0, 2, "", "ressources"],
		"Renfort part du centre, payé sur le stock")
	verifier(not p.acheter_talent_village("renfort"), "pas d'achat sans stock")
	_garnir(p)
	var avant := p.ressources.duplicate()
	offre = p.consulter_talent_village("renfort")
	verifier_egal(offre.refus, "", "Renfort ouvert sans autre talent")
	verifier(p.acheter_talent_village("renfort"), "2e place")
	for nom: String in offre.prix:
		verifier_egal(p.ressources[nom], avant[nom] - offre.prix[nom], "prix payé " + nom)
	verifier_egal(p.places_equipe(), 2, "deux places")
	verifier_egal(p.aventuriers, [1, mine.uid] as Array[int], "le premier Mon libre la remplit, sans clic")
	verifier_egal(p.trouver(ferme.uid).poste, "ferme", "le choix du joueur reste à son poste")
	verifier(p.acheter_talent_village("renfort"), "3e place")
	verifier_egal(p.places_equipe(), 3, "trois places")
	verifier_egal(p.aventuriers, [1, mine.uid, choisi.uid] as Array[int], "troisième place remplie")
	verifier_egal(p.consulter_talent_village("renfort").refus, "maximum", "pas de 4e place")
	verifier(p.prevoir(ferme.uid, Village.AVENTURE).refus == "trio", "équipe pleine")


func test_place_achetee_sans_mon_libre_reste_ouverte() -> void:
	var p := _neuve()
	_garnir(p)
	verifier(p.acheter_talent_village("renfort"), "achat")
	verifier_egal(p.aventuriers, [1] as Array[int], "aucun autre Mon : place libre")
	var nouveau := p.ajouter_creature("patatou", 1, 0, "capture")
	verifier(p.deplacer(nouveau.uid, Village.AVENTURE), "la place libre accueille un Mon")
	verifier_egal(p.aventuriers, [1, nouveau.uid] as Array[int], "deux aventuriers")


func test_prix_tot_puis_grand_objectif() -> void:
	var p := _neuve()
	var catalogue := p.catalogue_talents_village()
	var prix: Array = catalogue.renfort.prix
	var total := func(cout: Dictionary) -> float:
		var somme := 0.0
		for nom: String in cout:
			somme += cout[nom]
		return somme
	verifier(total.call(prix[0]) < total.call(catalogue.production.prix[1]), "la 2e place coûte moins que Coup de patte rang 2")
	verifier(total.call(prix[1]) > total.call(catalogue.mine_atelier.prix[2]), "la 3e place coûte plus que tout autre rang")


func test_sauvegarde_et_anciennes_parties() -> void:
	effacer_partie_de_test()
	var p := _neuve()
	var mine := p.ajouter_creature("capioche", 1, 0, "capture")
	_garnir(p)
	verifier(p.acheter_talent_village("renfort"), "achat")
	verifier(p.sauvegarder(CHEMIN, MAINTENANT), "sauvegarde")
	var relue := Partie.new()
	verifier(not relue.charger(CHEMIN, MAINTENANT).is_empty(), "relecture")
	verifier_egal([relue.places_equipe(), relue.aventuriers], [2, [1, mine.uid] as Array[int]], "places et équipe relues")
	# Une équipe plus grande que ses places, écrite à la main, revient à la place ouverte.
	var trichee := _neuve().vers_dict()
	trichee.creatures.append({"uid": 2, "espece": "patatou", "niveau": 1})
	trichee.prochain_uid = 3
	trichee.aventuriers = [1, 2]
	var lue := Partie.new()
	lue.depuis_dict(JSON.parse_string(JSON.stringify(trichee)))
	verifier_egal(lue.aventuriers, [1] as Array[int], "une seule place sans Renfort")
	# Une partie d'avant cette règle garde son équipe de trois, Renfort au maximum.
	var ancienne := {"version": 2, "prochain_uid": 4, "aventuriers": [1, 2, 3], "creatures": [
		{"uid": 1, "espece": "bouloche", "niveau": 3}, {"uid": 2, "espece": "patatou", "niveau": 3},
		{"uid": 3, "espece": "bricolin", "niveau": 3}]}
	var vieille := Partie.new()
	vieille.depuis_dict(ancienne)
	verifier_egal([vieille.places_equipe(), vieille.aventuriers], [3, [1, 2, 3] as Array[int]], "trio conservé")
	verifier_egal(vieille.consulter_talent_village("renfort").refus, "maximum", "Renfort déjà acquis")
	verifier_egal(vieille.vers_dict().talents_village, {"renfort": 2}, "aucun autre talent offert")
	var reprise := Partie.new()
	reprise.depuis_dict(JSON.parse_string(JSON.stringify(vieille.vers_dict())))
	verifier_egal(reprise.places_equipe(), 3, "trois places après une nouvelle sauvegarde")


func test_la_demo_montre_l_equipe_complete() -> void:
	var p := Partie.new()
	p.demonstration = true
	p.nouvelle()
	verifier_egal(p.places_equipe(), 3, "trois places en démo")


## Sans un clic, le Mon seul avance : premier boss, onglet Village (où est Renfort), puis les boss suivants.
func test_le_mon_seul_progresse_sans_clic() -> void:
	var p := Partie.new()
	p.hasard.seed = 13
	p.hasard_butin.seed = 13
	p.nouvelle()
	p.onglets.debuter()
	p.sauvage_apparue.connect(p.tenter_capture)
	var premier := jusqu_au_boss(p, 1)
	verifier(premier <= 5 * 60, "premier boss en moins de 5 min (%d s)" % premier)
	p.avancer(1.0, true)
	verifier("village" not in p.onglets.fermes, "le Village et son arbre s'ouvrent au premier boss")
	var dix := premier + jusqu_au_boss(p, 10)
	verifier(dix <= 90 * 60, "dix boss en moins de 1 h 30 (%d s)" % dix)
	verifier_egal(p.aventuriers.size(), 1, "toujours une seule place sans achat")


## Fin du carnet : le défi de récolte se joue seul pour l'équipe formée par le jeu, places de Renfort comprises.
func test_l_equipe_completee_par_renfort_garde_le_defi_de_recolte() -> void:
	var p := _neuve()
	var a := p.aventure
	# Tous les boss pris et le chrono de la première carte acquis : reste son défi de récolte.
	for niveau: Dictionary in a.niveaux:
		a.boss_vaincus[niveau.boss] = 1
	a.carnet._records[a.niveaux[0].boss] = {"secondes": 1, "recolte": 0}
	verifier_egal(a.carnet.carte(1).objectif, Partie.Aventure.RECOLTE, "une carte à défi de récolte")
	a.niveau = 1
	verifier_egal(p._priorites_du_tour(), {1: "recolte"}, "le Mon seul joue le défi")
	var premier := p.ajouter_creature("capioche", 1, 0, "capture")
	var autre := p.ajouter_creature("patatou", 1, 0, "capture")
	_garnir(p)
	verifier(p.acheter_talent_village("renfort"), "2e place")
	verifier_egal(p._priorites_du_tour(), {1: "recolte", premier.uid: "recolte"}, "l'équipe complétée par Renfort aussi")
	verifier(p.deplacer(autre.uid, Village.AVENTURE, premier.uid), "le joueur choisit un autre Mon")
	verifier_egal(p._priorites_du_tour(), {}, "son choix est respecté")
