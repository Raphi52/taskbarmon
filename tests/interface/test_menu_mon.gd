## Raphaël, 2026-12-25 : « quand on click sur un mon présent dans le village ca le highlight et ouvre un menu pour
## interagir avec lui », et « les talents du mon doivent pouvoir etre consultable depuis tous les endroits ou on voit
## notre mon ». Chaque geste passe par la souris ou le clavier, jamais par une méthode du menu.
extends "res://tests/cas_de_test.gd"

const Souris := preload("res://tests/interface/test_village.gd")
const Panneau := Souris.Panneau
const Langues := Souris.Langues
const Onglet := Panneau.Onglet
const Pousse := preload("res://scripts/interface/pousse.gd")

const PORTEUR := 1


## Le Village ouvert, l'équipe d'aventure formée, deux Mons à la mine.
func _village() -> Souris:
	var cas := Souris.new()
	cas._monter()
	echecs.append_array(cas.echecs)
	for i: int in 2:
		var neuf := cas.p.ajouter_creature("ratelou", 6 + i, 0, "capture")
		verifier(cas.p.deplacer(neuf.uid, "mine"), "deux Mons à la mine")
	_onglet(cas, Onglet.VILLAGE)
	return cas


func _onglet(cas: Souris, id: int) -> void:
	cas._cliquer(cas.panneau._boutons_onglets[id])
	cas._disposer(cas.panneau)


func _mineurs(cas: Souris) -> Array:
	return cas.p.creatures.filter(func(c: Dictionary) -> bool: return c.poste == "mine").map(
		func(c: Dictionary) -> int: return c.uid)


func _ouvrier(cas: Souris, uid: int) -> Node2D:
	return cas.panneau.fiche_mon.village.paysage.ouvrier(uid)


## Vise la tête de l'ouvrier : le bas de sa silhouette peut passer derrière un voisin.
func _tete(cas: Souris, uid: int) -> Vector2:
	var cadre: Rect2 = _ouvrier(cas, uid).prise.get_global_rect()
	return cadre.position + cadre.size * Vector2(0.5, 0.3)


func _cliquer_en(cas: Souris, point: Vector2) -> void:
	cas._bouger(point)
	cas._appuyer(true)
	cas._appuyer(false)
	cas._disposer(cas.panneau)


func _ouvrir(cas: Souris, uid: int) -> void:
	_cliquer_en(cas, _tete(cas, uid))
	var menu := cas.panneau.fiche_mon.menu
	verifier(menu.is_visible_in_tree() and menu.uid == uid, "un clic sur #%d ouvre son menu" % uid)


func _droit(cas: Souris, point: Vector2) -> void:
	cas._bouger(point)
	for appui: bool in [true, false]:
		var evt := InputEventMouseButton.new()
		evt.button_index = MOUSE_BUTTON_RIGHT
		evt.pressed = appui
		evt.position = point
		evt.global_position = point
		cas.vue.push_input(evt, true)
	cas._disposer(cas.panneau)


## Clic droit sur ce contrôle → l'arbre de ce Mon, puis Retour ramène à la page de départ.
func _mene_aux_competences(cas: Souris, cible: Control, uid: int, lieu: String) -> void:
	verifier(cible.is_visible_in_tree() and uid > 0, lieu + " : un Mon à l'écran")
	var onglet := cas.panneau.onglet
	_droit(cas, cible.get_global_rect().get_center())
	_arbre_ouvert(cas, uid, lieu)
	cas._cliquer(cas.panneau.fiche_mon.competences)
	verifier(cas.panneau.fiche_mon.arbre == null, lieu + " : Retour referme l'arbre")
	verifier_egal(cas.panneau.onglet, onglet, lieu + " : Retour ramène à la page")
	cas._disposer(cas.panneau)


func _arbre_ouvert(cas: Souris, uid: int, lieu: String) -> void:
	var fiche := cas.panneau.fiche_mon
	verifier(fiche.arbre != null and fiche.arbre.is_visible_in_tree(), lieu + " : arbre ouvert")
	verifier_egal(fiche.uid, uid, lieu + " : le bon Mon")


