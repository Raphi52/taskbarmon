extends "res://tests/cas_de_test.gd"

const Partie := preload("res://scripts/jeu/partie.gd")


const CHEMIN := "user://tests/atelier-lot3.json"


func _neuve() -> Partie:
	var p := Partie.new()
	sans_chance(p)
	p.hasard.seed = 35
	p.nouvelle()
	for id: String in p.ressources:
		p.ressources[id] = 100.0
	return p


func test_commande_atomique_et_file_bornee() -> void:
	var p := _neuve()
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
	verifier_egal(p.atelier.pieces, {1: "brassard"}, "seul le premier existe")
	verifier(p.equiper(1, 1) and not p.equiper(2, 1), "une seule attribution")
	verifier(not p.equiper(42, 1) and not p.retirer(2), "porteurs contrôlés")
	verifier(p.retirer(1) and p.equiper(2, 1), "retrait puis réattribution")
	p.avancer(48.0, true)
	verifier_egal(p.atelier.pieces.size(), 5, "une pièce par commande")
	verifier(not p.equiper(2, 3), "deux brassards ne peuvent pas occuper le corps")
	for valeur: float in p.ressources.values():
		verifier(valeur >= 0.0, "stocks positifs")


func test_reprise_file_avec_fractions_et_rattrapage() -> void:
	var p := _neuve()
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
	verifier_egal(suite.atelier.pieces, {1: "brassard", 2: "casque"}, "ordre de fabrication")
	suite.avancer(14.5, true)
	verifier_egal(suite.atelier.pieces.size(), 3, "dernière pièce au bon instant")
	var etat := p.vers_dict()
	etat.creatures[0].equipements.corps = 1
	etat.atelier.file.append(etat.atelier.file[0].duplicate())
	etat.atelier.file[0].reste = 30000 * p.atelier.UNITES_PAR_SECONDE
	suite.depuis_dict(etat)
	verifier_egal(suite.creatures.filter(func(c: Dictionary) -> bool: return c.equipements.corps == 1).size(), 1, "double porteur écarté")
	verifier_egal(suite.atelier.file.size(), 2, "commande en double écartée")
	suite.simuler_hors_ligne(86400.0)
	verifier_egal(suite.atelier.secondes_restantes(), 1200.0, "file plafonnée à huit heures")


func _chronometrer(p: Partie, etape: int) -> int:
	p.aventure.depuis_dict({"etape": etape})
	var secondes := 0
	while p.aventure.etape == etape and secondes < 60:
		p.avancer(1.0, true)
		secondes += 1
	return secondes


func test_effet_mesure_du_combat_de_la_recolte_et_du_metier() -> void:
	for etape: int in [0, 1]:
		var p := _neuve()
		verifier(p.choisir_aventuriers([3]), "mesure individuelle")
		verifier(p.choisir_priorite(3, "combat" if etape == 0 else "recolte"), "priorité de l'objet")
		var recette := "brassard" if etape == 0 else "panier"
		verifier(p.fabriquer(recette), "pièce payée")
		p.simuler_hors_ligne(p.atelier.recettes[recette].secondes)
		var temoin := Partie.new()
		temoin.depuis_dict(p.vers_dict())
		var avant := _chronometrer(temoin, etape)
		verifier(p.equiper(3, 1), "pièce portée en aventure")
		var apres := _chronometrer(p, etape)
		verifier(apres < avant, "étape plus rapide")
		print("Atelier : %s, %d s -> %d s" % [recette, avant, apres])
	var mine := _neuve()
	verifier(mine.deplacer(1, "mine"), "mineur au village")
	verifier(mine.fabriquer("casque"), "casque commandé")
	mine.simuler_hors_ligne(18.0)
	var base: float = mine.revenus().mine
	verifier(mine.equiper(1, 1), "mineur équipé")
	verifier(is_equal_approx(mine.revenus().mine, base * 1.5), "bonus de métier")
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
	var recettes := _neuve().atelier.recettes
	var temoins := {"combat": "brassard", "recolte": "panier", "mine": "casque",
		"ferme": "gants", "atelier": "tablier", "cuisine": "toque"}
	var choix := {}
	for place: String in Partie.Atelier.TENUE_VIDE:
		choix[place] = {}
	verifier_egal(choix.size(), 6, "six emplacements")
	verifier_egal(recettes.size(), 24, "quatre recettes par emplacement")
	for id: String in recettes:
		var fiche: Dictionary = recettes[id]
		verifier_egal(fiche.cout.size(), 2, id + " demande deux ressources")
		verifier(fiche.secondes >= 12 and fiche.secondes <= 24, id + " dans les délais d'origine")
		var cle := [fiche.effet, fiche.bonus]
		verifier(not choix[fiche.emplacement].has(cle), id + " apporte un choix différent")
		choix[fiche.emplacement][cle] = true
		var origine: Dictionary = recettes[temoins[fiche.effet]]
		if id == temoins[fiche.effet]:
			continue
		var rapport: float = fiche.bonus / origine.bonus
		verifier(rapport >= 0.75 and rapport <= 1.0, id + " ne supplante pas la pièce de départ")
		var prix := float(_prix(fiche)) / _prix(origine) / rapport
		verifier(prix >= 1.0 and prix <= 1.25, id + " prix par point comparable")
		if fiche.emplacement == origine.emplacement:
			verifier(_prix(fiche) < _prix(origine) and fiche.secondes < origine.secondes,
				id + " coûte moins cher et sort plus tôt en échange du bonus réduit")
	for place: String in choix:
		verifier_egal(choix[place].size(), 4, "quatre choix pour " + place)
	verifier(choix.main.keys().any(func(c: Array) -> bool: return c[0] == "combat"), "arme de conte en main")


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
