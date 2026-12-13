## Duel automatique (scripts/croisement/duel.gd) : déterministe, symétrique, la force vient du niveau et du stade,
## jamais de la variante ; petite récompense selon l'issue.
extends "res://tests/cas_de_test.gd"

const Duel := preload("res://scripts/croisement/duel.gd")

const EVOLUTION := 10


func _regles() -> Dictionary:
	return (JSON.parse_string(FileAccess.get_file_as_string("res://donnees/croisement.json")) as Dictionary)["duel"]


func _equipe(niveaux: Array, variante: int = 0) -> Array[Dictionary]:
	var equipe: Array[Dictionary] = []
	for niveau: int in niveaux:
		equipe.append({"espece": "bouloche", "variante": variante, "niveau": niveau})
	return equipe


func test_meme_entree_meme_resultat() -> void:
	var joueur: Array[Dictionary] = _equipe([9, 5, 4, 3, 1])
	var fantome: Array[Dictionary] = _equipe([7, 6, 6, 2])
	var premier: Dictionary = Duel.jouer(joueur, fantome, _regles(), EVOLUTION)
	verifier(not (premier["manches"] as Array).is_empty(), "des manches jouées")
	for i: int in 20:
		verifier_egal(Duel.jouer(joueur, fantome, _regles(), EVOLUTION), premier, "essai %d : même résultat" % i)
	verifier_egal(joueur, _equipe([9, 5, 4, 3, 1]), "les équipes reçues ne sont pas modifiées")


func test_le_duel_est_symetrique() -> void:
	var a: Array[Dictionary] = _equipe([8, 3])
	var b: Array[Dictionary] = _equipe([6, 6, 1])
	var ab: Dictionary = Duel.jouer(a, b, _regles(), EVOLUTION)
	var ba: Dictionary = Duel.jouer(b, a, _regles(), EVOLUTION)
	var inverse := {Duel.VAINQUEUR_JOUEUR: Duel.VAINQUEUR_FANTOME, Duel.VAINQUEUR_FANTOME: Duel.VAINQUEUR_JOUEUR,
		Duel.EGALITE: Duel.EGALITE}
	verifier_egal(ba["vainqueur"], inverse[ab["vainqueur"]], "équipes échangées : issue inversée")
	verifier_egal((ba["manches"] as Array).size(), (ab["manches"] as Array).size(), "même nombre de manches")
	verifier_egal([ab["restants_joueur"], ab["restants_fantome"]], [ba["restants_fantome"], ba["restants_joueur"]], "mêmes survivants")


func test_des_equipes_identiques_font_egalite() -> void:
	var r: Dictionary = Duel.jouer(_equipe([5, 3]), _equipe([5, 3]), _regles(), EVOLUTION)
	verifier_egal(r["vainqueur"], Duel.EGALITE, "coups simultanés : personne ne frappe d'abord")
	verifier_egal([r["restants_joueur"], r["restants_fantome"]], [0, 0], "tout le monde tombe")


func test_la_plus_forte_gagne_et_les_points_de_vie_baissent() -> void:
	var r: Dictionary = Duel.jouer(_equipe([12, 8]), _equipe([4, 3, 2]), _regles(), EVOLUTION)
	verifier_egal(r["vainqueur"], Duel.VAINQUEUR_JOUEUR, "la plus forte gagne")
	verifier(int(r["restants_joueur"]) > 0 and int(r["restants_fantome"]) == 0, "le fantôme n'a plus personne")
	var precedent: int = int(r["pv_max_fantome"])
	for manche: Dictionary in r["manches"]:
		verifier(int(manche["pv_fantome"]) < precedent, "chaque manche coûte des points de vie")
		precedent = int(manche["pv_fantome"])
	verifier_egal(precedent, 0, "le fantôme finit à 0")
	verifier_egal(Duel.jouer(_equipe([4, 3, 2]), _equipe([12, 8]), _regles(), EVOLUTION)["vainqueur"], Duel.VAINQUEUR_FANTOME,
		"et perd quand elle est en face")


