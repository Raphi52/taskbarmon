extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const CHEMIN := "user://tests/tenue-six-pieces.json"
const EMPLACEMENTS := {"panier": "main", "gants": "main", "brassard": "corps",
	"tablier": "corps", "casque": "tete", "toque": "tete"}


func _neuve() -> Partie:
	var p := Partie.new()
	sans_chance(p)
	p.butin_actif = false # Une pièce trouvée en combat remplacerait une pièce comptée (1 essai sur 1 700).
	p.hasard.seed = 35
	DepartTrio.nouvelle(p)
	p.aventure.niveau_debloque = 10
	for id: String in p.ressources:
		p.ressources[id] = 1000.0
	return p


func _atelier() -> Partie:
	var p := _neuve()
	for nom: String in ["panier", "brassard", "casque", "gants", "toque"]:
		verifier(p.fabriquer(nom), "commande de " + nom)
	p.avancer(93.25, false)
	return p


func _minerai_du_premier_filon(p: Partie) -> float:
	var gains: Array = p.prevoir_aventure().gains
	# Le premier combat rapporte déjà du minerai. Mesurer seulement le filon qui suit.
	p.avancer(gains[0].seconde, true)
	var stock: float = p.ressources.minerai
	p.avancer(gains[1].seconde - gains[0].seconde, true)
	var gain := Partie._quantite(p.ressources.minerai - stock)
	verifier_egal(gain, gains[1].obtenu, "le minerai prévu est crédité au trio")
	return gain


func test_quatre_legendaires_de_cuisine_du_neuf_au_plus_quinze() -> void:
	var p := _neuve()
	var mon := p.ajouter_creature("baobo", 1, 0, "capture")
	var base: float = p.revenus().cuisine
	var pieces: Array[int] = []
	for nom: String in ["toque", "cuirasse", "foulard", "chaussons"]:
		var id := p.atelier.ajouter_piece(nom, 4)
		verifier(p.equiper(mon.uid, id), "légendaire portée " + nom)
		pieces.append(id)
	var neuf := p.atelier.facteur(mon, "cuisine")
	var avec: float = p.revenus().cuisine
	for ressource: String in p.ressources:
		p.crediter(ressource, p.plafond_ressource(ressource))
	for id: int in pieces:
		for rang: int in 15:
			verifier(p.affuter(id), "affûtage payé +%d de %s" % [rang + 1, p.atelier.pieces[id]])
	var affute := p.atelier.facteur(mon, "cuisine")
	var maximum: float = p.revenus().cuisine
	print("Cuisine 4 légendaires : sans %.3f, +0 %.3f (×%.2f), +15 %.3f (×%.2f) plats/h" %
		[base, avec, neuf, maximum, affute])
	verifier(neuf >= 2.0 and neuf <= 4.0 and affute > neuf and affute <= 6.0,
		"quatre légendaires : ×2 à ×4 neuves et au plus ×6 à +15")
	verifier(absf(avec / base - neuf) < 0.002 and absf(maximum / base - affute) < 0.002,
		"rendements appliqués au cuisinier à l'arrondi du débit par seconde près")
	verifier_egal(p.atelier.facteur(mon, "mine"), 1.0, "aucun gain hors spécialité")
	var relue := Partie.new()
	relue.depuis_dict(JSON.parse_string(JSON.stringify(p.vers_dict())))
	verifier_egal(relue.equipements(mon.uid), p.equipements(mon.uid), "les quatre objets restent portés")
	verifier_egal(relue.revenus().cuisine, maximum, "qualités et affûtages conservés")


