extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Partie := preload("res://scripts/jeu/partie.gd")


const CHEMIN := "user://tests/atelier-lot3.json"


func _neuve() -> Partie:
	var p := Partie.new()
	sans_chance(p)
	p.hasard.seed = 35
	DepartTrio.nouvelle(p)
	for id: String in p.ressources:
		p.ressources[id] = 100.0
	return p


func test_commande_atomique_et_file_bornee() -> void:
	var p := _neuve()
	p.hasard_butin.seed = 471 # Une toque tombe pendant la première commande.
	p.ressources.recolte = 0.0
	var avant := p.vers_dict()
	verifier(not p.fabriquer("brassard") and not p.fabriquer("absent"), "deuxième ingrédient absent ou recette inconnue")
	verifier(not p.payer({"minerai": -1}), "pas de crédit déguisé")
	verifier_egal(p.vers_dict(), avant, "aucun débit partiel")
	p.ressources.recolte = 100.0
	for i: int in p.atelier.capacite:
		verifier(p.fabriquer("brassard"), "une place disponible")
	avant = p.vers_dict()
	verifier(not p.fabriquer("panier"), "file pleine")
	verifier_egal(p.vers_dict(), avant, "file pleine sans débit")
	verifier(not p.equiper(1, 1), "objet en chantier")
	p.avancer(12.0, true)
	verifier_egal(p.atelier.pieces, {1: "brassard", 6: "toque"}, "une seule livraison et le butin hors de la file")
	verifier(p.equiper(1, 1) and not p.equiper(2, 1), "une seule attribution")
	verifier(not p.equiper(42, 1) and not p.retirer(2), "porteurs contrôlés")
	verifier(p.retirer(1) and p.equiper(2, 1), "retrait puis réattribution")
	p.avancer(48.0, true)
	verifier_egal(p.atelier.pieces, {1: "brassard", 2: "brassard", 3: "brassard", 4: "brassard",
		5: "brassard", 6: "toque"}, "cinq commandes livrées aux numéros réservés, butin conservé")
	verifier(not p.equiper(2, 3), "deux brassards ne peuvent pas occuper le corps")
	for valeur: float in p.ressources.values():
		verifier(valeur >= 0.0, "stocks positifs")


func test_reprise_file_avec_fractions_et_rattrapage() -> void:
	var p := _neuve()
	p.hasard_butin.seed = 471 # La même prise, après les trois numéros réservés.
	p.oeuf = {"espece": "capioche", "avancement": 10760.75, "duree": 10800.0}
	for id: String in ["brassard", "casque", "panier"]:
		verifier(p.fabriquer(id), "commande acceptée")
	p.avancer(12.375, true)
	verifier(p.equiper(3, 1), "pièce du premier combat")
	verifier_egal(p.atelier.secondes_restantes(), 17.625, "reliquat transmis au casque")
	verifier(p.sauvegarder(CHEMIN, 1000.0), "sauvegarde réelle avec deux commandes")
	var suite := Partie.new()
	suite.charger(CHEMIN, 1000.0)
	verifier_egal(suite.vers_dict(), p.vers_dict(), "objets et file identiques sur disque")
	verifier(not suite.equiper(2, 1), "le porteur reste unique")
	suite.charger(CHEMIN, 1018.125)
	verifier_egal(suite.oeuf.avancement, 14.875, "éclosion à 3,25 s et temps restant à l'œuf suivant")
	verifier_egal(suite.atelier.secondes_restantes(), 14.5, "seconde fin hors ligne et demi-seconde reportée")
	verifier_egal(suite.atelier.pieces, {1: "brassard", 2: "casque", 4: "toque"}, "ordre de fabrication et butin relu")
	suite.avancer(14.5, true)
	verifier_egal(suite.atelier.pieces, {1: "brassard", 2: "casque", 3: "panier", 4: "toque"},
		"dernière pièce au bon instant sans écraser la toque")
	var etat := p.vers_dict()
	etat.creatures[0].equipements.corps = 1
	etat.atelier.file.append(etat.atelier.file[0].duplicate())
	etat.atelier.file[0].reste = 30000 * p.atelier.UNITES_PAR_SECONDE
	suite.depuis_dict(etat)
	verifier_egal(suite.creatures.filter(func(c: Dictionary) -> bool: return c.equipements.corps == 1).size(), 1, "double porteur écarté")
	verifier_egal(suite.atelier.file.size(), 2, "commande en double écartée")
	suite.simuler_hors_ligne(86400.0)
	verifier_egal(suite.atelier.secondes_restantes(), 1200.0, "file plafonnée à huit heures")