func test_une_rare_n_est_pas_plus_forte() -> void:
	var commune: Dictionary = Duel.jouer(_equipe([6, 4], 0), _equipe([5, 5]), _regles(), EVOLUTION)
	var rare: Dictionary = Duel.jouer(_equipe([6, 4], 3), _equipe([5, 5]), _regles(), EVOLUTION)
	verifier_egal(rare, commune, "rien de ce qui se vend ne rend plus fort (AGENTS.md, Modèle)")


func test_le_stade_2_rend_plus_fort() -> void:
	var regles: Dictionary = _regles()
	var stade1: Dictionary = Duel.combattant({"niveau": EVOLUTION - 1}, regles, EVOLUTION)
	var stade2: Dictionary = Duel.combattant({"niveau": EVOLUTION}, regles, EVOLUTION)
	verifier_egal(stade1, {"pv": 10 + 2 * 9, "attaque": 2 + 9}, "stade 1 : pv_base + 2 x niveau, attaque_base + niveau")
	verifier_egal(stade2, {"pv": roundi((10 + 2 * 10) * 1.5), "attaque": roundi((2 + 10) * 1.5)}, "stade 2 : x 1,5")


func test_les_creatures_se_battent_de_la_plus_forte_a_la_plus_faible() -> void:
	var r: Dictionary = Duel.jouer(_equipe([2, 9, 5]), _equipe([1]), _regles(), EVOLUTION)
	verifier_egal(int((r["manches"] as Array)[0]["joueur"]), 1, "le niveau 9 (indice 1 reçu) ouvre le duel")


func test_equipe_vide() -> void:
	verifier_egal(Duel.jouer(_equipe([3]), [], _regles(), EVOLUTION)["vainqueur"], Duel.VAINQUEUR_JOUEUR, "personne en face")
	verifier_egal(Duel.jouer([], [], _regles(), EVOLUTION)["vainqueur"], Duel.EGALITE, "personne des deux côtés")


func test_petite_recompense_selon_l_issue() -> void:
	var recompenses: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://donnees/croisement.json")) as Dictionary)["recompenses"]
	var victoire: Dictionary = Duel.recompense(Duel.VAINQUEUR_JOUEUR, recompenses)
	var egalite: Dictionary = Duel.recompense(Duel.EGALITE, recompenses)
	var defaite: Dictionary = Duel.recompense(Duel.VAINQUEUR_FANTOME, recompenses)
	verifier(not victoire.is_empty() and not egalite.is_empty() and not defaite.is_empty(), "toujours un petit quelque chose")
	var total := func(gains: Dictionary) -> float:
		var somme: float = 0.0
		for r: String in gains:
			somme += float(gains[r])
		return somme
	verifier(total.call(victoire) > total.call(egalite) and total.call(egalite) > total.call(defaite),
		"victoire > égalité > défaite")
	verifier(total.call(victoire) <= 30.0, "petite : moins qu'un œuf (couveuse : 80 ressources)")


func test_les_trente_types_de_shiny_font_egalite_sans_bonus_au_classement() -> void:
	var p := preload("res://scripts/jeu/partie.gd").new()
	var service := preload("res://scripts/en_ligne/service_en_ligne.gd")
	var total := 0
	for espece: String in p.especes:
		var metier: String = p.especes[espece].metier
		for variante: int in [1, 2, 3]:
			var valeurs := p.Caracteristiques.shiny(espece, variante, metier, p.reglages.rares.garanties)
			verifier(valeurs.combat >= 90 and valeurs[metier] >= 90, "deux garanties pour " + espece)
			var shiny := {"espece": espece, "niveau": 10, "stade": 2, "variante": variante, "boss": true,
				"potentiel": valeurs, "equipement": 3, "objet_steam": "123"}
			var ordinaire := {"espece": espece, "niveau": 10, "stade": 2, "variante": 0}
			var resultat := Duel.jouer([shiny], [ordinaire], _regles(), EVOLUTION)
			verifier_egal(resultat.vainqueur, Duel.EGALITE, "égalité avec une commune de même niveau")
			verifier_egal(service.score_equipe([shiny]), service.score_equipe([ordinaire]), "score identique")
			total += 1
	verifier_egal(total, 30, "les dix espèces et leurs trois variantes")