func test_six_pieces_fabriquees_portees_et_relues_sur_le_meme_mon() -> void:
	var p := _neuve()
	var tenue := {"main": 1, "corps": 2, "tete": 3, "cou": 4, "dos": 5, "pieds": 6}
	verifier_egal(p.equipements(1).keys(), tenue.keys(), "six places dans l'ordre historique puis cou, dos, pieds")
	for nom: String in ["panier", "brassard", "casque", "grelot", "sacoche", "bottes", "cape"]:
		var commande := p.fabriquer(nom)
		verifier(commande, "commande de " + nom)
		if not commande:
			return
		p.avancer(p.atelier.recettes[nom].secondes, false)
	verifier(p.choisir_priorite(1, "recolte"), "priorité à la récolte")
	var base := p.forces_aventure(p.trouver(1))
	for id: int in tenue.values():
		verifier(p.equiper(1, id), "pièce %d portée" % id)
	verifier_egal(p.equipements(1), tenue, "six pièces distinctes sur le premier Mon")
	var forces := p.forces_aventure(p.trouver(1))
	# Panier et sacoche s'additionnent, de même que casque et bottes. Le métier reste distinct.
	var recolte := 1.0 + p.atelier.bonus_piece(1) + p.atelier.bonus_piece(5)
	var mine := 1.0 + p.atelier.bonus_piece(3) + p.atelier.bonus_piece(6)
	verifier(is_equal_approx(forces.mine, base.mine * recolte * mine), "casque et bottes à la mine")
	verifier(is_equal_approx(forces.ferme, base.ferme * recolte * (1.0 + p.atelier.bonus_piece(4))), "grelot à la ferme")
	verifier(is_equal_approx(forces.combat, base.combat * (1.0 + p.atelier.bonus_piece(2))), "seul le brassard renforce le combat")
	verifier(p.sauvegarder(CHEMIN, 1000), "tenue complète sur disque")
	var suite := Partie.new()
	suite.butin_actif = false
	suite.charger(CHEMIN, 1000)
	verifier_egal(suite.equipements(1), tenue, "les six numéros restent à leur place")
	verifier_egal(suite.forces_aventure(suite.trouver(1)), forces, "mêmes bonus après relecture")
	var avant := suite.vers_dict()
	verifier(not suite.equiper(2, 5, true), "la sacoche ne peut pas servir deux fois")
	verifier(not suite.equiper(1, 7), "pas de remplacement implicite au dos")
	verifier_egal(suite.vers_dict(), avant, "aucun changement après les refus")
	verifier(suite.equiper(1, 7, true), "la cape remplace la sacoche")
	verifier_egal(suite.equipements(1), {"main": 1, "corps": 2, "tete": 3, "cou": 4, "dos": 7, "pieds": 6},
		"seul le dos change")
	verifier_egal(suite.pieces_libres(), [5], "seule la sacoche rejoint le sac")
	var avec_cape := suite.forces_aventure(suite.trouver(1))
	verifier(is_equal_approx(avec_cape.mine, base.mine * mine * (1.0 + p.atelier.bonus_piece(1))), "bonus de la sacoche retiré")
	verifier(is_equal_approx(avec_cape.combat, forces.combat + base.combat * p.atelier.bonus_piece(7)),
		"la cape ajoute sa part du combat de base")
	for place: String in tenue:
		verifier(suite.retirer(1, place), "retrait de " + place)
	verifier_egal(suite.forces_aventure(suite.trouver(1)), base, "tous les bonus ont disparu")
	var avec_tenue := _minerai_du_premier_filon(p)
	var sans_tenue := _minerai_du_premier_filon(suite)
	verifier(avec_tenue > sans_tenue, "le trio gagne plus de minerai avec les six pièces qu'après leur retrait")
	print("Premier filon avec six pièces %s, après retrait %s" % [avec_tenue, sans_tenue])
	verifier_egal(suite.equiper_au_mieux(1), 6, "six places améliorées")
	verifier_egal(suite.equipements(1), tenue, "le récolteur préfère la sacoche à la cape")
	verifier_egal(suite.equiper_au_mieux(1), 0, "aucun changement au deuxième passage")


func test_prix_du_lot_avec_enchainement_budget_et_exclusions() -> void:
	for budget: float in [0.0, 5.5, 100.0]:
		var p := _neuve()
		# Onze brassards libres : oublier une seule exclusion autoriserait une quatrième fusion commune.
		for id: int in range(1, 14):
			p.atelier._livrer(id, "brassard", 0)
		verifier(p.equiper(1, 1), "premier brassard équipé")
		p.verrouiller([2], true)
		p.ressources.minerai = budget
		var avant := p.ressources.duplicate()
		var sac := p.atelier.vers_dict().duplicate(true)
		var nombre := 4 if budget == 100.0 else (2 if budget > 0 else 0)
		verifier_egal(p.fusions_possibles(), nombre, "trois communes puis une peu commune si le budget suffit")
		verifier(p.has_method("prevoir_fusions"), "le calcul doit aussi fournir le coût avant le clic")
		if not p.has_method("prevoir_fusions"):
			return
		var lot: Dictionary = p.call("prevoir_fusions")
		verifier_egal([lot.nombre, p.ressources, p.atelier.vers_dict()], [nombre, avant, sac], "prévoir ne consomme rien")
		verifier_egal(p.fusionner_tout(), nombre, "nombre de fusions payé")
		for cle: String in avant:
			verifier_egal(avant[cle] - p.ressources[cle], float(lot.cout.get(cle, 0)), "débit annoncé " + cle)
		verifier_egal([p.porteur(1), p.atelier.verrous.has(2), p.atelier.rang(1), p.atelier.rang(2)],
			[1, true, 0, 0], "ni la pièce portée ni la pièce protégée ne changent")


func test_trois_pieces_compatibles_sur_le_meme_mon() -> void:
	var p := _atelier()
	for nom: String in EMPLACEMENTS:
		verifier_egal(p.atelier.recettes[nom].get("emplacement"), EMPLACEMENTS[nom], nom)
	for id: int in [1, 2, 3]:
		verifier(p.equiper(1, id), "pièce %d sur le premier Mon" % id)
	verifier_egal([p.porteur(1), p.porteur(2), p.porteur(3)], [1, 1, 1], "les trois pièces restent portées")
	verifier(not p.equiper(1, 4) and not p.equiper(2, 1), "ni écrasement implicite ni double attribution")