func test_un_clic_sur_un_ouvrier_l_eclaire_et_ouvre_son_menu() -> void:
	var cas := _village()
	var fiche := cas.panneau.fiche_mon
	var menu := fiche.menu
	var mineurs := _mineurs(cas)
	verifier(not menu.visible and not menu.voile.visible, "rien d'ouvert à l'arrivée")
	cas._bouger(_tete(cas, mineurs[1]))
	verifier(_ouvrier(cas, mineurs[1])._lueur.visible and not menu.visible, "le survol l'éclaire déjà")
	_ouvrir(cas, mineurs[1])
	var mon := _ouvrier(cas, mineurs[1])
	verifier(mon._lueur.visible and mon._lueur.vive and mon.z_index == 1, "contour vif, devant la pénombre")
	verifier(menu.voile.visible and fiche.uid == mineurs[1], "la page s'éteint autour, ce Mon est choisi")
	verifier(menu.nom.text.ends_with("#%d" % mineurs[1]) and menu.etat.text.contains(Langues.texte("FICHE_NIVEAU",
		[cas.p.trouver(mineurs[1]).niveau])), "son nom et son niveau")
	verifier(menu.destinations.mine.button_pressed, "son poste reste enfoncé")
	verifier(Rect2(Vector2.ZERO, cas.panneau.size).encloses(menu.get_global_rect()), "menu entier dans le panneau")
	verifier(not menu.get_global_rect().intersects(mon.prise.get_global_rect()), "le menu ne cache pas son Mon")
	# Un autre Mon : son menu prend la place, en un seul clic.
	_cliquer_en(cas, _tete(cas, mineurs[0]))
	verifier(menu.visible and menu.uid == mineurs[0], "l'autre Mon ouvre le sien")
	verifier(not _ouvrier(cas, mineurs[1])._lueur.visible and mon.z_index == 0, "le premier s'éteint")
	cas._demonter()


func test_le_menu_se_referme_dehors_par_echap_par_sa_croix_et_en_changeant_de_page() -> void:
	var cas := _village()
	var menu := cas.panneau.fiche_mon.menu
	var uid: int = _mineurs(cas)[0]
	var avant := cas.p.vers_dict()
	_ouvrir(cas, uid)
	# Dans le ciel, puis sur une enseigne : le clic referme, sans envoyer le Mon ailleurs.
	var paysage: Rect2 = cas.panneau.fiche_mon.village.paysage.get_global_rect()
	_cliquer_en(cas, paysage.position + Vector2(6, 6))
	verifier(not menu.visible and not menu.voile.visible, "un clic ailleurs referme")
	_ouvrir(cas, uid)
	for id: String in ["cuisine", "ferme", "atelier"]:
		var enseigne: Control = cas.panneau.fiche_mon.village.cibles[id].get_node("Enseigne")
		if not enseigne.get_global_rect().intersects(menu.get_global_rect()):
			_cliquer_en(cas, enseigne.get_global_rect().get_center())
			break
	verifier(not menu.visible, "un clic sur un bâtiment referme aussi")
	_ouvrir(cas, uid)
	cas._touche(KEY_ESCAPE)
	verifier(not menu.visible and cas.panneau.is_visible_in_tree(), "Échap referme le menu, pas le panneau")
	_ouvrir(cas, uid)
	cas._cliquer(menu.fermer)
	verifier(not menu.visible, "la croix referme")
	_ouvrir(cas, uid)
	_onglet(cas, Onglet.EQUIPE)
	_onglet(cas, Onglet.VILLAGE)
	verifier(not menu.visible, "le menu ne ressort pas au retour")
	verifier_egal(cas.p.vers_dict(), avant, "refermer ne change rien à la partie")
	cas._demonter()


