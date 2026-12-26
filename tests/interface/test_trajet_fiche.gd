## « Voir la fiche » mène à la fiche détaillée depuis toutes les pages, et son retour ramène d'où l'on vient.
extends "res://tests/cas_de_test.gd"

const Souris := preload("res://tests/interface/test_village.gd")
const Panneau := Souris.Panneau
const Onglet := Panneau.Onglet


func _verifier_fiche(cas: Souris, uid: int, d_ou: String) -> void:
	var fiche := cas.panneau.fiche_mon
	verifier(fiche.detaillee.is_visible_in_tree() and not fiche.village.is_visible_in_tree(), "la fiche, pas le Village : " + d_ou)
	verifier_egal(fiche.uid, uid, "le bon Mon : " + d_ou)


func test_chaque_page_ouvre_la_fiche_et_la_retrouve() -> void:
	var cas := Souris.new()
	cas._monter()
	var vue := cas.panneau
	var uid: int = cas.p.aventuriers[0]
	for page: Onglet in [Onglet.COLLECTION, Onglet.EXPEDITION, Onglet.EQUIPE, Onglet.INVENTAIRE]:
		var nom: String = Onglet.keys()[page]
		cas._cliquer(vue._boutons_onglets[page])
		vue.ouvrir_fiche(uid)
		cas._disposer(vue)
		_verifier_fiche(cas, uid, nom)
		verifier(vue._boutons_onglets[page].button_pressed and not vue._boutons_onglets[Onglet.VILLAGE].button_pressed, "le rail garde " + nom)
		cas._cliquer(vue.fiche_mon.propriete)
		verifier(vue.onglet == page and vue._pages[page].is_visible_in_tree(), "Retour ramène à " + nom)
	vue.montrer_onglet(Onglet.EXPEDITION, true)
	vue.ouvrir_fiche(uid)
	cas._disposer(vue)
	_verifier_fiche(cas, uid, "aventure")
	vue.ouvrir_fiche(cas.p.aventuriers[1])
	cas._touche(KEY_ESCAPE)
	verifier(vue.aventure.is_visible_in_tree(), "Échap ramène au direct, même après une seconde fiche")
	cas._demonter()


func test_les_competences_reviennent_a_la_fiche_puis_a_la_page() -> void:
	var cas := Souris.new()
	cas._monter()
	var vue := cas.panneau
	var fiche := vue.fiche_mon
	cas._cliquer(vue._boutons_onglets[Onglet.EQUIPE])
	vue.ouvrir_fiche(cas.p.aventuriers[0])
	cas._disposer(vue)
	cas._cliquer(fiche.detaillee.competences)
	verifier(fiche.arbre != null and fiche.arbre.is_visible_in_tree(), "la branche s'ouvre")
	cas._cliquer(fiche.competences)
	verifier(fiche.detaillee.is_visible_in_tree(), "Retour revient à la fiche")
	cas._cliquer(fiche.propriete)
	verifier_egal(vue.onglet, Onglet.EQUIPE, "puis à Mon équipe")
	cas._cliquer(vue.mon_equipe._boutons.competences)
	verifier(fiche.arbre != null and fiche.arbre.is_visible_in_tree(), "accès direct aux compétences")
	cas._cliquer(fiche.competences)
	verifier_egal(vue.onglet, Onglet.EQUIPE, "Retour ramène à Mon équipe")
	cas._demonter()


func test_au_village_la_fiche_se_ferme_sur_le_village() -> void:
	var cas := Souris.new()
	cas._monter()
	var vue := cas.panneau
	vue.voir_au_village(cas.p.aventuriers[0])
	cas._disposer(vue)
	cas._cliquer(vue.fiche_mon.propriete)
	_verifier_fiche(cas, cas.p.aventuriers[0], "Village")
	cas._cliquer(vue.fiche_mon.propriete)
	verifier(vue.fiche_mon.village.is_visible_in_tree(), "Retour ramène au Village")
	cas._demonter()


func test_lire_une_fiche_n_ouvre_pas_le_village_avant_l_heure() -> void:
	var cas := Souris.new()
	cas._monter()
	var vue := cas.panneau
	cas.p.onglets.debuter()
	vue.montrer_onglet(Onglet.EXPEDITION, true)
	vue.ouvrir_fiche(cas.p.aventuriers[0])
	cas._disposer(vue)
	verifier("village" in cas.p.onglets.fermes, "l'onglet Village attend son étape")
	cas._cliquer(vue.fiche_mon.propriete)
	verifier(vue.aventure.is_visible_in_tree(), "retour au direct")
	cas._demonter()
