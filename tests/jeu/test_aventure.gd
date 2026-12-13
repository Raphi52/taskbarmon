## Temps injecté, aucune fenêtre et aucun appel au service en ligne.
extends "res://tests/cas_de_test.gd"

const Partie := preload("res://scripts/jeu/partie.gd")


func _neuve() -> Partie:
	var p := Partie.new()
	p.hasard.seed = 43
	p.nouvelle()
	return p


func test_le_trio_part_sans_clic_et_ne_produit_qu_une_fois() -> void:
	var p := _neuve()
	var travailleurs: Array = p.creatures.filter(func(c: Dictionary) -> bool: return c.poste != "")
	verifier_egal(travailleurs.size(), 2, "deux travailleurs et une place pour le premier boss")
	verifier(p.has_signal("victoire_boss"), "victoire observable par le jeu")
	p.avancer(10.0, true)
	verifier_egal(p.ressources.outils, 0.0, "pas de production à l'atelier pendant le combat")
	verifier(p.ressources.minerai > 0 and p.ressources.recolte > 0, "les deux autres produisent")
	verifier_egal(p.aventuriers, [3], "Bricolin libère l'atelier")
	verifier_egal(p.production_par_seconde(p.trouver(3)), 0.0, "aucun rendement de poste")
	verifier_egal(p.coup_de_pouce(3).quantite, 0.0, "pas de récolte par caresse non plus")


func test_une_seule_equipe_bornee_et_un_travailleur_au_minimum() -> void:
	var p := _neuve()
	for mauvais: Array in [[], [3, 3], [42], [1, 2, 3]]:
		verifier(not p.choisir_aventuriers(mauvais), "équipe refusée %s" % [mauvais])
		verifier_egal(p.aventuriers, [3], "aucun changement partiel")
	for i: int in 2:
		p.ajouter_creature("baobo", 2, 0, "capture")
	verifier(not p.choisir_aventuriers([1, 2, 3, 4]), "quatre refusés")
	verifier(p.choisir_aventuriers([1, 3, 5]), "trois partent")
	for c: Dictionary in p.creatures:
		verifier_egal(c.poste == "", p.aventuriers.has(c.uid), "un seul rôle par UID")


func test_dix_boss_sans_clic_et_gain_reel_de_chaque_specialite() -> void:
	var p := _neuve()
	var a := p.aventure
	var victoires: Array[String] = []
	var ids: Array[int] = []
	var captures: Array[Dictionary] = []
	p.victoire_boss.connect(func(espece: String, id: int, capture: Dictionary) -> void:
		victoires.append(espece)
		ids.append(id)
		captures.append(capture))
	verifier_egal(a.niveaux.size(), 10, "dix niveaux")
	verifier(not a.rejouer(2), "pas de saut de niveau")
	var secondes := 0
	var sequence: Array[String] = []
	var rencontre := 0
	var gains := 0
	while a.boss_vaincus.size() < 10 and secondes < 3600:
		if a.id_rencontre != rencontre:
			sequence.append(a.cible.type)
			rencontre = a.id_rencontre
		var avant: int = victoires.size()
		p.avancer(1.0, true)
		secondes += 1
		if victoires.size() == avant:
			continue
		verifier_egal(victoires.size(), avant + 1, "une seule victoire à la fois")
		verifier_egal(ids[-1], rencontre, "identifiant de la rencontre terminée")
		if ids.size() > 1:
			verifier(ids[-1] > ids[-2], "ordre strict, aucun événement en double")
		if avant == 0:
			verifier_egal(sequence, ["ennemi", "ressource", "ennemi", "ressource", "boss"], "première traversée")
			verifier_egal(a.niveau, 2, "le niveau suivant démarre")
			verifier_egal(p.trouver(3).niveau, 2, "les gains d'XP ont fait monter Bricolin")
			verifier(p.ressources.minerai >= 4 and p.ressources.recolte >= 9, "deux récoltes et trois combats payés")
		if captures[-1].is_empty():
			continue
		var boss: Dictionary = captures[-1]
		verifier_egal(boss.espece, victoires[-1], "espèce de la capture")
		verifier_egal(boss.uid, a.boss_vaincus[boss.espece], "la collection référence le bon individu")
		verifier_egal(boss.poste, p.metier(boss), "poste immédiatement utile pour %s" % boss.espece)
		var temoin := boss.duplicate(true)
		temoin.boss = false
		var rendement: float = p.production_par_seconde(boss)
		verifier(rendement > p.production_par_seconde(temoin), "bonus de métier de %s" % boss.espece)
		var ressource: String = p.ressource_du_poste(boss.poste)
		var stock: float = p.ressources[ressource]
		var production: float = 0.0
		for c: Dictionary in p.creatures:
			if c.poste == boss.poste:
				production += p.production_par_seconde(c)
		p.avancer(1.0, true)
		secondes += 1
		verifier(is_equal_approx(p.ressources[ressource] - stock, production), "stock crédité, boss compris")
		gains += 1
	verifier_egal(gains, 10, "dix premières captures au travail")
	verifier_egal(a.niveau_debloque, 10, "dix niveaux accessibles sans clic")
	for espece: String in p.especes:
		verifier(a.boss_vaincus.has(espece), "boss vaincu %s" % espece)
	print("Aventure : %d boss différents après %d s, %d victoires." % [gains, secondes, ids.size()])
	var nombre: int = p.creatures.size()
	var avant: int = ids.size()
	verifier(a.rejouer(1), "premier niveau rejouable")
	for i: int in 150:
		p.avancer(1.0, true)
		if ids.size() > avant:
			break
	verifier_egal(ids.size(), avant + 1, "une nouvelle victoire en rejeu")
	verifier(not captures.is_empty() and captures[-1].is_empty(), "pas de deuxième capture")
	verifier_egal(p.creatures.size(), nombre, "collection stable")
	verifier_egal(a.niveau_debloque, 10, "aucun déblocage perdu")


func test_defaite_repli_puis_retour_automatique() -> void:
	var p := _neuve()
	var a := p.aventure
	for i: int in 150:
		p.avancer(1.0, true)
		if a.niveau == 2 and a.repos == 0:
			break
	verifier_egal(a.niveau, 2, "départ du niveau 2")
	var captures: int = p.creatures.size()
	var victoires: Array[int] = []
	p.victoire_boss.connect(func(_s: String, id: int, _c: Dictionary) -> void: victoires.append(id))
	a.vie = 1
	p.avancer(a.secondes_par_coup, true)
	verifier(a.dernier_gain.defaite and a.dernier_gain.quantite == 0, "aucun butin en défaite")
	verifier_egal([a.niveau, a.etape, a.vie, a.niveau_debloque], [1, 0, a.vie_max, 2], "repli soigné")
	verifier(victoires.is_empty(), "aucun événement pour une défaite")
	p.avancer(120.0, true)
	verifier(a.niveau >= 2 and not victoires.is_empty(), "retour automatique")
	verifier_egal(p.creatures.size(), captures, "aucune duplication pour le boss déjà possédé")


func test_horloge_identique_a_15_images_par_seconde_et_par_blocs() -> void:
	var continu := _neuve()
	var par_image := _neuve()
	continu.avancer(145.0, true)
	for image: int in 145 * 15:
		par_image.avancer(1.0 / 15.0, true)
	verifier_egal(par_image.vers_dict(), continu.vers_dict(), "mêmes gains et mêmes attaques quel que soit le découpage")
