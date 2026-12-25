## Lot 2 de l'économie (Option D) : Essences de biome, pièces tombées des boss et affûtage +1 à +15.
## Tout reste lié au compte : rien ne passe par ProprieteSteam ni par steam/itemdefs.json.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const CHEMIN := "user://tests/drops-affutage.json"


func _neuve() -> Partie:
	var p := Partie.new()
	sans_chance(p)
	p.hasard.seed = 21
	p.hasard_butin.seed = 21
	p.butin_actif = true
	DepartTrio.nouvelle(p)
	return p


## Butin forcé : chaque ennemi donne son Essence, aucune pièce sauf si demandé, qualité imposée.
func _butin_force(p: Partie, piece: float, qualite: int = 0) -> void:
	var regles: Dictionary = p.aventure.regles_butin.duplicate(true)
	regles.chance_essence_ennemi = 1.0
	regles.chance_piece_boss = piece
	regles.chance_piece_ennemi = piece
	var ligne := [0, 0, 0, 0, 0]
	ligne[qualite] = 100
	var lignes: Array = []
	for i: int in 10:
		lignes.append(ligne.duplicate())
	regles.qualites_par_carte = lignes
	p.aventure.regles_butin = regles


func _victoire(type: String, carte: int) -> Dictionary:
	return {"type": type, "niveau": carte, "defaite": false, "poste": "mine", "espece": "x"}


func _remplir(p: Partie, quantite: float = 5000.0) -> void:
	for id: String in p.ressources:
		p.ressources[id] = quantite


func _fabriquer(p: Partie, recette: String, nombre := 1) -> Array[int]:
	var avant := p.atelier.pieces.keys()
	verifier(p.fabriquer(recette, nombre), "commande de %s" % recette)
	p.avancer(nombre * p.atelier.recettes[recette].secondes + 1.0, false)
	var nouvelles: Array[int] = []
	for id: int in p.atelier.pieces:
		if not avant.has(id):
			nouvelles.append(id)
	nouvelles.sort()
	return nouvelles


func _relire(p: Partie) -> Partie:
	verifier(p.sauvegarder(CHEMIN, 1000.0), "sauvegarde sur disque")
	var suite := Partie.new()
	sans_chance(suite)
	suite.butin_actif = p.butin_actif
	suite.charger(CHEMIN, 1000.0)
	return suite


# --- Biomes et Essences ---------------------------------------------------------------------------------------

func test_chaque_carte_a_son_biome_et_son_essence() -> void:
	var a := _neuve().aventure
	var attendus := {1: "souterrains", 3: "souterrains", 4: "rivages", 7: "rivages", 8: "hauteurs", 10: "hauteurs"}
	for carte: int in attendus:
		verifier_egal(a.biome(carte), attendus[carte], "biome de la carte %d" % carte)
		verifier_egal(a.essence_de_carte(carte), "essence_" + attendus[carte], "Essence de la carte %d" % carte)
	verifier_egal([a.palier_de_carte(2), a.palier_de_carte(5), a.palier_de_carte(9)], [1, 2, 3], "palier du biome")
	var p := _neuve()
	for essence: String in ["essence_souterrains", "essence_rivages", "essence_hauteurs"]:
		verifier_egal(p.ressources.get(essence), 0.0, "%s à 0 dans une partie neuve" % essence)
	# Les recettes T2 coûtent l'Essence des Rivages, les T3 celle des Hauteurs, les T1 aucune.
	for nom: String in p.atelier.recettes:
		var cout: Dictionary = p.atelier.recettes[nom].cout
		match p.atelier.palier(nom):
			1:
				verifier(not cout.has("essence_rivages") and not cout.has("essence_hauteurs") \
					and not cout.has("essence_souterrains"), "%s (T1) sans Essence" % nom)
			2:
				verifier(int(cout.get("essence_rivages", 0)) > 0, "%s (T2) coûte l'Essence des Rivages" % nom)
			3:
				verifier(int(cout.get("essence_hauteurs", 0)) > 0, "%s (T3) coûte l'Essence des Hauteurs" % nom)
		verifier_egal(p.atelier.essence_du_palier(nom), a.essences()[p.atelier.palier(nom) - 1],
			"l'affûtage de %s paie l'Essence de son palier" % nom)


