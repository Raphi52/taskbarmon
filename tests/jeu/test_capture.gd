## Sauvages : première visite à 90 s de jeu ouvert, puis toutes les 20 à 40 min.
## L'équipe tente la capture seule avec une chance qui suit sa force, sans objet lancé.
extends "res://tests/cas_de_test.gd"

const Partie := preload("res://scripts/jeu/partie.gd")


func test_premiere_sauvage_a_90_secondes_de_jeu_ouvert_meme_apres_reprise() -> void:
	var partie := Partie.new()
	partie.nouvelle()
	var vues: Array[Dictionary] = []
	partie.sauvage_apparue.connect(func(s: Dictionary) -> void: vues.append(s))
	partie.avancer(45.0, true)
	partie.depuis_dict(partie.vers_dict())
	partie.avancer(3600.0, false)
	partie.avancer(44.0, true)
	verifier(vues.is_empty(), "aucune visite à 89 secondes de jeu ouvert")
	partie.avancer(1.0, true)
	verifier_egal(vues.size(), 1, "une seule sauvage à 90 secondes")
	var suite := partie.prochain_sauvage
	verifier(suite >= 1200.0 and suite <= 2400.0, "la suivante attend 20 à 40 minutes")
	partie.depuis_dict(partie.vers_dict())
	verifier_egal(partie.prochain_sauvage, suite, "recharger ne redonne pas la visite de départ")


func test_une_sauvage_toutes_les_20_a_40_minutes_de_jeu_ouvert() -> void:
	var partie: Partie = Partie.new()
	partie.hasard.seed = 2
	partie.nouvelle()
	var regles: Dictionary = partie.reglages["sauvages"]
	verifier_egal([float(regles["intervalle_min_minutes"]), float(regles["intervalle_max_minutes"])], [20.0, 40.0], "réglage par défaut")
	for i: int in 200:
		partie.programmer_sauvage()
		verifier(partie.prochain_sauvage >= 20.0 * 60.0 and partie.prochain_sauvage <= 40.0 * 60.0,
			"intervalle %.0f s dans 20-40 min" % partie.prochain_sauvage)
	var vues: Array[Dictionary] = []
	partie.sauvage_apparue.connect(func(s: Dictionary) -> void: vues.append(s))
	partie.prochain_sauvage = 20.0 * 60.0
	var temps: float = 0.0
	var premiere: float = -1.0
	while temps < 4.0 * 3600.0:
		partie.avancer(10.0, true)
		temps += 10.0
		if premiere < 0.0 and not vues.is_empty():
			premiere = temps
	verifier_egal(premiere, 20.0 * 60.0, "la première passe à l'heure prévue")
	verifier(vues.size() >= 6 and vues.size() <= 12, "4 h de jeu ouvert : %d sauvages (6 à 12 attendues)" % vues.size())
	for sauvage: Dictionary in vues:
		verifier(partie.especes.has(str(sauvage["espece"])), "espèce de especes.json : %s" % sauvage["espece"])
		verifier(int(sauvage["niveau"]) >= 1, "niveau au moins 1")


func test_la_chance_suit_la_force_de_l_equipe_et_reste_bornee() -> void:
	var partie: Partie = Partie.new()
	partie.nouvelle()
	var regles: Dictionary = partie.reglages["capture"]
	var faible: float = partie.chance_capture(5)
	for creature: Dictionary in partie.creatures:
		creature["niveau"] = 8
	var forte: float = partie.chance_capture(5)
	verifier(forte > faible, "équipe plus forte, chance plus grande (%.2f > %.2f)" % [forte, faible])
	verifier(partie.chance_capture(1) > partie.chance_capture(20), "sauvage plus forte, chance plus petite")
	for creature: Dictionary in partie.creatures:
		creature["niveau"] = 30
	verifier_egal(partie.chance_capture(1), float(regles["chance_max"]), "jamais sûre : plafond")
	partie.creatures.clear()
	verifier_egal(partie.chance_capture(30), float(regles["chance_min"]), "jamais impossible : plancher")


func test_l_equipe_attrape_seule_et_la_sauvage_la_rejoint() -> void:
	var partie: Partie = Partie.new()
	partie.nouvelle()
	partie.reglages["capture"]["chance_min"] = 1.0
	var issues: Array[bool] = []
	partie.sauvage_resolue.connect(func(_s: Dictionary, capturee: bool) -> void: issues.append(capturee))
	var origines: Array[String] = []
	partie.creature_ajoutee.connect(func(_c: Dictionary, origine: String) -> void: origines.append(origine))
	verifier(partie.tenter_capture({"espece": "ornisoc", "niveau": 4}), "attrapée")
	var nouvelle: Dictionary = partie.creatures[-1]
	verifier_egal([nouvelle["espece"], int(nouvelle["niveau"]), int(nouvelle["variante"])], ["ornisoc", 4, 0],
		"elle rejoint l'équipe à son niveau, jamais rare")
	verifier_egal(",".join(origines), "capture", "origine de l'arrivée")
	verifier_egal(issues.size(), 1, "issue annoncée une fois")
	verifier(issues.size() == 1 and issues[0], "issue : attrapée")


func test_une_sauvage_ratee_repart() -> void:
	var partie: Partie = Partie.new()
	partie.nouvelle()
	partie.reglages["capture"]["chance_max"] = 0.0
	partie.reglages["capture"]["chance_min"] = 0.0
	verifier(not partie.tenter_capture({"espece": "ornisoc", "niveau": 4}), "ratée")
	verifier_egal(partie.creatures.size(), 3, "l'équipe ne change pas")


func test_sur_beaucoup_de_tentatives_le_taux_suit_la_chance() -> void:
	var partie: Partie = Partie.new()
	partie.hasard.seed = 99
	partie.nouvelle()
	var chance: float = partie.chance_capture(3)
	var reussites: int = 0
	for i: int in 2000:
		if partie.tenter_capture({"espece": "baobo", "niveau": 3}):
			reussites += 1
			partie.creatures.pop_back()
			partie.affecter()
	var taux: float = reussites / 2000.0
	verifier(absf(taux - chance) < 0.04, "taux mesuré %.3f pour une chance de %.3f" % [taux, chance])
