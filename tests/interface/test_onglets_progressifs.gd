## Les onglets s'ouvrent un à un pendant une partie neuve (scripts/jeu/onglets.gd), annoncés par la pancarte
## (scripts/interface/pancarte.gd). Une partie d'avant cette règle garde tous ses onglets.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Souris := preload("res://tests/interface/test_village.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Partie := Panneau.Partie
const Jeu := Panneau.Jeu
const Langues := Panneau.Langues
const Onglets := Partie.Onglets
const Onglet := Panneau.Onglet
const Pancarte := Panneau.Pancarte
const GRAINE := 13
## 1/8 de seconde : exact en virgule flottante.
const IMAGE := 0.125


func _neuve() -> Partie:
	var p := Partie.new()
	p.hasard.seed = GRAINE
	p.hasard_butin.seed = GRAINE
	DepartTrio.nouvelle(p)
	p.onglets.debuter()
	return p


## Le vrai panneau, avec de vrais clics, sur une partie neuve à sa première seconde.
func _ouvrir() -> Souris:
	Langues.charger_traductions()
	var cas := Souris.new()
	cas.p.hasard.seed = GRAINE
	cas.p.hasard_butin.seed = GRAINE
	cas.p.butin_actif = false
	DepartTrio.nouvelle(cas.p)
	cas.p.onglets.debuter()
	var collection := Panneau.Collection.new()
	collection.suivre(cas.p)
	cas.vue.size = Panneau.TAILLE
	(Engine.get_main_loop() as SceneTree).root.add_child(cas.vue)
	cas.panneau.preparer(cas.p, collection, Panneau.Reglages.new(), null)
	cas.vue.add_child(cas.panneau)
	cas.vue.notify_mouse_entered()
	cas._disposer(cas.panneau)
	return cas


func _jouer(p: Partie, fini: Callable) -> int:
	for seconde: int in 1200:
		if fini.call():
			return seconde
		p.avancer(1.0, true)
	verifier(false, "étape jamais atteinte en 20 minutes")
	return 1200


func _boss(p: Partie, nombre: int) -> Callable:
	return func() -> bool: return p.aventure.boss_vaincus.size() >= nombre


func _visibles(vue: Panneau) -> Array[String]:
	var liste: Array[String] = []
	for i: int in vue._boutons_onglets.size():
		if vue._boutons_onglets[i].visible:
			liste.append(Panneau._nom_onglet(i))
	liste.sort()
	return liste


func _survoler(cas: Souris, place: Vector2) -> void:
	var souris := InputEventMouseMotion.new()
	souris.position = place
	souris.global_position = place
	cas.vue.push_input(souris)


func _attendre(vue: Panneau, secondes: float) -> void:
	for i: int in roundi(secondes / IMAGE):
		vue.pancarte._process(IMAGE)


func test_une_partie_sans_clic_ouvre_un_onglet_a_chaque_etape() -> void:
	var p := _neuve()
	p.butin_actif = false
	verifier_egal(p.onglets.fermes.size(), 7, "trois onglets au départ, sept fermés")
	var suite: Array[String] = []
	var boss := {}
	for seconde: int in 1200:
		p.avancer(1.0, true)
		for nom: String in p.onglets.nouveaux:
			if nom not in suite:
				suite.append(nom)
				boss[nom] = p.aventure.boss_vaincus.size()
	verifier_egal(suite, ["village", "talents", "collection", "expedition", "atelier", "ressources", "inventaire"] as Array[String],
		"dans l'ordre où ils servent")
	verifier_egal(boss, {"village": 1, "talents": 1, "collection": 2, "expedition": 2, "atelier": 3, "ressources": 3, "inventaire": 4},
		"premier boss, premier talent payable, première sauvage, première défaite, troisième boss, premier œuf, quatrième boss au plus tard")