func test_essences_creditees_par_biome_sur_ennemi_et_boss() -> void:
	var p := _neuve()
	_butin_force(p, 0.0)
	var recus: Array[Dictionary] = []
	p.butin_obtenu.connect(func(details: Dictionary) -> void: recus.append(details))
	p._butin_de_biome(_victoire("ennemi", 2))
	p._butin_de_biome(_victoire("ennemi", 5))
	p._butin_de_biome(_victoire("boss", 1))
	p._butin_de_biome(_victoire("boss", 9))
	p._butin_de_biome(_victoire("ressource", 9))
	var defaite := _victoire("boss", 9)
	defaite.defaite = true
	p._butin_de_biome(defaite)
	# Boss : 2 + (carte - 1). Ennemi : 1 à chaque fois avec la chance forcée.
	verifier_egal(p.ressources.essence_souterrains, 1.0 + 2.0, "Souterrains : ennemi carte 2 + boss carte 1")
	verifier_egal(p.ressources.essence_rivages, 1.0, "Rivages : ennemi carte 5")
	verifier_egal(p.ressources.essence_hauteurs, 10.0, "Hauteurs : boss carte 9 (quantité croissante)")
	verifier_egal(recus.size(), 4, "un signal par victoire, rien sur un gisement ni une défaite")
	verifier_egal([recus[3].essence, recus[3].essences, recus[3].piece, recus[3].biome],
		["essence_hauteurs", 10, 0, "hauteurs"], "détails du butin du boss de la carte 9")
	# Chance nulle d'Essence sur l'ennemi et de pièce : aucun butin, aucun signal.
	p.aventure.regles_butin.chance_essence_ennemi = 0.0
	p._butin_de_biome(_victoire("ennemi", 4))
	verifier_egal(recus.size(), 4, "pas de signal sans butin")


func test_essences_gagnees_en_jouant_la_premiere_carte() -> void:
	var p := _neuve()
	_butin_force(p, 0.0)
	var recus: Array[Dictionary] = []
	p.butin_obtenu.connect(func(details: Dictionary) -> void: recus.append(details))
	var secondes := 0
	while p.aventure.boss_vaincus.is_empty() and secondes < 600:
		p.avancer(1.0, true)
		secondes += 1
	verifier(not p.aventure.boss_vaincus.is_empty(), "boss de la carte 1 vaincu en jouant")
	# Deux ennemis (1 chacun, chance forcée) puis le boss de la carte 1 (2).
	verifier_egal(p.ressources.essence_souterrains, 4.0, "Essences des Souterrains gagnées en jeu ouvert")
	verifier_egal(recus.map(func(d: Dictionary) -> String: return d.type), ["ennemi", "ennemi", "boss"],
		"un butin par victoire de la carte")


# --- Pièces directes --------------------------------------------------------------------------------------------

func test_piece_directe_du_palier_de_la_carte_liee_au_compte() -> void:
	var p := _neuve()
	_butin_force(p, 1.0, 4)
	var steam_avant: Dictionary = p.steam.vers_dict()
	var recus: Array[Dictionary] = []
	p.butin_obtenu.connect(func(details: Dictionary) -> void: recus.append(details))
	p.aventure.niveau_debloque = 10
	p._butin_de_biome(_victoire("boss", 10))
	verifier_egal(recus.size(), 1, "un butin annoncé")
	if recus.is_empty():
		return
	var piece: int = recus[0].piece
	verifier(p.atelier.pieces.has(piece), "la pièce tombée est dans le sac")
	verifier_egal(p.atelier.palier(p.atelier.pieces.get(piece, "")), 3, "pièce du palier T3 sur la carte 10")
	verifier_egal([p.atelier.rang(piece), recus[0].qualite], [4, 4], "qualité tirée sur la ligne de la carte")
	verifier_egal(p.steam.vers_dict(), steam_avant, "rien ne passe par l'inventaire Steam")
	# Une pièce sur un ennemi de la carte 2 : palier T1, qualité commune imposée.
	_butin_force(p, 1.0, 0)
	p._butin_de_biome(_victoire("ennemi", 2))
	verifier_egal(p.atelier.palier(p.atelier.pieces.get(recus[-1].piece, "")), 1, "pièce T1 sur la carte 2")
	# Ni Essence ni pièce d'équipement dans les objets Steam.
	var itemdefs := FileAccess.get_file_as_string("res://steam/itemdefs.json")
	verifier(itemdefs != "" and not itemdefs.contains("essence"), "aucune Essence dans steam/itemdefs.json")
	for recette: String in p.atelier.recettes:
		verifier(not itemdefs.contains("\"%s\"" % recette), "%s absent de steam/itemdefs.json" % recette)
	var suite := _relire(p)
	verifier(suite.atelier.pieces.has(piece) and suite.atelier.rang(piece) == 4, "pièce tombée relue")
	verifier_egal(suite.ressources.essence_hauteurs, p.ressources.essence_hauteurs, "Essences relues")


