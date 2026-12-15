extends "res://tests/cas_de_test.gd"

const Partie := preload("res://scripts/jeu/partie.gd")
const EMPLACEMENTS := {"panier": "main", "gants": "main", "brassard": "corps",
	"tablier": "corps", "casque": "tete", "toque": "tete"}


func _atelier() -> Partie:
	var p := Partie.new()
	sans_chance(p)
	p.hasard.seed = 35
	p.nouvelle()
	for id: String in p.ressources:
		p.ressources[id] = 100.0
	for nom: String in ["panier", "brassard", "casque", "gants", "toque"]:
		verifier(p.fabriquer(nom), "commande de " + nom)
	p.avancer(66.25, false)
	return p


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
	verifier(not p.retirer(1) and not p.retirer(1, "dos") and not p.retirer(2, "corps"), "retrait ambigu ou vide")
	var copie := p.equipements(1)
	copie.main = 0
	verifier_egal(p.vers_dict(), avant, "aucun effet des refus ni de la modification de la copie")
	verifier(p.retirer(2, "main") and p.equiper(1, 4, true), "échange explicite du panier contre les gants")
	verifier_egal(p.equipements(1), {"main": 4, "corps": 2, "tete": 3}, "une seule place change")
	verifier_egal(p.pieces_libres(), [1], "panier rendu une seule fois")
	verifier(p.retirer(1, "tete") and p.equiper(2, 3), "casque réattribué")
	verifier_egal(p.equipements(1), {"main": 4, "corps": 2, "tete": 0}, "seule la tête est découverte")
	verifier_egal(p.porteurs(), {4: 1, 2: 1, 3: 2}, "trois pièces attribuées et une libre")


func test_migration_des_six_recettes_et_rejet_des_pieces_invalides() -> void:
	var p := _atelier()
	verifier(p.fabriquer("tablier"), "sixième recette")
	p.avancer(45, false)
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
	invalide.creatures[0].equipements = {"main": 3, "corps": 2.5, "tete": 999, "dos": 1}
	invalide.creatures[1].equipements = {"main": 4, "tete": 4}
	p.depuis_dict(invalide)
	verifier_egal(p.equipements(1), Partie.Atelier.TENUE_VIDE, "place, précision et stock contrôlés")
	verifier_egal(p.equipements(2), {"main": 4, "corps": 0, "tete": 0}, "seule l'affectation valide subsiste")
	verifier_egal(p.pieces_libres(), [1, 2, 3, 5, 6], "les refus ne détruisent aucun objet")


func test_panier_et_casque_ensemble_en_prevision_et_sur_le_terrain() -> void:
	var p := _atelier()
	verifier(p.choisir_aventuriers([1]) and p.choisir_priorite(1, "recolte"), "un seul récolteur")
	var mon := p.trouver(1)
	var base := p.forces_aventure(mon)
	for id: int in [1, 2, 3]:
		verifier(p.equiper(1, id), "tenue complète")
	var projet := p.prevoir_aventure()
	verifier(is_equal_approx(projet.forces.mine, base.mine * 1.5 * 1.6), "mine et panier")
	verifier(is_equal_approx(projet.forces.ferme, base.ferme * 1.6), "le casque ne renforce pas la ferme")
	verifier(is_equal_approx(projet.forces.combat, base.combat * 1.5), "le brassard seul renforce le combat")
	verifier_egal(p.prevoir_cartes().cartes[1].gains, projet.gains, "même prévision sur la carte et dans l'équipe")
	var village := p.prevoir_aventure([2, 3])
	verifier(p.retirer(1, "main"), "retirer le panier")
	verifier_egal(p.prevoir_aventure([2, 3]).revenus, village.revenus, "le panier ne renforce pas le village")
	verifier(p.equiper(1, 1), "remettre le panier")
	p.avancer(projet.gains[1].seconde, true)
	verifier_egal([p.aventure.etape, p.aventure.dernier_gain.obtenu], [2, projet.gains[1].obtenu],
		"récolte et durée prévues pour le premier filon")