func _chronometrer(p: Partie, etape: int, carte := 1) -> int:
	p.aventure.depuis_dict({"etape": etape, "niveau": carte, "niveau_debloque": carte})
	var secondes := 0
	while p.aventure.etape == etape and secondes < 60:
		p.avancer(1.0, true)
		secondes += 1
	verifier(p.aventure.etape == etape + 1, "étape franchie sur la carte %d" % carte)
	return secondes


func test_effet_mesure_du_combat_de_la_recolte_et_du_metier() -> void:
	for etape: int in [0, 1]:
		var p := _neuve()
		verifier(p.choisir_aventuriers([3]), "mesure individuelle")
		verifier(p.choisir_priorite(3, "combat" if etape == 0 else "recolte"), "priorité de l'objet")
		var recette := "brassard" if etape == 0 else "panier"
		verifier(p.fabriquer(recette), "pièce payée")
		p.simuler_hors_ligne(p.atelier.recettes[recette].secondes)
		# Un coup ne se fractionne pas. Mesurer tout le palier T1 et comparer à niveau égal sur chaque carte.
		var avant := 0
		var apres := 0
		var depart := p.vers_dict()
		for carte: int in range(1, 4):
			var temoin := Partie.new()
			temoin.depuis_dict(depart)
			p.depuis_dict(depart)
			verifier(p.equiper(3, 1), "pièce portée en aventure")
			var sans := _chronometrer(temoin, etape, carte)
			var avec := _chronometrer(p, etape, carte)
			verifier(avec <= sans, "aucun ralentissement sur la carte %d" % carte)
			avant += sans
			apres += avec
		verifier(apres < avant, "moins de temps pour franchir les trois étapes T1 avec " + recette)
		print("Atelier T1 : %s, %d s -> %d s" % [recette, avant, apres])
	var mine := _neuve()
	verifier(mine.deplacer(1, "mine"), "mineur au village")
	verifier(mine.fabriquer("casque"), "casque commandé")
	mine.simuler_hors_ligne(18.0)
	var base: float = mine.revenus().mine
	verifier(mine.equiper(1, 1), "mineur équipé")
	verifier(is_equal_approx(mine.revenus().mine, base * 1.15), "casque commun : +15 % de métier")
	verifier(mine.retirer(1), "casque repris")
	verifier_egal(mine.revenus().mine, base, "effet réversible")


func test_panier_et_outil_changent_le_credit_du_trio_au_bon_poste() -> void:
	for recette: String in ["panier", "casque"]:
		var p := _neuve()
		verifier(p.fabriquer(recette), "commande payée")
		p.simuler_hors_ligne(p.atelier.recettes[recette].secondes)
		var temoin := Partie.new()
		temoin.depuis_dict(p.vers_dict())
		verifier(p.equiper(1, 1), "objet fabriqué et porté par le récolteur")
		var projet := p.prevoir_aventure()
		verifier_egal(projet.forces.combat, temoin.prevoir_aventure().forces.combat, "aucun bonus de combat")
		verifier_egal(projet.gains[3].obtenu > temoin.prevoir_aventure().gains[3].obtenu,
			recette == "panier", "le casque n'améliore pas la ferme")
		var stock: float = p.ressources.minerai
		_chronometrer(temoin, 1)
		_chronometrer(p, 1)
		verifier(p.ressources.minerai > temoin.ressources.minerai, "le stock augmente avec " + recette)
		verifier(is_equal_approx(p.ressources.minerai - stock, projet.gains[1].obtenu), "seul le gain prévu entre")


func _prix(fiche: Dictionary) -> int:
	var total := 0
	for montant: float in fiche.cout.values():
		verifier(montant > 0 and montant == int(montant), "ingrédient entier et positif")
		total += int(montant)
	return total