func test_ancienne_sauvegarde_relue_avec_essences_a_zero() -> void:
	var p := _neuve()
	var etat := p.vers_dict()
	for essence: String in ["essence_souterrains", "essence_rivages", "essence_hauteurs"]:
		etat.ressources.erase(essence)
	etat.erase("etat_butin")
	var suite := Partie.new()
	suite.depuis_dict(JSON.parse_string(JSON.stringify(etat)))
	for essence: String in ["essence_souterrains", "essence_rivages", "essence_hauteurs"]:
		verifier_egal(suite.ressources.get(essence), 0.0, "%s à 0 à la relecture d'une ancienne sauvegarde" % essence)


# --- Affûtage -----------------------------------------------------------------------------------------------------

func test_apercu_des_fusions_en_chaine_au_prix_paye() -> void:
	var p := _neuve()
	for i: int in 9:
		p.atelier.ajouter_piece("casque", 0)
	_remplir(p)
	var avant := p.vers_dict()
	var offre := p.prevoir_fusions()
	verifier_egal([offre.nombre, p.fusions_possibles(), p.vers_dict()], [4, 4, avant], "trois fusions puis une sans dépense anticipée")
	verifier_egal(p.fusionner_tout(), offre.nombre, "nombre de fusions jouées")
	for nom: String in p.ressources:
		verifier_egal(avant.ressources[nom] - p.ressources[nom], offre.cout.get(nom, 0), "prix cumulé " + nom)


func test_affutage_de_plus_un_a_plus_quinze() -> void:
	var p := _neuve()
	_remplir(p)
	var casque := p.atelier.ajouter_piece("casque", p.atelier.qualites.size() - 1)
	var a := p.atelier
	verifier_egal(a.affutage(casque), 0, "pièce neuve non affûtée")
	verifier_egal(p.cout_affutage(casque), {"minerai": 2, "outils": 1, "essence_souterrains": 1}, "coût du +1")
	var base := a.bonus_piece(casque)
	var avant: Dictionary = p.ressources.duplicate()
	var paye := {}
	for rang: int in range(1, 16):
		var cout := p.cout_affutage(casque)
		for nom: String in cout:
			paye[nom] = int(paye.get(nom, 0)) + int(cout[nom])
		verifier(p.affuter(casque), "affûtage +%d" % rang)
		verifier_egal(a.affutage(casque), rang, "rang +%d" % rang)
		verifier(is_equal_approx(a.bonus_piece(casque), roundf(100.0 * base * (1.0 + 0.05 * rang)) / 100.0),
			"+%d %% du bonus au rang +%d" % [5 * rang, rang])
	verifier_egal(a.bonus_piece(casque), roundf(100.0 * base * 1.75) / 100.0, "+75 % au rang +15")
	verifier_egal(p.cout_affutage(casque), {}, "rien au-delà de +15")
	verifier(not p.affuter(casque) and a.affutage(casque) == 15, "+16 refusé")
	verifier_egal(paye, a.investi_affutage("casque", 15), "le coût investi est la somme des rangs")
	verifier_egal(paye.essence_souterrains, 120, "1 + 2 + … + 15 Essences des Souterrains")
	for nom: String in paye:
		verifier_egal(p.ressources[nom], avant[nom] - paye[nom], "%s payé exactement" % nom)
	# Le coût monte à chaque rang : le +15 coûte 15 fois l'Essence du +1.
	verifier_egal(a.cout_affutage_modele("casque", 14), {"minerai": 23, "outils": 8, "essence_souterrains": 15},
		"coût du +15")
	# Le bonus affûté renforce le Mon qui porte la pièce.
	verifier(p.equiper(1, casque), "casque affûté porté")
	verifier(is_equal_approx(a.facteur(p.trouver(1), "mine"), 1.0 + a.bonus_piece(casque)), "facteur affûté")