func test_la_premiere_piece_ouvre_l_inventaire_sans_attendre() -> void:
	var p := _neuve()
	p.atelier._livrer(1, "casque", 0)
	p.avancer(1.0, true)
	verifier_egal(p.onglets.nouveaux, ["inventaire"] as Array[String], "la pièce suffit, avant le premier boss")


func test_sauvegarde_d_avant_reprise_et_donnees_abimees() -> void:
	var p := _neuve()
	_jouer(p, _boss(p, 1))
	p.avancer(1.0, true)
	verifier_egal([p.onglets.fermes.size(), p.onglets.nouveaux], [6, ["village"] as Array[String]], "un onglet ouvert")
	var texte := JSON.stringify(p.vers_dict())
	var reprise := Partie.new()
	reprise.depuis_dict(JSON.parse_string(texte))
	verifier_egal([reprise.onglets.fermes, reprise.onglets.nouveaux], [p.onglets.fermes, p.onglets.nouveaux],
		"la reprise retrouve les fermés et les jamais visités")
	p.onglets.fermes.erase("inventaire")
	p.onglets.nouveaux.assign(["inventaire", "village"])
	reprise.depuis_dict(JSON.parse_string(JSON.stringify(p.vers_dict())))
	verifier_egal(reprise.onglets.nouveaux, ["inventaire", "village"] as Array[String], "l'ordre d'arrivée est conservé")
	var ancienne: Dictionary = JSON.parse_string(texte)
	ancienne.erase("onglets")
	reprise.depuis_dict(ancienne)
	reprise.avancer(1.0, true)
	verifier(reprise.onglets.fermes.is_empty() and reprise.onglets.nouveaux.is_empty(), "avant cette règle : tous les onglets, sans annonce")
	for abime: Variant in [null, 3, "village", [], {"fermes": "tout"}, {"fermes": [3, "inconnu", null]}]:
		p.onglets.depuis_dict(abime)
		verifier_egal(p.onglets.fermes.size(), 0, "illisible = tout est ouvert : %s" % var_to_str(abime))
	p.onglets.tout_ouvrir()
	verifier_egal(p.onglets.vers_dict(), {}, "rien à garder une fois tout découvert")


func test_rail_court_puis_complet_a_hauteur_egale() -> void:
	var cas := _ouvrir()
	var vue := cas.panneau
	verifier_egal(_visibles(vue), ["equipe", "reglages"] as Array[String], "avec Aventure : trois onglets")
	verifier(not vue.pancarte.visible, "aucune pancarte au départ")
	var equipe := vue._boutons_onglets[Onglet.EQUIPE]
	var reglages := vue._boutons_onglets[Onglet.REGLAGES]
	var avant := [equipe.size.y, reglages.global_position.y]
	verifier(reglages.global_position.y > 500, "Réglages reste en bas")
	cas.p.onglets.tout_ouvrir()
	cas._disposer(vue)
	verifier_egal(_visibles(vue).size(), 9, "avec Aventure : dix onglets")
	verifier(not vue._place_libre.visible, "plus de place libre")
	verifier(absf(equipe.size.y - avant[0]) <= 4 and absf(reglages.global_position.y - avant[1]) <= 4,
		"mêmes places, à la séparation près : %s puis %s" % [avant, [equipe.size.y, reglages.global_position.y]])
	var langue := TranslationServer.get_locale()
	for code: String in Langues.CODES:
		Langues.choisir(code)
		vue.rafraichir()
		cas._disposer(vue)
		for bouton: Node in vue._rail.get_children():
			if bouton is not Panneau.OngletRail:
				continue
			verifier(Panneau.ZONE_RAIL.encloses(bouton.get_global_rect()) and bouton.icon != null, "%s dans le rail en %s" % [bouton.nom, code])
			verifier(bouton.nom != "" and bouton.accessibility_name == bouton.nom, "l'icône garde un nom en " + code)
			verifier(not bouton.etiquette.visible, "nom caché sans survol")
			_survoler(cas, bouton.get_global_rect().get_center())
			var place: Rect2 = bouton.etiquette.get_global_rect()
			verifier(bouton.etiquette.is_visible_in_tree() and place.position.x >= Panneau.ZONE_RAIL.end.x
				and place.size.x >= bouton.etiquette.get_minimum_size().x, "« %s » entier à côté de son icône au survol en %s" % [bouton.nom, code])
			_survoler(cas, Vector2(600, 5))
	Langues.choisir(langue)
	cas._demonter()