func test_remplacement_atomique_et_retrait_cible() -> void:
	var p := _atelier()
	for id: int in [1, 2, 3]:
		verifier(p.equiper(1, id), "premier Mon équipé")
	verifier_egal(p.pieces_libres("main"), [4], "seuls les gants sont disponibles")
	verifier(p.equiper(2, 4), "les gants passent au voisin")
	var avant := p.vers_dict()
	verifier(not p.equiper(1, 4, true) and not p.equiper(1, 1, true), "pièces occupées")
	verifier(not p.equiper(1, 5, true) and not p.equiper(1, 99, true), "toque en chantier ou pièce absente")
	verifier(not p.retirer(1) and not p.retirer(1, "__inconnu__") and not p.retirer(2, "corps"),
		"retrait ambigu, inconnu ou vide")
	var copie := p.equipements(1)
	copie.main = 0
	verifier_egal(p.vers_dict(), avant, "aucun effet des refus ni de la modification de la copie")
	verifier(p.retirer(2, "main") and p.equiper(1, 4, true), "échange explicite du panier contre les gants")
	verifier_egal(p.equipements(1), {"main": 4, "corps": 2, "tete": 3, "cou": 0, "dos": 0, "pieds": 0},
		"une seule place change")
	verifier_egal(p.pieces_libres(), [1], "panier rendu une seule fois")
	verifier(p.retirer(1, "tete") and p.equiper(2, 3), "casque réattribué")
	verifier_egal(p.equipements(1), {"main": 4, "corps": 2, "tete": 0, "cou": 0, "dos": 0, "pieds": 0},
		"seule la tête est découverte")
	verifier_egal(p.porteurs(), {4: 1, 2: 1, 3: 2}, "trois pièces attribuées et une libre")


func test_migration_des_six_recettes_et_rejet_des_pieces_invalides() -> void:
	var p := _atelier()
	verifier(p.fabriquer("tablier"), "sixième recette")
	p.avancer(80, false)
	for id: int in p.atelier.pieces:
		var etat := p.vers_dict()
		etat.creatures[0].erase("equipements")
		etat.creatures[0].equipement = id
		etat.creatures[1].equipements[EMPLACEMENTS[p.atelier.pieces[id]]] = id
		var relue := Partie.new()
		relue.depuis_dict(etat)
		verifier_egal(relue.equipements(1)[EMPLACEMENTS[p.atelier.pieces[id]]], id, "migration de " + p.atelier.pieces[id])
		verifier_egal(relue.equipements(2), Partie.Atelier.TENUE_VIDE, "doublon local écarté")
	var invalide := p.vers_dict()
	invalide.creatures[0].equipements = {"main": 3, "corps": 2.5, "tete": 999, "__inconnu__": 1}
	invalide.creatures[1].equipements = {"main": 4, "tete": 4}
	p.depuis_dict(invalide)
	verifier_egal(p.equipements(1), Partie.Atelier.TENUE_VIDE, "place, précision et stock contrôlés")
	verifier_egal(p.equipements(2), {"main": 4, "corps": 0, "tete": 0, "cou": 0, "dos": 0, "pieds": 0},
		"seule l'affectation valide subsiste")
	verifier_egal(p.pieces_libres(), [1, 2, 3, 5, 6], "les refus ne détruisent aucun objet")


func test_panier_et_casque_ensemble_en_prevision_et_sur_le_terrain() -> void:
	var p := _atelier()
	verifier(p.choisir_aventuriers([1]) and p.choisir_priorite(1, "recolte"), "un seul récolteur")
	var mon := p.trouver(1)
	var base := p.forces_aventure(mon)
	for id: int in [1, 2, 3]:
		verifier(p.equiper(1, id), "tenue complète")
	var projet := p.prevoir_aventure()
	verifier(is_equal_approx(projet.forces.mine, base.mine * 1.15 * 1.14), "mine et panier")
	verifier(is_equal_approx(projet.forces.ferme, base.ferme * 1.14), "le casque ne renforce pas la ferme")
	verifier(is_equal_approx(projet.forces.combat, base.combat * 1.15), "le brassard seul renforce le combat")
	verifier_egal(p.prevoir_cartes().cartes[1].gains, projet.gains, "même prévision sur la carte et dans l'équipe")
	var village := p.prevoir_aventure([2, 3])
	verifier(p.retirer(1, "main"), "retirer le panier")
	verifier_egal(p.prevoir_aventure([2, 3]).revenus, village.revenus, "le panier ne renforce pas le village")
	verifier(p.equiper(1, 1), "remettre le panier")
	p.avancer(projet.gains[1].seconde, true)
	verifier_egal([p.aventure.etape, p.aventure.dernier_gain.obtenu], [2, projet.gains[1].obtenu],
		"récolte et durée prévues pour le premier filon")