func test_affutage_t2_paie_l_essence_de_son_palier_et_refuse_sans_elle() -> void:
	var p := _neuve()
	p.aventure.niveau_debloque = 10
	_remplir(p)
	var plastron: int = _fabriquer(p, "plastron")[0]
	# La part en ressources ne compte pas l'Essence de la recette ; l'Essence du palier s'y ajoute.
	verifier_egal(p.cout_affutage(plastron), {"minerai": 8, "recolte": 5, "essence_rivages": 1}, "coût du +1 en T2")
	p.ressources.essence_rivages = 0.0
	verifier(not p.peut_affuter(plastron) and not p.affuter(plastron), "pas d'affûtage sans Essence")
	verifier_egal(p.atelier.affutage(plastron), 0, "rang inchangé")
	p.ressources.essence_rivages = 1.0
	verifier(p.peut_affuter(plastron) and p.affuter(plastron), "affûtage avec l'Essence")
	verifier_egal(p.ressources.essence_rivages, 0.0, "Essence dépensée")


func test_fusion_garde_le_meilleur_affutage() -> void:
	var p := _neuve()
	_remplir(p)
	var trio := _fabriquer(p, "casque", 3)
	for i: int in 4:
		verifier(p.affuter(trio[1]), "deuxième casque affûté")
	for i: int in 2:
		verifier(p.affuter(trio[2]), "troisième casque affûté")
	verifier(p.fusionner(trio[0]), "fusion 3→1 de casques d'affûtages différents")
	verifier_egal([p.atelier.rang(trio[0]), p.atelier.affutage(trio[0])], [1, 4], "qualité suivante et meilleur affûtage")
	verifier(not p.atelier.pieces.has(trio[1]) and not p.atelier.affutages.has(trio[1]), "matières fondues oubliées")
	var suite := _relire(p)
	verifier_egal(suite.atelier.affutage(trio[0]), 4, "affûtage relu après la fusion")


func test_recyclage_rend_une_part_de_l_affutage_sans_depasser_l_investi() -> void:
	var p := _neuve()
	_remplir(p)
	var paire := _fabriquer(p, "casque", 2)
	for i: int in 6:
		verifier(p.affuter(paire[0]), "affûtage avant recyclage")
	var investi := p.atelier.investi_affutage("casque", 6)
	var prix := p.atelier.prix("casque")
	var simple := p.atelier.valeur("casque", 0)
	var avant: Dictionary = p.ressources.duplicate()
	verifier_egal(p.recycler([paire[0]] as Array[int]), 1, "pièce affûtée recyclée")
	for nom: String in investi:
		var rendu := float(p.ressources[nom]) - float(avant[nom])
		verifier_egal(rendu, float(simple.get(nom, 0) + floori(investi[nom] * 0.5)), "%s rendu avec l'affûtage" % nom)
		verifier(rendu <= float(prix.get(nom, 0) + investi[nom]), "%s jamais au-delà de l'investi" % nom)
	avant = p.ressources.duplicate()
	verifier_egal(p.recycler([paire[1]] as Array[int]), 1, "pièce non affûtée recyclée")
	verifier_egal(p.ressources.essence_souterrains, avant.essence_souterrains, "aucune Essence sans affûtage")