func test_choix_par_emplacement_et_prix_par_point_de_bonus() -> void:
	var p := _neuve()
	var recettes := p.atelier.recettes
	var choix := {}
	for place: String in Partie.Atelier.TENUE_VIDE:
		choix[place] = {}
	verifier_egal(choix.size(), 6, "six emplacements")
	verifier_egal(recettes.size(), 24, "quatre recettes par emplacement")
	var par_palier := {1: [], 2: [], 3: []}
	var places_par_palier := {1: {}, 2: {}, 3: {}}
	var effets_par_palier := {1: {}, 2: {}, 3: {}}
	var bonus_min := {1: INF, 2: INF, 3: INF}
	var bonus_max := {1: 0.0, 2: 0.0, 3: 0.0}
	var bornes_cout := {1: [6, 12], 2: [35, 65], 3: [160, 260]}
	var cartes_attendues := {1: 1, 2: 4, 3: 8}
	for id: String in recettes:
		var fiche: Dictionary = recettes[id]
		var palier := int(fiche.get("palier", 0))
		verifier(par_palier.has(palier), id + " palier 1..3")
		verifier_egal(int(fiche.get("carte_requise", 0)), cartes_attendues[palier], id + " carte requise")
		var hors_essence: Array = fiche.cout.keys().filter(func(r: String) -> bool: return not r.begins_with("essence_"))
		verifier_egal(hors_essence.size(), 2, id + " demande deux ressources")
		verifier_egal(fiche.cout.size(), 2 if palier == 1 else 3, id + " plus l'Essence de son biome en T2 et T3")
		var cout_total := _prix(fiche)
		verifier(cout_total >= bornes_cout[palier][0] and cout_total <= bornes_cout[palier][1],
			"%s coût %d dans la fourchette T%d" % [id, cout_total, palier])
		verifier(fiche.secondes >= 12 and fiche.secondes <= 60, id + " durée cohérente")
		var cle := [fiche.effet, fiche.bonus]
		verifier(not choix[fiche.emplacement].has(cle), id + " apporte un choix différent")
		choix[fiche.emplacement][cle] = true
		par_palier[palier].append(id)
		places_par_palier[palier][fiche.emplacement] = true
		effets_par_palier[palier][fiche.effet] = true
		bonus_min[palier] = minf(bonus_min[palier], float(fiche.bonus))
		bonus_max[palier] = maxf(bonus_max[palier], float(fiche.bonus))
	for place: String in choix:
		verifier_egal(choix[place].size(), 4, "quatre choix pour " + place)
	for palier: int in [1, 2, 3]:
		verifier_egal(par_palier[palier].size(), 8, "huit recettes en T%d" % palier)
		verifier_egal(places_par_palier[palier].size(), 6, "les six emplacements en T%d" % palier)
		verifier_egal(effets_par_palier[palier].size(), 6, "les six effets en T%d" % palier)
	verifier(bonus_max[1] < bonus_min[2] and bonus_max[2] < bonus_min[3], "les bonus progressent de T1 à T2 puis T3")
	verifier(choix.main.keys().any(func(c: Array) -> bool: return c[0] == "combat"), "arme de conte en main")


func test_deblocage_paliers_t1_t2_t3_selon_la_carte() -> void:
	var p := _neuve()
	for nom: String in p.ressources:
		p.ressources[nom] = 1000.0
	verifier(not p.atelier.recette_debloquee("inconnue", 10), "recette inconnue toujours verrouillée")
	verifier(not p.atelier.recette_debloquee("brassard", 0), "carte 0 refuse même T1")
	for id: String in p.atelier.recettes:
		var requise := p.atelier.carte_requise(id)
		verifier_egal(p.atelier.recette_debloquee(id, requise - 1), false, id + " verrouillée avant sa carte")
		verifier_egal(p.atelier.recette_debloquee(id, requise), true, id + " débloquée sur sa carte")
	# Carte 1 : seul T1 est commandable, T2 et T3 sont refusés sans débit.
	p.aventure.niveau_debloque = 1
	var avant := p.vers_dict()
	verifier(not p.fabriquer("plastron") and not p.fabriquer("gants"), "T2 et T3 refusés carte 1")
	verifier_egal([p.fabricables("plastron"), p.fabricables("gants")], [0, 0], "zéro fabricable quand verrouillé")
	verifier_egal(p.vers_dict(), avant, "aucun débit sur recette verrouillée")
	verifier(p.fabriquer("brassard"), "T1 acceptée carte 1")
	# Carte 3 : T2 encore verrouillée ; carte 4 : T2 débloquée, T3 encore verrouillée.
	p.aventure.niveau_debloque = 3
	verifier(not p.fabriquer("plastron"), "T2 refusée carte 3")
	p.aventure.niveau_debloque = 4
	verifier(p.fabriquer("plastron"), "T2 acceptée carte 4")
	verifier(not p.fabriquer("gants"), "T3 refusée carte 4")
	# Carte 7 : T3 encore verrouillée ; carte 8 : T3 débloquée.
	p.aventure.niveau_debloque = 7
	verifier(not p.fabriquer("gants"), "T3 refusée carte 7")
	p.aventure.niveau_debloque = 8
	verifier(p.fabriquer("gants"), "T3 acceptée carte 8")
	# Rétrocompatibilité : une pièce T3 déjà possédée sur une sauvegarde carte 1 reste intacte et équipable.
	var etat := p.vers_dict()
	etat.aventure.niveau_debloque = 1
	etat.atelier.pieces = [{"id": 10, "recette": "tablier", "qualite": 1}]
	var relue := Partie.new()
	relue.depuis_dict(etat)
	verifier_egal(relue.atelier.pieces.get(10), "tablier", "pièce T3 sauvegardée conservée carte 1")
	verifier(relue.equiper(1, 10), "pièce T3 déjà possédée reste équipable carte 1")
	verifier(not relue.fabriquer("tablier"), "mais impossible d'en commander une nouvelle carte 1")


