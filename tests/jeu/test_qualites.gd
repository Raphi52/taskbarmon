## Qualités, fusion, recyclage, quantités et échange entre Mons : les règles du nouvel inventaire.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const CHEMIN := "user://tests/qualites.json"


func _neuve(stock := 1000.0) -> Partie:
	var p := Partie.new()
	p.hasard.seed = 35
	DepartTrio.nouvelle(p)
	for id: String in p.ressources:
		p.ressources[id] = stock
	return p


func _pieces(p: Partie, recette: String, rangs: Array) -> Array[int]:
	var ids: Array[int] = []
	for rang: int in rangs:
		var id := p.atelier._prochain_id
		p.atelier._prochain_id += 1
		p.atelier._livrer(id, recette, rang)
		ids.append(id)
	return ids


func test_le_bonus_monte_avec_la_qualite_et_s_applique_tel_qu_affiche() -> void:
	var p := _neuve()
	for recette: String in p.atelier.recettes:
		var avant := 0.0
		for rang: int in p.atelier.qualites.size():
			var bonus := p.atelier.bonus(recette, rang)
			verifier(bonus > avant, "%s rang %d plus fort que le précédent" % [recette, rang])
			verifier(is_equal_approx(bonus * 100.0, roundf(bonus * 100.0)), "pour cent entier " + recette)
			avant = bonus
			for affutage: int in range(1, p.atelier.affutage_max + 1):
				var suivant := p.atelier.bonus(recette, rang, affutage)
				verifier(roundi(suivant * 100) > roundi(bonus * 100),
					"%s qualité %d : gain visible à +%d" % [recette, rang, affutage])
				bonus = suivant
		verifier_egal(p.atelier.bonus(recette, 0), float(p.atelier.recettes[recette].bonus), "commune inchangée " + recette)
	var ids := _pieces(p, "brassard", [4])
	var base: float = p.forces_aventure(p.trouver(1)).combat
	verifier(p.equiper(1, ids[0]), "légendaire portée")
	verifier(is_equal_approx(p.forces_aventure(p.trouver(1)).combat, base * 1.45), "brassard légendaire : +45 % appliqués")


func test_chances_par_niveau_de_l_atelier() -> void:
	var p := _neuve()
	var attendues := [
		[82, 15, 3, 0, 0],
		[77, 18, 4, 1, 0],
		[73, 20, 6, 1, 0],
		[69, 21, 7, 2, 1],
		[66, 22, 8, 3, 1],
		[63, 23, 9, 4, 1],
		[61, 23, 10, 4, 2],
		[59, 24, 10, 5, 2],
		[57, 24, 11, 5, 3],
		[56, 24, 11, 6, 3],
	]
	for niveau: int in 10:
		p.village.niveaux.atelier = niveau + 1
		verifier_egal(Array(p.atelier.chances()), attendues[niveau], "niveau %d" % (niveau + 1))
		var somme := 0
		for part: int in attendues[niveau]:
			somme += part
		verifier_egal(somme, 100, "total 100 %% au niveau %d" % (niveau + 1))
		if niveau in [0, 3, 9]:
			p.atelier.hasard.seed = 7
			var tires := [0, 0, 0, 0, 0]
			for i: int in 20000:
				tires[p.atelier._tirer_rang()] += 1
			for rang: int in 5:
				verifier(absf(tires[rang] / 200.0 - attendues[niveau][rang]) < 1.0, "fréquence du rang %d au niveau %d" % [rang, niveau + 1])
				verifier(attendues[niveau][rang] > 0 or tires[rang] == 0, "0 %% ne sort jamais")
	verifier(attendues[9][3] > attendues[1][3] and attendues[9][4] > attendues[3][4], "épique et légendaire progressent jusqu'au niv 10")


func test_fabriquer_en_boucle_puis_recycler_perd_toujours_des_ressources() -> void:
	var p := _neuve()
	for niveau: int in range(1, 11):
		var chances := p.atelier.chances(niveau)
		for recette: String in p.atelier.recettes:
			for ressource: String in p.atelier.recettes[recette].cout:
				var rendu := 0.0
				for rang: int in chances.size():
					rendu += chances[rang] / 100.0 * p.atelier.valeur(recette, rang)[ressource]
				verifier(rendu < p.atelier.recettes[recette].cout[ressource] * 0.9,
					"%s niveau %d : %.2f %s rendus" % [recette, niveau, rendu, ressource])