func test_les_fleches_parcourent_le_rail_et_tab_y_fait_un_seul_arret() -> void:
	var cas := _ouvrir()
	var vue := cas.panneau
	var equipe := vue._boutons_onglets[Onglet.EQUIPE]
	var reglages := vue._boutons_onglets[Onglet.REGLAGES]
	vue._direct.grab_focus()
	for etape: Array in [[KEY_DOWN, equipe], [KEY_DOWN, reglages], [KEY_DOWN, vue._direct], [KEY_UP, reglages], [KEY_UP, equipe]]:
		cas._touche(etape[0])
		var attendu := etape[1] as Panneau.OngletRail
		verifier(attendu.has_focus() and attendu.button_pressed, "flèche jusqu'à %s, page ouverte" % attendu.nom)
		var arrets := vue._rail.get_children().filter(func(n: Node) -> bool: return n is Button and n.focus_mode == Control.FOCUS_ALL)
		verifier_egal(arrets, [attendu], "un seul arrêt de Tab dans le rail")
	cas._touche(KEY_TAB)
	var suivant := cas.vue.gui_get_focus_owner()
	verifier(suivant != null and vue.mon_equipe.is_ancestor_of(suivant), "Tab passe du rail à la page")
	cas._demonter()


## Les cartes posées sur le paysage restent entre le rail, les deux boutons ronds et les bords.
func test_chaque_carte_d_aventure_tient_a_droite_du_rail_sous_les_boutons() -> void:
	var cas := _ouvrir()
	var vue := cas.panneau
	cas.p.onglets.tout_ouvrir()
	# Le paysage d'Aventure passe sous le rail : ce sont ses cartes qui restent dans la zone des pages.
	var direct := vue.aventure
	for carte: Rect2 in [direct.CADRE_NIVEAU, direct.CADRE_CIBLE, direct.CADRE_EQUIPE, direct.CADRE_CARNET, direct.CADRE_GAIN, Pancarte.CADRE]:
		verifier(carte.position.x >= Panneau.ZONE_PAGE.position.x and carte.end.x <= Panneau.ZONE_PAGE.end.x
			and carte.end.y <= Panneau.ZONE_PAGE.end.y and not carte.intersects(Panneau.ZONE_BOUTONS), "carte d'Aventure à sa place : %s" % carte)
	for bouton: Button in [vue._aide, vue._fermer]:
		verifier(Panneau.ZONE_BOUTONS.encloses(bouton.get_global_rect()), "bouton %s à sa place" % bouton.text)
	cas._demonter()