func test_recettes_du_cou_du_dos_et_des_pieds() -> void:
	var recettes := _neuve().atelier.recettes
	var attendues := {
		"cou": {"grelot": "ferme", "foulard": "cuisine", "medaille": "combat", "collier": "atelier"},
		"dos": {"sacoche": "recolte", "cape": "combat", "hotte": "mine", "ailes": "atelier"},
		"pieds": {"bottes": "mine", "sabots": "ferme", "patins": "recolte", "chaussons": "cuisine"},
	}
	for place: String in attendues:
		for id: String in attendues[place]:
			var fiche: Dictionary = recettes.get(id, {})
			verifier_egal([fiche.get("emplacement"), fiche.get("effet")], [place, attendues[place][id]], id)


func test_chaque_recette_du_paiement_au_porteur_apres_rechargement() -> void:
	const Fantome := preload("res://scripts/croisement/equipe_fantome.gd")
	for id: String in _neuve().atelier.recettes:
		var p := _neuve()
		p.aventure.niveau_debloque = 10
		for nom: String in p.ressources:
			p.ressources[nom] = 500.0
		var fiche: Dictionary = p.atelier.recettes[id]
		var poste: String = fiche.effet
		var metier := poste in p.revenus()
		if metier:
			verifier(p.deplacer(1, poste), "poste de " + id)
		var stock := p.ressources.duplicate()
		verifier(p.fabriquer(id), "commande de " + id)
		for ressource: String in stock:
			verifier_egal(p.ressources[ressource], stock[ressource] - fiche.cout.get(ressource, 0), id + " débit " + ressource)
		p.atelier.avancer(fiche.secondes - 0.25)
		verifier(p.pieces_libres().is_empty() and not p.equiper(1, 1), id + " encore en chantier")
		verifier(p.sauvegarder(CHEMIN, 1000), id + " sur disque")
		var suite := Partie.new()
		sans_chance(suite)
		suite.charger(CHEMIN, 1000)
		verifier_egal(suite.atelier.secondes_restantes(), 0.25, id + " délai conservé")
		suite.atelier.avancer(0.25)
		verifier_egal(suite.atelier.pieces, {1: id}, id + " livré une seule fois")
		verifier_egal(suite.pieces_libres(fiche.emplacement), [1], id + " au bon emplacement")
		var mon := suite.trouver(1)
		var avant := suite.forces_aventure(mon)
		var production := suite.production_par_seconde(mon)
		var duel := Fantome.resumer(suite.creatures)
		verifier(suite.equiper(1, 1) and suite.pieces_libres().is_empty(), id + " porté")
		verifier(suite.sauvegarder(CHEMIN, 1001), "tenue enregistrée")
		p.charger(CHEMIN, 1001)
		verifier_egal([p.porteur(1), p.equipements(1)[fiche.emplacement], p.atelier.file.size()], [1, 1, 0], id + " relu")
		verifier_egal(Fantome.resumer(p.creatures), duel, id + " sans effet sur le duel")
		var apres := p.forces_aventure(p.trouver(1))
		for cle: String in avant:
			var agit := cle == poste or (poste == "recolte" and cle != "combat")
			var facteur: float = 1.0 + fiche.bonus if agit else 1.0
			verifier(is_equal_approx(apres[cle], avant[cle] * facteur), id + " aventure " + cle)
		if metier:
			verifier(production > 0 and is_equal_approx(p.production_par_seconde(p.trouver(1)),
				production * (1.0 + fiche.bonus)), id + " rendement du village")
		verifier(p.retirer(1, fiche.emplacement), id + " retrait")
		verifier_egal(p.forces_aventure(p.trouver(1)), avant, id + " bonus retiré")
		verifier_egal(p.production_par_seconde(p.trouver(1)), production, id + " rendement initial rétabli")
		verifier_egal(p.pieces_libres(), [1], id + " de retour en stock")