func test_commande_en_nombre_livree_piece_par_piece_et_relue() -> void:
	var p := _neuve(100.0)
	sans_chance(p)
	verifier_egal(p.fabricables("brassard"), 25, "quatre minerais par brassard")
	verifier(not p.fabriquer("brassard", 26) and not p.fabriquer("brassard", 0) and not p.fabriquer("brassard", 100), "nombres refusés")
	verifier_egal(p.ressources.minerai, 100.0, "aucun débit sur un refus")
	verifier(p.fabriquer("brassard", 3) and p.fabriquer("casque", 2), "deux commandes")
	verifier_egal([p.ressources.minerai, p.ressources.recolte], [76.0, 91.0], "tout est payé d'avance")
	p.avancer(30.0, true)
	verifier_egal(p.atelier.pieces, {1: "brassard", 2: "brassard"}, "deux brassards finis")
	verifier_egal([p.atelier.file[0].id, p.atelier.file[0].nombre, p.atelier.secondes_restantes()], [3, 1, 6.0], "troisième en cours")
	verifier_egal(p.atelier.secondes_commande(p.atelier.file[1]), 36.0, "durée de la commande suivante")
	verifier(p.sauvegarder(CHEMIN, 1000), "sauvegarde")
	var suite := Partie.new()
	sans_chance(suite)
	suite.charger(CHEMIN, 1000)
	verifier_egal(suite.vers_dict(), p.vers_dict(), "commande relue à l'identique")
	suite.charger(CHEMIN, 1042)
	verifier_egal(suite.atelier.pieces, {1: "brassard", 2: "brassard", 3: "brassard", 4: "casque", 5: "casque"}, "fini hors ligne")
	verifier(suite.fabriquer("panier"), "numéro suivant libre")
	verifier_egal(suite.atelier.file[0].id, 6, "aucun numéro réutilisé")


func test_recharger_ne_retente_pas_la_chance() -> void:
	var p := _neuve()
	p.atelier.hasard.seed = 11
	p.village.niveaux.atelier = 3
	verifier(p.fabriquer("casque", 40), "quarante casques")
	verifier(p.sauvegarder(CHEMIN, 1000), "sauvegarde avant la livraison")
	p.atelier.avancer(40 * 18)
	verifier(p.atelier.rangs.size() > 5, "des qualités variées")
	for essai: int in 3:
		var suite := Partie.new()
		suite.charger(CHEMIN, 1000)
		suite.atelier.avancer(40 * 18)
		verifier_egal(suite.atelier.rangs, p.atelier.rangs, "mêmes qualités au rechargement %d" % essai)


func test_annuler_rend_tout_ce_qui_n_est_pas_fabrique() -> void:
	var p := _neuve(100.0)
	sans_chance(p)
	verifier(p.fabriquer("brassard", 3) and p.fabriquer("casque"), "deux commandes")
	p.avancer(13.0, false)
	var stock := p.ressources.duplicate()
	verifier(not p.annuler_commande(99), "commande inconnue")
	verifier(p.annuler_commande(2), "le lot entamé")
	verifier_egal([p.ressources.minerai - stock.minerai, p.ressources.recolte - stock.recolte], [8.0, 6.0], "deux brassards rendus")
	verifier_egal([p.atelier.file.size(), p.atelier.file[0].recette, p.atelier.secondes_restantes()], [1, "casque", 18.0], "le casque prend la place")
	verifier_egal(p.atelier.pieces, {1: "brassard"}, "la pièce finie reste")


func test_annuler_chaque_recette_jusqu_au_plafond_exact() -> void:
	var p := _neuve()
	p.aventure.niveau_debloque = 10
	for id: String in p.village.niveaux:
		p.village.niveaux[id] = p.village.niveau_max()
	for nom: String in p.ressources:
		p.ressources[nom] = p.plafond_ressource(nom)
	var plein := p.ressources.duplicate()
	for recette: String in p.atelier.recettes:
		for nombre: int in [1, 2, p.atelier.quantite_max]:
			var cas := "%s ×%d" % [recette, nombre]
			verifier(p.fabriquer(recette, nombre), "commande " + cas)
			var id: int = p.atelier.file[0].id
			verifier(p.annuler_commande(id), "plafond exact " + cas)
			verifier_egal(p.ressources, plein, "tous les coûts rendus " + cas)
			verifier(p.atelier.file.is_empty(), "commande retirée " + cas)
	verifier_egal(p.crediter("minerai", 1.0), 0.0, "la production reste plafonnée")


