## Progression hors ligne (scripts/jeu/partie.gd, simuler_hors_ligne) : plafonnée à 8 h, sans rare ni sauvage.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const HUIT_HEURES := 8.0 * 3600.0


func _partie(graine: int) -> Partie:
	var partie: Partie = Partie.new()
	partie.hasard.seed = graine
	partie.hasard_butin.seed = graine
	DepartTrio.nouvelle(partie)
	return partie


func test_huit_heures_hors_ligne_l_equipe_produit_et_un_oeuf_eclot() -> void:
	var partie: Partie = _partie(1)
	var rencontre := partie.aventure.vers_dict()
	var rares: Array[int] = [0]
	partie.victoire_boss.connect(func(_e: String, _id: int, _c: Dictionary) -> void: rares[0] += 1)
	var bilan: Dictionary = partie.simuler_hors_ligne(HUIT_HEURES)
	verifier_egal(float(bilan["secondes"]), HUIT_HEURES, "8 h comptées")
	for ressource: String in ["minerai", "recolte", "outils"]:
		verifier(float(bilan["gains"][ressource]) > 100.0, "%s produit en 8 h (%.0f)" % [ressource, float(bilan["gains"][ressource])])
	verifier(int(bilan["naissances"]) >= 1, "au moins un œuf éclos en 8 h (%d)" % int(bilan["naissances"]))
	verifier_egal(partie.creatures.size(), 3 + int(bilan["naissances"]), "les nouveau-nés rejoignent l'équipe")
	verifier(int(partie.creatures[0]["niveau"]) > 1 or float(partie.creatures[0]["xp"]) > 0.0, "le travail fait gagner de l'XP")
	verifier_egal(rares[0], 0, "aucun tirage de rare hors ligne")
	verifier_egal([partie.aventuriers, partie.aventure.vers_dict()], [[1, 2, 3], rencontre], "retour au même combat")
	for uid: int in partie.aventuriers:
		verifier_egal(partie.trouver(uid).poste, "", "repos du poste à la reprise")


func test_au_dela_de_huit_heures_rien_de_plus() -> void:
	var huit: Partie = _partie(7)
	var trente: Partie = _partie(7)
	huit.simuler_hors_ligne(HUIT_HEURES)
	var bilan: Dictionary = trente.simuler_hors_ligne(30.0 * 3600.0)
	verifier_egal(float(bilan["secondes"]), HUIT_HEURES, "30 h d'absence comptent pour 8 h")
	verifier_egal(trente.vers_dict(), huit.vers_dict(), "même partie après 8 h ou 30 h d'absence")


func test_ni_sauvage_ni_rare_hors_ligne() -> void:
	var partie: Partie = _partie(3)
	partie.prochain_sauvage = 1.0
	var sauvages: Array[int] = [0]
	partie.sauvage_apparue.connect(func(_s: Dictionary) -> void: sauvages[0] += 1)
	var rares: Array[int] = [0]
	var naissances: Array[int] = []
	partie.creature_ajoutee.connect(func(mon: Dictionary, _origine: String) -> void: naissances.append(mon.uid))
	partie.victoire_boss.connect(func(_e: String, _id: int, _c: Dictionary) -> void: rares[0] += 1)
	partie.ressources = {"minerai": 1000.0, "recolte": 1000.0, "outils": 1000.0, "plats": 0.0}
	partie.simuler_hors_ligne(HUIT_HEURES)
	verifier_egal(sauvages[0], 0, "aucune sauvage ne passe jeu fermé")
	verifier_egal(rares[0], 0, "aucune rare jeu fermé, même avec des éclosions")
	verifier(not naissances.is_empty() and partie.creatures.size() == 3 + naissances.size(), "les œufs éclosent hors ligne")
	for uid: int in naissances:
		verifier(not partie.prendre_eclosion(uid) and partie.trouver(uid).variante == 0, "rien à rattraper")


func test_une_horloge_qui_recule_ne_fait_rien_gagner() -> void:
	var partie: Partie = _partie(5)
	var avant: Dictionary = partie.vers_dict()
	var bilan: Dictionary = partie.simuler_hors_ligne(-3600.0)
	verifier_egal(float(bilan["secondes"]), 0.0, "durée négative ramenée à 0")
	verifier_egal(partie.vers_dict(), avant, "partie inchangée")


func test_nurserie_plafonnee_et_reprise_des_postes_a_la_seconde_de_naissance() -> void:
	var p := _partie(2)
	verifier(p.choisir_aventuriers([3]), "les parents sont au village")
	p.ajouter_creature("baobo", 1, 0, "capture")
	p.ressources.plats = 5.0
	p.reglages.nurserie.duree_secondes = int(HUIT_HEURES) + 7
	var appels: Array[int] = []
	p.victoire_boss.connect(func(_e: String, id: int, _c: Dictionary) -> void: appels.append(id))
	verifier(p.reproduire(1, 2), "incubation payée")
	var bilan := p.simuler_hors_ligne(86400)
	verifier_egal(bilan.secondes, HUIT_HEURES, "plafond partagé")
	verifier_egal(p.reproduction.oeuf.restant, 7.0, "la nurserie ne dépasse pas huit heures")
	verifier_egal([p.trouver(1).xp, p.trouver(2).xp], [0.0, 0.0], "aucune XP pendant l'absence")
	var reprise := p.simuler_hors_ligne(10)
	verifier_egal(reprise.naissances, 1, "une naissance dans le bilan")
	verifier(p.reproduction.oeuf.is_empty() and appels.is_empty(), "fin sans tirage")
	for uid: int in [1, 2]:
		verifier(is_equal_approx(p.trouver(uid).xp, 3.0 * p.reglages.travail.xp_par_heure / 3600.0),
			"seules les trois secondes après naissance sont travaillées")
