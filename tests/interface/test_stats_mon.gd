## À droite de Mon équipe : les cinq forces du Mon choisi, au-dessus de son équipement.
extends "res://tests/cas_de_test.gd"

const Fabrication := preload("res://tests/interface/test_fabrication.gd")
const Souris := preload("res://tests/interface/test_village.gd")
const Panneau := Souris.Panneau
const Langues := Panneau.Langues
const CLES := Panneau.Partie.Caracteristiques.APTITUDES

var cas: Souris
var equipe: Panneau.MonEquipe


func _ouvrir() -> void:
	cas = Souris.new()
	cas._monter()
	cas.p.atelier.pieces = {1: "maillet", 2: "panier"}
	cas._cliquer(cas.panneau._boutons_onglets[Panneau.Onglet.EQUIPE])
	equipe = cas.panneau.mon_equipe


func _affichees() -> Array:
	return CLES.map(func(cle: String) -> String: return equipe._forces_detail[cle].valeur.text)


func _attendues(uid: int, role: String) -> Array:
	var forces := cas.p.forces_aventure(cas.p.trouver(uid), role)
	return CLES.map(func(cle: String) -> String: return Langues.nombre(forces[cle], 1))


func test_les_stats_suivent_le_mon_choisi_et_son_role() -> void:
	var langue := TranslationServer.get_locale()
	Langues.choisir("fr")
	_ouvrir()
	for i: int in 3:
		cas._cliquer(equipe._boutons["place%d" % i])
		var uid: int = cas.p.aventuriers[i]
		verifier(equipe._forces_detail.cuisine.ligne.is_visible_in_tree() and equipe.tenue.is_visible_in_tree(), "stats et équipement ensemble")
		verifier_egal(_affichees(), _attendues(uid, cas.p.trouver(uid).priorite), "stats du Mon %d" % uid)
	cas._cliquer(equipe._boutons.combat)
	var combat := _affichees()
	verifier_egal(equipe._forces_detail.combat.baisse.text, "", "rien de retiré au combattant")
	verifier_egal(equipe._forces_detail.mine.baisse.text, "(−75%)", "ce que le rôle retire est écrit")
	cas._cliquer(equipe._boutons.recolte)
	verifier(_affichees() != combat, "le rôle essayé change les stats avant d'être appliqué")
	verifier_egal(_affichees(), _attendues(equipe.uid, "recolte"), "stats du rôle essayé")
	verifier_egal(equipe._forces_detail.combat.baisse.text, "(−60%)", "baisse du récolteur")
	cas._cliquer(equipe._boutons.annuler)
	cas._cliquer(equipe._boutons.candidat0)
	verifier(not cas.p.aventuriers.has(equipe.uid), "un Mon du village")
	verifier_egal(_affichees(), _attendues(equipe.uid, cas.p.trouver(equipe.uid).priorite), "stats d'un Mon du village")
	cas._cliquer(equipe._boutons.place2)
	cas._cliquer(equipe._boutons.composer)
	verifier(equipe.uid == 0 and not equipe._forces_detail.combat.ligne.is_visible_in_tree(), "aucune stat sur une place libre")
	cas._demonter()
	TranslationServer.set_locale(langue)


func test_les_stats_comptent_l_equipement_et_nomment_les_pieces() -> void:
	var langue := TranslationServer.get_locale()
	Langues.choisir("fr")
	_ouvrir()
	cas._cliquer(equipe._boutons.place1)
	var uid: int = equipe.uid
	var lignes: Dictionary = equipe._forces_detail
	var nues := _affichees()
	verifier(not lignes.combat.ligne.tooltip_text.contains("\n"), "sans pièce, seul le potentiel")
	verifier(cas.p.equiper(uid, 1), "maillet porté")
	equipe.actualiser()
	var armees := _affichees()
	verifier(armees[0] != nues[0] and armees.slice(1) == nues.slice(1), "le maillet ne renforce que le combat")
	verifier(lignes.combat.ligne.tooltip_text.contains("Maillet-gland · "), "pièce nommée : " + lignes.combat.ligne.tooltip_text)
	verifier(lignes.combat.valeur.get_theme_color("font_color") != lignes.mine.valeur.get_theme_color("font_color"),
		"une stat renforcée se repère")
	verifier(cas.p.donner(uid, 2), "panier à la place du maillet")
	equipe.actualiser()
	var recolte := _affichees()
	verifier_egal(recolte[0], nues[0], "le combat redescend")
	for i: int in range(1, CLES.size()):
		verifier(recolte[i] != nues[i], "le panier renforce " + CLES[i])
		verifier(lignes[CLES[i]].ligne.tooltip_text.contains("Panier"), "panier nommé sur " + CLES[i])
	cas._demonter()
	TranslationServer.set_locale(langue)


func test_la_colonne_de_droite_tient_dans_les_trois_langues() -> void:
	var langue := TranslationServer.get_locale()
	_ouvrir()
	for c: Dictionary in cas.p.creatures:
		c.niveau = 100
		c.stade = 2
		c.potentiel = {"combat": 100, "mine": 100, "ferme": 100, "atelier": 100, "cuisine": 100}
	for code: String in Langues.CODES:
		Langues.choisir(code)
		for role: String in ["combat", "recolte"]:
			cas._cliquer(equipe._boutons.place0)
			cas._cliquer(equipe._boutons[role])
			var voisins: Array = equipe.tenue.emplacements.values() + [equipe._boutons.combat, equipe._boutons.recolte,
				equipe._boutons.fiche, equipe._boutons.competences]
			for cle: String in CLES:
				var ligne: Dictionary = equipe._forces_detail[cle]
				var cadre: Rect2 = ligne.ligne.get_global_rect()
				verifier_egal(Fabrication.debordements(ligne.ligne), [] as Array[String], "%s %s %s" % [cle, code, role])
				verifier(equipe._carte_detail.get_global_rect().encloses(cadre), "ligne dans la carte " + cle)
				for voisin: Control in voisins:
					verifier(not cadre.intersects(voisin.get_global_rect()), "%s à l'écart de %s en %s" % [cle, voisin.name, code])
				for texte: String in ["nom", "valeur", "baisse"]:
					var l: Label = ligne[texte]
					verifier(l.get_theme_font_size("font_size") >= 11 and l.get_minimum_size().x <= l.size.x + 0.5,
						"%s entier et lisible en %s : %s" % [cle, code, l.text])
			for place: Control in equipe.tenue.emplacements.values():
				verifier(equipe._carte_detail.get_global_rect().encloses(place.get_global_rect()), "pièce dans la carte")
	cas._demonter()
	TranslationServer.set_locale(langue)
