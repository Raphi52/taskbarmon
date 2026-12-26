extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const Caracteristiques := preload("res://scripts/jeu/caracteristiques.gd")


func test_potentiel_individuel_stable_borne_hors_niveau_et_variante() -> void:
	var p := Partie.new()
	DepartTrio.nouvelle(p)
	var c: Dictionary = p.trouver(3)
	var inne: Dictionary = c.potentiel.duplicate()
	verifier_egal(inne.size(), 5, "combat et quatre métiers")
	verifier(inne != p.ajouter_creature(c.espece, 1, 0, "capture").potentiel, "deux individus différents")
	var bornes := Caracteristiques.potentiel(c.uid, c.espece, {"combat": 152, "mine": -12})
	verifier_egal([bornes.combat, bornes.mine], [100, 0], "limites")
	var base: Dictionary = p.stats(c)
	c.variante = 3
	verifier_egal(p.stats(c), base, "ni la couleur ni la rareté ne changent les forces")
	c.niveau += 1
	var grand: Dictionary = p.stats(c)
	c.stade = 2
	var evolue: Dictionary = p.stats(c)
	for cle: String in Caracteristiques.APTITUDES:
		verifier(inne[cle] >= 0 and inne[cle] <= 100, "potentiel borné pour %s" % cle)
		verifier(base[cle] < grand[cle] and grand[cle] < evolue[cle], "niveau et stade améliorent %s" % cle)
	verifier_egal(c.potentiel, inne, "le potentiel ne monte pas avec le niveau")


## La production ne lit que l'aptitude de son poste et le passif de métier : les mêmes chiffres que la fiche complète.
func test_la_lecture_courte_de_la_production_vaut_la_fiche_complete() -> void:
	var p := Partie.new()
	DepartTrio.nouvelle(p)
	var piece := 1
	for espece: String in p.especes:
		for niveau: int in [1, 30]:
			var c: Dictionary = p.trouver(p.ajouter_creature(espece, niveau, 0, "capture").uid)
			c.boss = niveau == 30
			for recette: String in p.atelier.recettes:
				p.atelier._livrer(piece, recette, piece % 5)
				c.equipements[p.atelier.emplacement(piece)] = piece
				piece += 1
				if piece % 7 == 0:
					break
			var fiche: Dictionary = p.stats(c)
			for cle: String in Caracteristiques.APTITUDES:
				verifier_egal(p._stat(c, cle), fiche[cle], "%s %d, %s" % [espece, niveau, cle])
			var bonus: Dictionary = p.competences.bonus(c)
			for effet: String in ["force", "recolte", "riposte", "xp", "metier"]:
				verifier_egal(p.competences.passif(c, effet), bonus[effet], "%s %d, passif %s" % [espece, niveau, effet])


func _premier_coup(combat: int, mine: int, etape: int) -> int:
	var p := Partie.new()
	DepartTrio.nouvelle(p)
	var membre: Dictionary = p.trouver(3)
	membre.potentiel.combat = combat
	membre.potentiel.mine = mine
	p.aventure.depuis_dict({"etape": etape})
	var total: int = p.aventure.restant
	p.avancer(p.aventure.secondes_par_coup, true)
	return total - p.aventure.restant


func test_le_combat_et_la_recolte_sont_independants_dans_la_partie() -> void:
	var combat := _premier_coup(0, 0, 0)
	var mine := _premier_coup(0, 0, 1)
	verifier(combat > 0 and mine > 0, "deux jauges entamées")
	verifier(_premier_coup(100, 0, 0) > combat, "le combat augmente les dégâts")
	verifier_egal(_premier_coup(0, 100, 0), combat, "la mine n'augmente pas les dégâts")
	verifier(_premier_coup(0, 100, 1) > mine, "la mine accélère la récolte de minerai")
	verifier_egal(_premier_coup(100, 0, 1), mine, "le combat n'accélère pas la mine")


func test_la_progression_change_le_vrai_gain_sans_modifier_les_duels_par_la_priorite() -> void:
	var p := Partie.new()
	DepartTrio.nouvelle(p)
	var base: int = p.prevoir_aventure().gains[1].obtenu
	var mineur := p.trouver(1)
	p.gagner_xp(mineur, p.xp_pour_niveau(1) + p.xp_pour_niveau(2))
	var projet := p.prevoir_aventure()
	p.avancer(12.0, true)
	verifier(p.aventure.dernier_gain.credite > base, "le même gisement paie davantage au niveau 3")
	verifier_egal(p.ressources.minerai, 1.0 + projet.gains[1].obtenu, "gain prévu et prise du premier ennemi")
	var equipe := preload("res://scripts/croisement/equipe_fantome.gd")
	var duel := equipe.resumer(p.creatures)
	var stats := p.stats(mineur)
	verifier(p.choisir_priorite(1, "combat"), "changement en cours de partie")
	verifier_egal([equipe.resumer(p.creatures), p.stats(mineur)], [duel, stats], "ni avantage en duel ni au village")
	verifier(p.forces_aventure(mineur).mine < stats.mine and p.forces_aventure(mineur).mine > 0,
		"le combattant conserve une part de sa mine")