func test_annuler_au_milieu_refuse_meme_une_fraction_en_trop() -> void:
	for trop: float in [1.0 / Partie.PRECISION, 0.25, 1.0, 9.0]:
		var p := _neuve()
		verifier(p.fabriquer("casque") and p.fabriquer("brassard", 3) and p.fabriquer("panier"), "trois commandes")
		p.atelier.avancer(4.5)
		# Le minerai tient en entier. Il manque de la place pour la seconde ressource.
		p.ressources.recolte = p.reglages.plafond_stock - 9.0 + trop
		var stock := p.ressources.duplicate()
		var atelier := p.atelier.vers_dict()
		verifier(not p.annuler_commande(2), "dépassement refusé de %.10f" % trop)
		verifier_egal(p.ressources, stock, "aucun crédit partiel")
		verifier_egal(p.atelier.vers_dict(), atelier, "les trois commandes restent en ordre, tête entamée comprise")


func test_annulation_refusee_puis_reprise_et_remboursement_unique() -> void:
	var p := _neuve()
	verifier(p.fabriquer("brassard", 3) and p.fabriquer("casque", 2) and p.fabriquer("panier"), "trois commandes")
	p.atelier.avancer(13.25)
	p.crediter("minerai", p.reglages.plafond_stock)
	var stock := p.ressources.duplicate()
	var atelier := p.atelier.vers_dict()
	verifier(not p.annuler_commande(2), "premier ingrédient déjà au plafond")
	verifier_egal(p.ressources, stock, "tous les soldes intacts")
	verifier_egal(p.atelier.vers_dict(), atelier, "premier brassard livré et deuxième en cours")
	verifier(p.sauvegarder(CHEMIN, 1000), "sauvegarde après refus")
	var suite := Partie.new()
	suite.charger(CHEMIN, 1000)
	verifier_egal(suite.ressources, stock, "soldes relus")
	verifier_egal(suite.atelier.vers_dict(), atelier, "file, avancement et pièces relus")
	verifier(not suite.annuler_commande(2), "toujours plein à la reprise")
	verifier(suite.payer({"minerai": 8}), "place libérée pour les deux brassards restants")
	verifier(suite.annuler_commande(2), "nouvel essai accepté")
	stock.recolte += 6.0
	atelier.file.remove_at(0)
	verifier_egal(suite.ressources, stock, "8 minerais et 6 récoltes rendus")
	verifier_egal(suite.atelier.vers_dict(), atelier, "seule la tête disparaît")
	verifier(not suite.annuler_commande(2), "même numéro refusé au second clic")
	verifier_egal(suite.ressources, stock, "aucun nouveau crédit")
	verifier_egal(suite.atelier.vers_dict(), atelier, "aucune autre commande annulée")


func test_fusion_de_la_piece_portee_et_protections() -> void:
	var p := _neuve()
	var ids := _pieces(p, "maillet", [0, 0, 0, 0, 1])
	verifier(p.equiper(1, ids[0]) and p.equiper(2, ids[1]), "deux maillets portés")
	verifier_egal(p.matieres(ids[0]), [ids[2], ids[3]] as Array[int], "seuls les deux libres identiques")
	# Maillet (5 minerai, 2 outils) au rang 0 : 50 % × 1 = 3 minerai, 1 outil.
	verifier_egal(p.cout_fusion(ids[0]), {"minerai": 3, "outils": 1}, "coût de fusion rang 0 -> 1")
	verifier_egal(p.cout_fusion(ids[4]), {"minerai": 5, "outils": 2}, "coût de fusion rang 1 -> 2")
	p.verrouiller([ids[3]], true)
	verifier(not p.peut_fusionner(ids[0]) and not p.fusionner(ids[0]), "le cadenas retire la matière")
	p.verrouiller([ids[3]], false)
	# Stock insuffisant : refus atomique sans consommer de pièce ni de ressource.
	p.ressources.minerai = 2.0
	var avant := p.vers_dict()
	verifier(not p.peut_fusionner(ids[0]) and not p.fusionner(ids[0]), "fusion refusée si stock insuffisant")
	verifier_egal(p.vers_dict(), avant, "refus de fusion sans mutation")
	p.ressources.minerai = 100.0
	var stock_avant := p.ressources.duplicate()
	var force: float = p.forces_aventure(p.trouver(1)).combat
	verifier(p.peut_fusionner(ids[0]) and p.fusionner(ids[0]), "fusion sur le porteur")
	verifier_egal([p.ressources.minerai, p.ressources.outils],
		[stock_avant.minerai - 3.0, stock_avant.outils - 1.0], "ressources débitées à la fusion")
	verifier_egal([p.atelier.rang(ids[0]), p.porteur(ids[0]), p.porteur(ids[1])], [1, 1, 2], "porteurs conservés")
	verifier(not p.atelier.pieces.has(ids[2]) and not p.atelier.pieces.has(ids[3]), "deux pièces fondues")
	verifier(p.forces_aventure(p.trouver(1)).combat > force, "le Mon est plus fort aussitôt")
	var legendaires := _pieces(p, "toque", [4, 4, 4])
	verifier_egal(p.cout_fusion(legendaires[0]), {}, "aucun coût au rang maximal")
	verifier(not p.peut_fusionner(legendaires[0]) and not p.fusionner(legendaires[0]), "rien au-dessus de légendaire")