func test_affutage_sauvegarde_et_absent_a_zero() -> void:
	var p := _neuve()
	_remplir(p)
	var paire := _fabriquer(p, "panier", 2)
	for i: int in 7:
		p.affuter(paire[0])
	var etat := p.vers_dict()
	var objets: Array = etat.atelier.pieces
	verifier_egal(objets.filter(func(o: Dictionary) -> bool: return o.has("affutage")).size(), 1,
		"seule la pièce affûtée écrit son rang")
	var suite := _relire(p)
	verifier_egal([suite.atelier.affutage(paire[0]), suite.atelier.affutage(paire[1])], [7, 0], "affûtages relus")
	# Un rang hors bornes est ramené à +15 ; un rang illisible refuse la sauvegarde comme une qualité illisible.
	objets[0].affutage = 99
	var bornee := Partie.new()
	bornee.depuis_dict(JSON.parse_string(JSON.stringify(etat)))
	verifier_egal(bornee.atelier.affutage(int(objets[0].id)), 15, "rang borné à +15")


# --- Carnet -----------------------------------------------------------------------------------------------------

func _tour_complet(p: Partie) -> int:
	var a := p.aventure
	var brut := 0
	var secondes := 0
	p.avancer(a.repos, true)
	while secondes < 600:
		var id := a.id_rencontre
		p.avancer(1.0, true)
		secondes += 1
		if id != a.id_rencontre and a.dernier_gain.type == "ressource":
			brut += a.dernier_gain.obtenu
		if a.dernier_gain.get("type") == "boss" and a.repos > 0:
			break
	verifier_egal([a.dernier_gain.type, a.dernier_gain.defaite], ["boss", false], "tour gagné")
	return brut


func test_record_joue_avec_pieces_affutees_reste_valide() -> void:
	var p := _neuve()
	_butin_force(p, 0.0)
	p.aventure.regles_butin.chance_essence_ennemi = 0.0
	_remplir(p, 9000.0)
	for nom: String in ["panier", "casque"]:
		var pieces := _fabriquer(p, nom, 3)
		for i: int in 3:
			for r: int in 15:
				verifier(p.affuter(pieces[i]), "%s affûté" % nom)
			verifier(p.equiper(p.aventuriers[i], pieces[i]), "%s affûté porté" % nom)
	var brut := _tour_complet(p)
	var record: int = p.aventure.carnet.carte(1).record_recolte
	verifier_egal(record, brut, "record de récolte joué avec des pièces +15")
	var limites := p._attaques_gisement()
	verifier(limites.trio_max.mine > 0.0, "bornes calculées")
	var suite := _relire(p)
	verifier_egal(suite.aventure.carnet.carte(1).record_recolte, record, "record +15 relu valide")
	# Pièces recyclées : la mémoire des meilleurs bonus garde le record crédible.
	var tout: Array[int] = []
	for uid: int in suite.aventuriers:
		verifier(suite.retirer(uid, "main") and suite.retirer(uid, "tete"), "pièces affûtées rendues au sac")
	for id: int in suite.atelier.pieces:
		tout.append(id)
	for id: String in suite.ressources:
		suite.ressources[id] = 0.0
	verifier_egal(suite.recycler(tout), tout.size(), "pièces affûtées recyclées")
	var apres := _relire(suite)
	verifier_egal(apres.aventure.carnet.carte(1).record_recolte, record, "record gardé après recyclage des pièces +15")
	# Les bornes du carnet gardent la force des pièces +15 disparues ; sans cette mémoire, elles retomberaient
	# à celle des seules qualités (témoin : la même partie relue sans « anciens_bonus »).
	var etat := suite.vers_dict()
	etat.atelier.erase("anciens_bonus")
	var sans := Partie.new()
	sans_chance(sans)
	sans.depuis_dict(JSON.parse_string(JSON.stringify(etat)))
	var avec_memoire: float = apres._attaques_gisement().trio_max.mine
	verifier(is_equal_approx(avec_memoire, limites.trio_max.mine), "bornes intactes après recyclage des pièces +15")
	verifier(sans._attaques_gisement().trio_max.mine < avec_memoire, "témoin : sans mémoire, bornes plus basses")
