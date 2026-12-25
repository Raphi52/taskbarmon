## Niveaux gagnés en travaillant et évolution au stade 2 (scripts/jeu/partie.gd) ; coups de pouce jamais obligatoires.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Partie := preload("res://scripts/jeu/partie.gd")


func test_le_travail_fait_monter_de_niveau() -> void:
	var partie: Partie = Partie.new()
	DepartTrio.nouvelle(partie)
	var montees: Array[int] = [0]
	partie.niveau_gagne.connect(func(_c: Dictionary) -> void: montees[0] += 1)
	partie.prochain_sauvage = 1.0e9
	partie.avancer(3600.0, true)
	verifier(montees[0] >= 3, "1 h de travail : chaque créature gagne un niveau (%d montées)" % montees[0])
	verifier(partie.xp_pour_niveau(5) > partie.xp_pour_niveau(4), "chaque niveau demande plus d'XP")


func test_au_niveau_d_evolution_la_creature_passe_au_stade_2() -> void:
	var partie: Partie = Partie.new()
	DepartTrio.nouvelle(partie)
	var evolution_a: int = int(partie.reglages["niveaux"]["niveau_evolution"])
	var evoluees: Array[String] = []
	verifier(partie.deplacer(1, "mine"), "le métier se mesure au poste")
	partie.evolution.connect(func(c: Dictionary) -> void: evoluees.append(str(c["espece"])))
	var creature: Dictionary = partie.creatures[0]
	creature["niveau"] = evolution_a - 1
	var production_avant: float = partie.production_par_seconde(creature)
	partie.gagner_xp(creature, partie.xp_pour_niveau(evolution_a - 1) - 0.5)
	verifier_egal(int(creature["stade"]), 1, "pas encore au niveau d'évolution")
	partie.gagner_xp(creature, 0.5)
	verifier_egal(int(creature["niveau"]), evolution_a, "niveau %d atteint" % evolution_a)
	verifier_egal(int(creature["stade"]), 2, "stade 2")
	verifier_egal(",".join(evoluees), str(creature["espece"]), "évolution annoncée une fois")
	verifier(partie.production_par_seconde(creature) > production_avant * 1.3, "le stade 2 produit plus")


func test_l_evolution_vient_toute_seule_en_travaillant() -> void:
	var partie: Partie = Partie.new()
	DepartTrio.nouvelle(partie)
	partie.prochain_sauvage = 1.0e9
	var evolution_a: int = int(partie.reglages["niveaux"]["niveau_evolution"])
	var heures: int = 0
	while int(partie.creatures[0]["stade"]) == 1 and heures < 200:
		partie.avancer(3600.0, false)
		heures += 1
	verifier_egal(int(partie.creatures[0]["stade"]), 2, "évoluée sans aucun clic")
	verifier(int(partie.creatures[0]["niveau"]) >= evolution_a, "au niveau d'évolution")
	verifier(heures >= 8 and heures <= 60, "en %d h de travail (rythme d'un jeu de fond : 8 à 60 h)" % heures)
	print("TRAVAIL par heures : évolution à la fin de l'heure ", heures)


func test_limite_du_travail_a_la_seconde() -> void:
	var partie := Partie.new()
	DepartTrio.nouvelle(partie)
	var mon := partie.trouver(1)
	var niveau := int(partie.reglages.niveaux.niveau_evolution)
	var xp := 0.0
	for rang: int in range(1, niveau):
		xp += partie.xp_pour_niveau(rang)
	# Les huit heures minimales doivent aussi tenir dans une seule absence plafonnée.
	var secondes := 8 * 3600
	partie.avancer(secondes - 1, false)
	verifier_egal([mon.niveau, mon.stade], [niveau - 1, 1], "aucune évolution anticipée")
	var avant := int(mon.stade)
	partie.avancer(1, false)
	verifier_egal([mon.niveau, mon.stade], [niveau, 2], "évolution sans clic dès que le travail a fourni l'XP")
	verifier_egal(mon.xp, 0.0, "aucun excédent au franchissement du seuil")
	print("TRAVAIL à %d s : stade %d, à %d s : stade %d pour %.3f XP" % [secondes - 1, avant, secondes, mon.stade, xp])


func test_travail_en_jeu_ouvert_pendant_les_niveaux_precedant_l_evolution() -> void:
	var partie := Partie.new()
	DepartTrio.nouvelle(partie)
	var mineurs: Array[Dictionary] = []
	for niveau: int in [5, 7, 9]:
		var mon := partie.ajouter_creature("bouloche", niveau, 0, "capture")
		verifier(partie.deplacer(mon.uid, "mine"), "mineur au poste pendant l'aventure")
		mineurs.append(mon)
	partie.avancer(3600, true)
	for i: int in mineurs.size():
		var mon := mineurs[i]
		var xp: float = mon.xp
		for rang: int in range([5, 7, 9][i], mon.niveau):
			xp += partie.xp_pour_niveau(rang)
		verifier_egal(xp, 30.0, "le ralentissement de l'absence ne touche pas les postes en jeu ouvert")


func test_niveau_max() -> void:
	var partie: Partie = Partie.new()
	DepartTrio.nouvelle(partie)
	var creature: Dictionary = partie.creatures[0]
	partie.gagner_xp(creature, 1.0e9)
	verifier_egal(int(creature["niveau"]), int(partie.reglages["niveaux"]["niveau_max"]), "plafonné au niveau max")
	verifier_egal(float(creature["xp"]), 0.0, "l'XP ne s'accumule plus au max")


func test_un_coup_de_pouce_aide_sans_etre_obligatoire() -> void:
	var partie: Partie = Partie.new()
	DepartTrio.nouvelle(partie)
	verifier(partie.deplacer(1, "mine"), "un mineur présent pour la récolte au clic")
	var creature: Dictionary = partie.creatures[0]
	var ressource: String = partie.ressource_du_poste(str(creature["poste"]))
	var avant: float = float(partie.ressources[ressource])
	var gain: Dictionary = partie.coup_de_pouce(int(creature["uid"]))
	verifier(float(gain["quantite"]) > 0.0 and float(partie.ressources[ressource]) > avant, "caresse : petite récolte")
	verifier(float(creature["xp"]) > 0.0, "caresse : un peu d'XP")
	verifier(partie.recolter_poste(str(creature["poste"])) > 0.0, "clic sur un poste : récolte")
	verifier(partie.coup_de_pouce(424242).is_empty(), "créature inconnue : rien")
	partie.ressources = {"minerai": 100.0, "recolte": 100.0, "outils": 100.0, "plats": 0.0}
	partie.avancer(1.0, false)
	var avance: float = partie.avancement_oeuf()
	verifier(partie.rechauffer_oeuf() and partie.avancement_oeuf() > avance, "clic sur la couveuse : l'œuf avance")
