## Couveuse (scripts/jeu/partie.gd) : elle consomme des ressources, l'œuf éclot en heures réelles, plus vite jeu
## ouvert ; même accélérée une naissance reste commune.
extends "res://tests/cas_de_test.gd"

const Partie := preload("res://scripts/jeu/partie.gd")


func _partie_riche() -> Partie:
	var partie: Partie = Partie.new()
	partie.hasard.seed = 11
	partie.nouvelle()
	partie.ressources = {"minerai": 100.0, "recolte": 100.0, "outils": 100.0, "plats": 0.0}
	return partie


func test_sans_ressources_la_couveuse_attend() -> void:
	var partie: Partie = Partie.new()
	partie.nouvelle()
	partie.ressources = {"minerai": 0.0, "recolte": 0.0, "outils": 0.0, "plats": 0.0}
	partie.creatures.clear()
	partie.avancer(60.0, true)
	verifier(partie.oeuf.is_empty(), "pas d'œuf sans ressources")
	verifier_egal(partie.avancement_oeuf(), -1.0, "couveuse vide")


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


func test_jeu_ouvert_l_oeuf_eclot_plus_vite_sans_tirage() -> void:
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
	partie.nouvelle()
	# Équipe pleine à la mine : 3 créatures de niveau 5, la rare de niveau 1 passe quand même devant.
	for i: int in 3:
		partie.ajouter_creature("escarwagon", 5, 0, "capture")
	var rare: Dictionary = partie.ajouter_rare("capioche", 2)
	verifier(not partie.steam.confirmee(rare.uid), "une locale reste non échangeable")
	verifier_egal(int(rare["variante"]), 2, "variante reçue gardée")
	verifier_egal(str(rare["poste"]), "mine", "la rare travaille (elle est montrée sur la bande)")
	verifier(partie.ajouter_rare("espece_qui_n_existe_pas", 1).is_empty(), "espèce inconnue ignorée")
	verifier_egal(int(partie.ajouter_rare("capioche", 9)["variante"]), 3, "variante bornée à 1..3")