func test_envoyer_un_mon_annonce_l_ecart_puis_le_deplace_et_dit_le_refus() -> void:
	var cas := _village()
	var fiche := cas.panneau.fiche_mon
	var menu := fiche.menu
	var uid: int = _mineurs(cas)[0]
	var etat := {"sauvegardes": 0}
	fiche.modification.connect(func() -> void: etat.sauvegardes += 1)
	_ouvrir(cas, uid)
	verifier_egal(menu.aide.text, Langues.texte("MENU_AIDE"), "le menu dit quoi faire")
	cas._bouger(menu.destinations.ferme.get_global_rect().get_center())
	verifier(menu.aide.text.contains(Langues.ressource("recolte")) and menu.aide.text.contains("+")
		and menu.aide.text.contains("−"), "ce que gagne la ferme et perd la mine : " + menu.aide.text)
	verifier(fiche.village.lignes.ferme.taux.text.contains("→"), "l'enseigne de la ferme annonce le même écart")
	verifier_egal([cas.p.trouver(uid).poste, etat.sauvegardes], ["mine", 0], "survoler ne déplace rien")
	cas._cliquer(menu.destinations.ferme)
	verifier_egal([cas.p.trouver(uid).poste, etat.sauvegardes], ["ferme", 1], "un clic l'envoie à la ferme")
	verifier(menu.visible and menu.uid == uid and menu.destinations.ferme.button_pressed
		and not menu.destinations.mine.button_pressed, "le menu le suit à son nouveau poste")
	verifier(_ouvrier(cas, uid)._lueur.visible, "toujours éclairé")
	cas._cliquer(menu.destinations.reserve)
	verifier_egal(cas.p.trouver(uid).poste, "", "au repos")
	verifier(_ouvrier(cas, uid) == null and menu.visible, "sans place dans le paysage, le menu rejoint sa ligne")
	cas._cliquer(menu.fermer)
	# Le dernier de l'équipe d'aventure ne peut pas partir : bouton fermé et raison écrite.
	verifier(cas.p.choisir_aventuriers([PORTEUR]), "un seul aventurier")
	cas.panneau._process(Panneau.PERIODE_RESSOURCES)
	cas._cliquer(fiche._boutons[PORTEUR])
	cas._cliquer(fiche._boutons[PORTEUR].get_node("Menu"))
	verifier(menu.visible and menu.uid == PORTEUR, "les trois points ouvrent le menu d'un Mon hors du paysage")
	var refus: String = cas.p.refus_role(PORTEUR, "mine")
	verifier(refus != "" and menu.destinations.mine.disabled, "départ refusé")
	cas._bouger(menu.destinations.mine.get_global_rect().get_center())
	verifier_egal(menu.aide.text, Langues.texte(fiche.village.REFUS[refus]), "la raison du refus")
	cas._cliquer(menu.destinations.mine)
	verifier(cas.p.aventuriers.has(PORTEUR), "il reste dans l'équipe")
	cas._demonter()


func test_les_raccourcis_du_menu_ouvrent_la_bonne_page_du_bon_mon() -> void:
	var cas := _village()
	var vue := cas.panneau
	var menu := vue.fiche_mon.menu
	var uid: int = _mineurs(cas)[1]
	_ouvrir(cas, uid)
	cas._cliquer(menu.competences)
	_arbre_ouvert(cas, uid, "Compétences")
	cas._cliquer(vue.fiche_mon.competences)
	verifier(vue.fiche_mon.village.is_visible_in_tree(), "retour au Village")
	_ouvrir(cas, uid)
	cas._cliquer(menu.fiche)
	verifier(vue.fiche_mon.detaillee.is_visible_in_tree() and vue.fiche_mon.uid == uid, "sa fiche")
	cas._cliquer(vue.fiche_mon.propriete)
	_ouvrir(cas, uid)
	cas._cliquer(menu.inventaire)
	verifier_egal([vue.onglet, vue.inventaire.uid], [Onglet.INVENTAIRE, uid], "ses pièces")
	cas._demonter()


func test_glisser_un_ouvrier_le_change_de_batiment_sans_ouvrir_le_menu() -> void:
	var cas := _village()
	var village := cas.panneau.fiche_mon.village
	var uid: int = _mineurs(cas)[0]
	cas._bouger(_tete(cas, uid))
	cas._appuyer(true)
	cas._bouger(cas.souris + Vector2(26, 0), true)
	cas._bouger(village.cibles.ferme.get_global_rect().get_center(), true)
	verifier(cas.vue.gui_is_dragging() and cas.vue.gui_get_drag_data() == uid, "ce Mon suit la souris")
	cas._appuyer(false)
	cas._bouger(Vector2(5, 5))
	cas._disposer(cas.panneau)
	verifier_egal(cas.p.trouver(uid).poste, "ferme", "déposé à la ferme")
	verifier(not cas.panneau.fiche_mon.menu.visible, "aucun menu après un glissé")
	cas._demonter()