func test_tout_fusionner_en_cascade_et_compte_annonce() -> void:
	var p := _neuve()
	_pieces(p, "panier", [0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	var verrou := _pieces(p, "panier", [0, 0, 0])
	p.verrouiller(verrou, true)
	# Panier (6 récolte, 2 outils) : rang 0 coûte (3, 1), rang 1 coûte (6, 2) -> total 4 fusions = (15, 5).
	p.ressources.recolte = 6.0
	p.ressources.outils = 10.0
	verifier_egal(p.fusions_possibles(), 2, "budget limité à deux fusions")
	verifier_egal(p.fusionner_tout(), 2, "deux fusions exécutées selon le stock")
	verifier_egal([p.ressources.recolte, p.ressources.outils, p.fusions_possibles()], [0.0, 8.0, 0], "solde exact après budget épuisé")
	p.ressources.recolte = 100.0
	verifier_egal(p.fusions_possibles(), 2, "deux fusions restantes (une rang 0 puis une rang 1)")
	verifier_egal(p.fusionner_tout(), 2, "compte tenu")
	verifier_egal([p.ressources.recolte, p.ressources.outils], [91.0, 5.0], "coûts rang 0 et rang 1 débités")
	var rangs: Array[int] = []
	for id: int in p.atelier.pieces:
		if not verrou.has(id):
			rangs.append(p.atelier.rang(id))
	rangs.sort()
	verifier_egal(rangs, [0, 2] as Array[int], "dix communes : une rare et une commune")
	verifier_egal([p.atelier.pieces.size(), p.fusions_possibles(), p.fusionner_tout()], [5, 0, 0], "les pièces au cadenas restent")


func test_recycler_rend_selon_la_qualite_sans_toucher_aux_pieces_protegees() -> void:
	var p := _neuve(0.0)
	var ids := _pieces(p, "brassard", [0, 1, 0, 0])
	verifier(p.equiper(1, ids[2]), "un brassard porté")
	p.verrouiller([ids[3]], true)
	verifier_egal(p.recycler(ids), 2, "deux pièces recyclées")
	verifier_egal([p.ressources.minerai, p.ressources.recolte], [2.0 + 4.0, 1.0 + 3.0], "peu commune : deux fois plus")
	verifier_egal(p.atelier.pieces.keys(), [ids[2], ids[3]], "portée et verrouillée intactes")


func test_recyclage_integral_ou_pile_intacte() -> void:
	var p := _neuve()
	var max_stock := float(p.reglages.plafond_stock)
	var ids := _pieces(p, "brassard", [0, 0])
	for place: float in [0.0, 1.0, 3.75]:
		p.ressources.minerai = max_stock - place
		var avant := p.ressources.duplicate()
		verifier_egal(p.recycler(ids), 0, "aucun recyclage partiel, place %s" % place)
		verifier_egal(p.ressources, avant, "aucun crédit partiel")
		verifier_egal(p.atelier.pieces.keys(), ids, "pile intacte")
	p.ressources.minerai = max_stock - 4.0
	p.ressources.recolte = max_stock - 2.0
	verifier_egal(p.recycler([ids[0], ids[1], ids[0]]), 2, "pile exacte, pas de doublon")
	verifier_egal([p.ressources.minerai, p.ressources.recolte], [max_stock, max_stock], "les deux stocks pleins")


func test_echange_entre_deux_mons() -> void:
	var p := _neuve()
	var ids := _pieces(p, "maillet", [0, 2])
	var gants := _pieces(p, "gants", [0])
	verifier(p.donner(1, ids[1]) and p.donner(2, gants[0]), "pièces libres données")
	verifier(p.donner(2, ids[1]), "le maillet passe au deuxième")
	verifier_egal([p.equipements(1).main, p.equipements(2).main], [gants[0], ids[1]], "les gants font le chemin inverse")
	verifier(p.donner(3, ids[1]), "vers un Mon sans rien en main")
	verifier_egal([p.equipements(2).main, p.equipements(3).main], [0, ids[1]], "place laissée vide")
	verifier(p.donner(3, ids[0]), "remplacement par une pièce libre")
	verifier_egal(p.pieces_libres(), [ids[1]] as Array[int], "l'ancienne retourne au sac")
	verifier(not p.donner(3, ids[0]) and not p.donner(42, ids[1]) and not p.donner(1, 999), "refus")


func test_equiper_au_mieux_suit_ce_que_fait_le_mon() -> void:
	var p := _neuve()
	var combat := _pieces(p, "maillet", [1])
	var panier := _pieces(p, "panier", [0])
	var casque := _pieces(p, "casque", [0])
	var brassard := _pieces(p, "brassard", [0, 2])
	verifier(p.choisir_priorite(1, "recolte") and p.choisir_priorite(2, "combat"), "deux rôles")
	verifier(p.equiper(3, brassard[1]), "le plus beau brassard est déjà pris")
	verifier_egal(p.equiper_au_mieux(2), 3, "trois places avec des pièces disponibles")
	verifier_egal(p.equipements(2), {"main": combat[0], "corps": brassard[0], "tete": casque[0],
		"cou": 0, "dos": 0, "pieds": 0}, "combattant")
	verifier_egal(p.porteur(brassard[1]), 3, "rien n'est pris à un autre Mon")
	verifier_egal(p.equiper_au_mieux(1), 1, "il reste le panier")
	verifier_egal(p.equipements(1).main, panier[0], "récolteur")
	verifier_egal(p.equiper_au_mieux(1), 0, "déjà au mieux")


func test_un_record_du_carnet_survit_a_la_fusion_de_ses_outils() -> void:
	var p := _neuve()
	var ids := _pieces(p, "panier", [0, 0, 0])
	for i: int in 3:
		verifier(p.equiper(i + 1, ids[i]), "panier %d" % i)
	var commun := 1.0 + p.atelier.bonus("panier", 0)
	var peu_commun := 1.0 + p.atelier.bonus("panier", 1)
	verifier_egal(p._bonus_des_pieces("mine"), [commun, commun, commun] as Array[float], "trois paniers")
	verifier(p.retirer(2, "main") and p.retirer(3, "main") and p.fusionner(ids[0]), "fondus en un seul")
	verifier_egal(p._bonus_des_pieces("mine"), [peu_commun, commun, commun] as Array[float], "borne jamais abaissée")
	var suite := Partie.new()
	suite.depuis_dict(JSON.parse_string(JSON.stringify(p.vers_dict())))
	verifier_egal(suite._bonus_des_pieces("mine"), p._bonus_des_pieces("mine"), "mémoire sauvegardée")


func test_sauvegarde_des_qualites_cadenas_et_valeurs_abimees() -> void:
	var p := _neuve()
	var ids := _pieces(p, "tablier", [0, 3])
	p.verrouiller([ids[1]], true)
	var texte := JSON.stringify(p.vers_dict())
	var suite := Partie.new()
	suite.depuis_dict(JSON.parse_string(texte))
	verifier_egal([suite.atelier.rang(ids[1]), suite.atelier.verrous.has(ids[1]), suite.atelier.rang(ids[0])], [3, true, 0], "relues")
	var etat: Dictionary = JSON.parse_string(texte)
	etat.atelier.pieces[0].qualite = 99
	etat.atelier.pieces[1].verrou = "oui"
	etat.atelier.anciens = {"tablier": [9, "x", -4], "absent": [1], "toque": 3}
	etat.atelier.file = [{"id": 2, "recette": "toque", "reste": 5, "nombre": 4}, {"id": 8, "recette": "toque", "reste": 5, "nombre": 1e9}]
	suite.depuis_dict(etat)
	verifier_egal([suite.atelier.rang(ids[0]), suite.atelier.verrous.size()], [4, 0], "rang borné, cadenas strict")
	verifier_egal(suite.atelier.meilleurs_rangs("tablier"), [4, 3] as Array[int], "mémoire bornée")
	verifier_egal([suite.atelier.file.size(), suite.atelier.file[0].nombre], [1, 99], "numéros en double écartés, nombre borné")