func test_le_premier_boss_accroche_la_pancarte_du_village() -> void:
	var langue := TranslationServer.get_locale()
	var cas := _ouvrir()
	var vue := cas.panneau
	_jouer(cas.p, _boss(cas.p, 1))
	cas.p.avancer(1.0, true)
	cas._disposer(vue)
	var village := vue._boutons_onglets[Onglet.VILLAGE]
	verifier(village.is_visible_in_tree() and vue._anneaux.village.visible, "l'onglet arrive, cerclé de vert, panneau ouvert")
	verifier(vue.pancarte.is_visible_in_tree(), "la pancarte descend")
	for cas_langue: Array in [["fr", "Village", "Knitpaca vient d’y emménager"], ["en", "Village", "Knitpaca just moved in"],
			["zh_CN", "村庄", "刚刚搬进来了"]]:
		Langues.choisir(cas_langue[0])
		vue.rafraichir()
		verifier(vue.pancarte.titre.text == cas_langue[1] and vue.pancarte.detail.text.contains(cas_langue[2]),
			"pancarte en %s : %s · %s" % [cas_langue[0], vue.pancarte.titre.text, vue.pancarte.detail.text])
	_attendre(vue, Pancarte.ENTREE + 1)
	verifier(absf(vue.pancarte.position.y - Pancarte.CADRE.position.y) < 0.01, "elle s'est posée")
	_attendre(vue, Pancarte.TENUE + Pancarte.SORTIE)
	verifier(not vue.pancarte.visible, "elle remonte seule")
	verifier(vue._anneaux.village.visible, "le repère vert attend la visite")
	vue.montrer_onglet(Onglet.REGLAGES)
	cas._cliquer(vue._direct)
	verifier(not vue.pancarte.visible, "une annonce ne passe qu'une fois")
	cas._cliquer(village)
	verifier(vue.fiche_mon.is_visible_in_tree() and not vue._anneaux.village.visible, "la visite éteint le repère")
	verifier(cas.p.onglets.nouveaux.is_empty(), "et la partie le retient")
	Langues.choisir(langue)
	cas._demonter()


func test_cliquer_la_pancarte_ouvre_la_page() -> void:
	var cas := _ouvrir()
	var vue := cas.panneau
	_jouer(cas.p, _boss(cas.p, 1))
	cas.p.avancer(1.0, true)
	cas._disposer(vue)
	_attendre(vue, Pancarte.ENTREE + 1)
	cas._cliquer(vue.pancarte)
	verifier(vue.fiche_mon.is_visible_in_tree() and not vue.pancarte.is_visible_in_tree(), "la pancarte mène au Village")
	cas._demonter()


func test_plusieurs_onglets_pendant_que_le_panneau_etait_ferme() -> void:
	var langue := TranslationServer.get_locale()
	var p := _neuve()
	p.butin_actif = false
	_jouer(p, func() -> bool: return p.onglets.fermes.is_empty())
	var cas := _ouvrir()
	cas.p.depuis_dict(p.vers_dict())
	cas.panneau._suivre_onglets()
	cas._disposer(cas.panneau)
	for code: String in Langues.CODES:
		Langues.choisir(code)
		cas.panneau.rafraichir()
		var pancarte := cas.panneau.pancarte
		verifier(pancarte.is_visible_in_tree() and pancarte.titre.text.contains("7"), "une seule pancarte pour sept onglets en " + code)
		verifier(pancarte.detail.text.contains(Langues.texte("ONGLET_VILLAGE")) and pancarte.detail.text.contains(Langues.texte("ONGLET_RESSOURCES")),
			"elle les nomme en " + code)
		var place := pancarte.detail.get_minimum_size()
		verifier(place.x <= pancarte.detail.size.x and place.y <= 46 and pancarte.detail.get_theme_font_size("font_size") >= 12,
			"sept noms tiennent sur la planche en %s : %s" % [code, place])
	Langues.choisir(langue)
	cas._demonter()


func test_chaque_pancarte_tient_sur_la_planche() -> void:
	var langue := TranslationServer.get_locale()
	var cas := _ouvrir()
	var vue := cas.panneau
	for code: String in Langues.CODES:
		Langues.choisir(code)
		for nom: String in Onglets.AU_PLUS_TARD:
			cas.p.onglets.debuter()
			cas.p.onglets.fermes.erase(nom)
			cas.p.onglets.nouveaux.append(nom)
			cas.p.onglets.change.emit()
			for texte: Label in [vue.pancarte.titre, vue.pancarte.detail]:
				verifier(texte.text != "" and texte.get_minimum_size().x <= texte.size.x and texte.get_theme_font_size("font_size") >= 13,
					"%s en %s : « %s » tient et se lit" % [nom, code, texte.text])
	Langues.choisir(langue)
	cas._demonter()