func test_clic_droit_sur_un_mon_ouvre_ses_competences_dans_chaque_page() -> void:
	var cas := _village()
	var p := cas.p
	var vue := cas.panneau
	var mineurs := _mineurs(cas)
	var village := vue.fiche_mon.village
	_mene_aux_competences(cas, _ouvrier(cas, mineurs[0]).prise, mineurs[0], "ouvrier du Village")
	_mene_aux_competences(cas, vue.fiche_mon._boutons[2], 2, "liste du Village")
	_droit(cas, village.paysage.get_global_rect().position + Vector2(6, 6))
	verifier(vue.fiche_mon.arbre == null, "le ciel n'ouvre rien")

	_onglet(cas, Onglet.EQUIPE)
	var equipe := vue.mon_equipe
	_mene_aux_competences(cas, equipe._boutons.place1, equipe.equipe[1], "place de Mon équipe")
	_mene_aux_competences(cas, equipe._boutons.candidat0, equipe._uid_candidat(0), "liste de Mon équipe")

	_onglet(cas, Onglet.INVENTAIRE)
	var inventaire := vue.inventaire
	for c: Control in inventaire._grille_mons.get_children():
		if Pousse.montre_par(c) == mineurs[1]:
			_mene_aux_competences(cas, c, mineurs[1], "Mons de l'Inventaire")
			break
	inventaire.choisir(mineurs[0])
	cas._cliquer(inventaire.competences)
	_arbre_ouvert(cas, mineurs[0], "médaillon de l'Inventaire")
	cas._cliquer(vue.fiche_mon.competences)

	_onglet(cas, Onglet.EXPEDITION)
	_mene_aux_competences(cas, vue.expedition._boutons.place0, vue.expedition.equipe[0], "place d'Expédition")

	_onglet(cas, Onglet.COLLECTION)
	var carte: Panneau.Carte = vue._grille.get_node("Carte_ratelou")
	_mene_aux_competences(cas, carte, carte.uid, "carte de la Collection")
	_mene_aux_competences(cas, vue._cadre_portrait, vue._active.uid, "portrait de la Collection")
	# Une espèce jamais eue : aucun Mon, donc aucune compétence à montrer.
	for autre: Node in vue._grille.get_children():
		if autre is Panneau.Carte and p.trouver(autre.uid).is_empty() and autre.is_visible_in_tree():
			_droit(cas, autre.get_global_rect().get_center())
			verifier(vue.fiche_mon.arbre == null, "une espèce inconnue n'ouvre rien")
			break
	cas._demonter()


func test_clic_droit_dans_le_combinateur_la_nurserie_et_medaillon_du_mon_sorti() -> void:
	var cas := _village()
	var vue := cas.panneau
	var tiers := cas.p.ajouter_creature("ratelou", 3, 0, "capture")
	_onglet(cas, Onglet.COLLECTION)
	for i: int in [1, 2]:
		cas._cliquer(vue._vues_collection[i])
		cas._disposer(vue)
		var machine: Control = vue.combinateur if i == 1 else vue.nurserie
		_droit(cas, machine.places[0].get_global_rect().get_center())
		verifier(vue.fiche_mon.arbre == null, "une place vide n'ouvre rien")
		machine.basculer(tiers.uid)
		cas._disposer(vue)
		_mene_aux_competences(cas, machine.places[0], tiers.uid, "place du combinateur" if i == 1 else "place de la nurserie")
		machine.basculer(tiers.uid)
	cas._cliquer(vue._vues_collection[1])
	for c: Dictionary in cas.p.creatures.filter(func(c: Dictionary) -> bool: return c.espece == "ratelou").slice(0, 3):
		if c.uid not in vue.combinateur.choix:
			vue.combinateur.basculer(c.uid)
	verifier(not vue.combinateur.competences.visible, "aucun médaillon avant le tirage")
	cas._cliquer(vue.combinateur.lancer)
	cas._disposer(vue)
	var sorti: int = vue.combinateur.sorti.uid
	verifier(vue.combinateur.competences.is_visible_in_tree(), "médaillon du Mon sorti")
	cas._cliquer(vue.combinateur.competences)
	_arbre_ouvert(cas, sorti, "médaillon du combinateur")
	cas._demonter()


