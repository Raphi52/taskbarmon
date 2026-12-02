## Progression hors ligne (scripts/jeu/partie.gd, simuler_hors_ligne) : plafonnée à 8 h, sans rare ni sauvage.
extends "res://tests/cas_de_test.gd"

const Partie := preload("res://scripts/jeu/partie.gd")
const HUIT_HEURES := 8.0 * 3600.0


func _partie(graine: int) -> Partie:
	var partie: Partie = Partie.new()
	partie.hasard.seed = graine
	partie.nouvelle()
	return partie


func test_huit_heures_hors_ligne_l_equipe_produit_et_un_oeuf_eclot() -> void:
	var partie: Partie = _partie(1)
	var rares: Array[int] = [0]
	partie.demandeur_rare = func() -> void: rares[0] += 1
	var bilan: Dictionary = partie.simuler_hors_ligne(HUIT_HEURES)
	verifier_egal(float(bilan["secondes"]), HUIT_HEURES, "8 h comptées")
	for ressource: String in ["minerai", "recolte", "outils"]:
		verifier(float(bilan["gains"][ressource]) > 100.0, "%s produit en 8 h (%.0f)" % [ressource, float(bilan["gains"][ressource])])
	verifier(int(bilan["naissances"]) >= 1, "au moins un œuf éclos en 8 h (%d)" % int(bilan["naissances"]))
	verifier_egal(partie.creatures.size(), 3 + int(bilan["naissances"]), "les nouveau-nés rejoignent l'équipe")
	verifier(int(partie.creatures[0]["niveau"]) > 1 or float(partie.creatures[0]["xp"]) > 0.0, "le travail fait gagner de l'XP")
	verifier_egal(rares[0], 0, "aucun tirage de rare hors ligne")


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
	partie.demandeur_rare = func() -> void: rares[0] += 1
	partie.ressources = {"minerai": 1000.0, "recolte": 1000.0, "outils": 1000.0, "plats": 0.0}
	partie.simuler_hors_ligne(HUIT_HEURES)
	verifier_egal(sauvages[0], 0, "aucune sauvage ne passe jeu fermé")
	verifier_egal(rares[0], 0, "aucune rare jeu fermé, même avec des éclosions")
	verifier(partie.creatures.size() > 3, "les œufs éclosent quand même hors ligne")


func test_une_horloge_qui_recule_ne_fait_rien_gagner() -> void:
	var partie: Partie = _partie(5)
	var avant: Dictionary = partie.vers_dict()
	var bilan: Dictionary = partie.simuler_hors_ligne(-3600.0)
	verifier_egal(float(bilan["secondes"]), 0.0, "durée négative ramenée à 0")
	verifier_egal(partie.vers_dict(), avant, "partie inchangée")