func test_un_raccourci_ouvre_son_onglet_avant_l_heure() -> void:
	var cas := _ouvrir()
	var vue := cas.panneau
	cas._cliquer(vue.aventure.carnet)
	verifier(vue.expedition.is_visible_in_tree() and vue._boutons_onglets[Onglet.EXPEDITION].visible,
		"le carnet mène à Expédition et laisse l'onglet ouvert")
	verifier(not vue._anneaux.expedition.visible and not vue.pancarte.visible, "sans annonce : le joueur y est déjà")
	cas._demonter()


func test_le_clavier_saute_les_onglets_fermes() -> void:
	var cas := _ouvrir()
	var vue := cas.panneau
	var touche := InputEventKey.new()
	touche.pressed = true
	touche.ctrl_pressed = true
	touche.keycode = KEY_PAGEDOWN
	var suite: Array[String] = []
	for i: int in 3:
		vue._unhandled_key_input(touche)
		suite.append("aventure" if vue.aventure.visible else Panneau._nom_onglet(vue.onglet))
	verifier_egal(suite, ["equipe", "reglages", "aventure"] as Array[String], "Ctrl + Page suivante fait le tour des trois onglets")
	verifier_egal(cas.p.onglets.fermes.size(), 7, "sans en ouvrir d'autre")
	cas._demonter()


func test_reglages_ouvre_tous_les_onglets_d_un_coup() -> void:
	var cas := _ouvrir()
	var vue := cas.panneau
	cas._cliquer(vue._boutons_onglets[Onglet.REGLAGES])
	cas._disposer(vue)
	verifier(vue.tout_ouvrir.is_visible_in_tree(), "proposé tant qu'il en reste")
	cas._cliquer(vue.tout_ouvrir)
	verifier_egal(_visibles(vue).size(), 9, "les dix onglets sont là")
	verifier(not vue.tout_ouvrir.visible, "le bouton n'a plus rien à ouvrir")
	cas._cliquer(vue._direct)
	verifier(not vue.pancarte.visible, "sans pancarte : le joueur l'a demandé")
	cas._demonter()


## La vraie scène du jeu : elle seule décide qu'une partie commence avec trois onglets.
func test_le_jeu_commence_court_et_reprend_ou_il_en_etait() -> void:
	var origine: String = ProjectSettings.get_setting(Jeu.REGLAGE_SAUVEGARDE)
	var dossier := "user://tests/onglets-%d" % Time.get_ticks_usec()
	var fichier := dossier.path_join("sauvegarde.json")
	ProjectSettings.set_setting(Jeu.REGLAGE_SAUVEGARDE, fichier)
	for etape: Array in [["partie neuve", false, 7], ["reprise", false, 6], ["démo", true, 7], ["partie d'avant", false, 0]]:
		var bande := (load("res://scenes/bande.tscn") as PackedScene).instantiate()
		var jeu: Jeu = bande.get_node("Jeu")
		jeu.demo = etape[1]
		(Engine.get_main_loop() as SceneTree).root.add_child(bande)
		DepartTrio.completer(bande.get_node("Jeu").partie)
		verifier_egal(jeu.partie.onglets.fermes.size(), etape[2], "onglets fermés : " + etape[0])
		if etape[0] == "partie neuve":
			# Une pièce tombée au hasard ouvrirait aussi l'Inventaire.
			jeu.partie.butin_actif = false
			_jouer(jeu.partie, _boss(jeu.partie, 1))
			jeu.partie.avancer(1.0, true)
			verifier(jeu.enregistrer(), "partie enregistrée")
		(Engine.get_main_loop() as SceneTree).root.remove_child(bande)
		bande.free()
		if etape[0] == "démo":
			var ancienne: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(fichier))
			ancienne.erase("onglets")
			var ecriture := FileAccess.open(fichier, FileAccess.WRITE)
			ecriture.store_string(JSON.stringify(ancienne))
			ecriture.close()
	ProjectSettings.set_setting(Jeu.REGLAGE_SAUVEGARDE, origine)
	for f: String in DirAccess.get_files_at(dossier):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dossier.path_join(f)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dossier))