func test_un_heros_de_l_aventure_ouvre_sa_fiche_et_ses_competences() -> void:
	var cas := _village()
	var vue := cas.panneau
	vue.montrer_onglet(Onglet.EXPEDITION, true)
	cas._disposer(vue)
	var scene := vue.aventure
	scene._process(0.0)
	var prise: Button = scene.prises[0]
	verifier(prise.is_visible_in_tree() and prise.mon.uid == cas.p.aventuriers[0], "le premier héros est là")
	cas._bouger(prise.get_global_rect().get_center())
	scene._process(0.0)
	verifier(prise._lueur.visible, "le survol l'éclaire")
	cas._cliquer(prise)
	verifier(vue.fiche_mon.detaillee.is_visible_in_tree() and vue.fiche_mon.uid == cas.p.aventuriers[0], "un clic : sa fiche")
	vue.montrer_onglet(Onglet.EXPEDITION, true)
	cas._disposer(vue)
	scene._process(0.0)
	_droit(cas, prise.get_global_rect().get_center())
	_arbre_ouvert(cas, cas.p.aventuriers[0], "héros de l'Aventure")
	cas._demonter()


## Les ouvriers portent leur récolte à tour de rôle : celui dont le menu est ouvert ne s'éloigne pas de la flèche.
func test_un_ouvrier_en_chemin_attend_devant_son_menu() -> void:
	var cas := _village()
	var paysage: Panneau.FicheMon.Village.Paysage = cas.panneau.fiche_mon.village.paysage
	var avancer := func(secondes: float) -> void:
		for i: int in ceili(secondes / paysage.CADENCE):
			paysage._process(paysage.CADENCE)
	paysage._tournees.mine.age = paysage.TOURNEE - 5.0
	avancer.call(0.5)
	var uid: int = paysage._equipes.mine.get_child(paysage._tournees.mine.rang).uid
	var mon := _ouvrier(cas, uid)
	_ouvrir(cas, uid)
	var arret := mon.position
	avancer.call(3.0)
	verifier_egal(mon.position, arret, "menu ouvert : il attend")
	cas.panneau.fiche_mon.fermer_menu()
	avancer.call(1.0)
	verifier(mon.position != arret, "menu fermé : il repart")
	cas._demonter()


func test_le_petit_nom_se_lit_au_village_et_dans_le_menu() -> void:
	var cas := _village()
	var uid: int = _mineurs(cas)[0]
	verifier(cas.p.surnommer(uid, "Grignote"), "petit nom donné")
	cas.panneau.rafraichir()
	cas._disposer(cas.panneau)
	verifier(_ouvrier(cas, uid).prise.tooltip_text.contains("Grignote"), "sur l'ouvrier")
	_ouvrir(cas, uid)
	verifier_egal(cas.panneau.fiche_mon.menu.nom.text, "Grignote #%d" % uid, "dans son menu")
	cas._demonter()


func test_menu_lisible_dans_les_trois_langues() -> void:
	var langue := TranslationServer.get_locale()
	for code: String in Langues.CODES:
		Langues.choisir(code)
		var cas := _village()
		var menu := cas.panneau.fiche_mon.menu
		_ouvrir(cas, _mineurs(cas)[0])
		for role: String in menu.destinations:
			cas._bouger(menu.destinations[role].get_global_rect().get_center())
			verifier(menu.aide.get_line_count() * menu.aide.get_line_height() <= menu.aide.size.y,
				"%s · %s : l'explication tient en deux lignes (%s)" % [code, role, menu.aide.text])
		for texte: Label in menu.find_children("*", "Label", true, false):
			if not texte.is_visible_in_tree() or texte == menu.aide:
				continue
			var police := texte.get_theme_font("font")
			var largeur := police.get_string_size(texte.text, HORIZONTAL_ALIGNMENT_LEFT, -1, texte.get_theme_font_size("font_size")).x
			verifier(largeur <= texte.size.x + 0.5 and not texte.text.contains("MENU_"),
				"%s · %s : %d px dans %d" % [code, texte.text, largeur, texte.size.x])
		for bouton: Button in menu.find_children("*", "Button", true, false):
			if bouton.text == "" or not bouton.is_visible_in_tree():
				continue
			var large := bouton.get_theme_font("font").get_string_size(bouton.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
				bouton.get_theme_font_size("font_size")).x
			verifier(large <= bouton.size.x and not bouton.text.contains("_"),
				"%s · %s : %d px dans %d" % [code, bouton.text, large, bouton.size.x])
		cas._demonter()
	Langues.choisir(langue)
