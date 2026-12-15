extends "res://tests/cas_de_test.gd"

const Partie := preload("res://scripts/jeu/partie.gd")


const CHEMIN := "user://tests/atelier-lot3.json"


func _neuve() -> Partie:
	var p := Partie.new()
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
