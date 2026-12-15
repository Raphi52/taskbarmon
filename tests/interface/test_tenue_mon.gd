extends "res://tests/cas_de_test.gd"

const Souris := preload("res://tests/interface/test_village.gd")
const Panneau := Souris.Panneau
const Langues := Panneau.Langues


func test_trois_places_illustrees_des_la_partie_neuve() -> void:
	var langue := TranslationServer.get_locale()
	Langues.charger_traductions()
	var cas := Souris.new()
	cas._monter()
	cas.p.nouvelle()
	cas._cliquer(cas.panneau._boutons_onglets[Panneau.Onglet.EQUIPE])
	var zone := cas.panneau.mon_equipe.zone_objets
	var noms := {"fr": ["Main principale", "Armure", "Tête"], "en": ["Main hand", "Armor", "Head"],
		"zh_CN": ["主手", "护甲", "头部"]}
	for code: String in noms:
		Langues.choisir(code)
		cas.panneau.rafraichir()
		cas._disposer(cas.panneau)
		var places: Array[String] = []
		var fin := 0.0
		for enfant: Node in zone.get_children():
			var b := enfant as Button
			if b == null:
				continue
			places.append(b.text)
			verifier(b.icon != null and b.is_visible_in_tree() and not b.disabled, code + " illustration accessible")
			verifier(b.position.x >= fin and zone.get_global_rect().encloses(b.get_global_rect()), code + " sans chevauchement")
			fin = b.get_rect().end.x
		verifier_egal(places, noms[code], "trois boutons de tenue en " + code)
	cas._demonter()
	TranslationServer.set_locale(langue)


func _clic(cas: Souris, bouton: Button) -> void:
	verifier(bouton.is_visible_in_tree() and not bouton.disabled, "accessible " + bouton.text)
	cas._cliquer(bouton)


func _piece(cas: Souris, id: int) -> void:
	var t := cas.panneau.mon_equipe.tenue
	for b: Button in t.lignes:
		if b.visible and b.get_meta("piece").id == id:
			_clic(cas, b)
			verifier(b.button_pressed, "numéro choisi " + str(id))
			return
	verifier(false, "pièce introuvable " + str(id))


func _cadre(cas: Souris, contexte: String) -> void:
	var t := cas.panneau.mon_equipe.tenue
	var occupes: Array[Control] = []
	for n: Node in t.choix.get_children():
		var c := n as Control
		if not c.is_visible_in_tree():
			continue
		var cadre := c.get_global_rect()
		cadre.size = cadre.size.max(c.get_combined_minimum_size())
		verifier(t.choix.get_global_rect().grow(-6).encloses(cadre), contexte + " hors du cadre " + str(cadre))
		for autre: Control in occupes:
			verifier(not cadre.intersects(autre.get_global_rect()), contexte + " chevauchement " + str(cadre) + " / " + str(autre.get_global_rect()))
		occupes.append(c)
	verifier_egal(cas.panneau.size, Vector2(Panneau.TAILLE), contexte + " panneau inchangé")


func test_tenue_complete_remplacement_retrait_et_prevision() -> void:
	var langue := TranslationServer.get_locale()
	Langues.choisir("fr")
	var cas := Souris.new()
	cas._monter()
	var p := cas.p
	p.nouvelle()
	var vue := cas.panneau
	var m := vue.mon_equipe
	var t := m.tenue
	p.atelier.pieces = {1: "maillet", 2: "plastron", 3: "casque", 4: "panier", 5: "arrosoir"}
	verifier(p.equiper(3, 5), "arrosoir déjà pris")
	_clic(cas, vue._boutons_onglets[Panneau.Onglet.EQUIPE])
	var avant: String = m._textes.debit.text
	var journal: Array[Dictionary] = []
	m.modification.connect(func() -> void: journal.append(p.equipements(1)))
	for id: int in [1, 2, 3]:
		var place := p.atelier.emplacement(id)
		_clic(cas, t.emplacements[place])
		_piece(cas, id)
		verifier_egal(t.action.text, "Équiper", "place vide")
		_clic(cas, t.action)
		verifier_egal(p.porteur(id), 1, "identité du porteur")
		verifier(t.apercu[place].visible and t.apercu[place].texture == t.emplacements[place].icon, "portrait habillé")
	verifier_egal(p.equipements(1), {"main": 1, "corps": 2, "tete": 3}, "trois pièces simultanées")
	verifier(m._insignes.place0.visible and not m._insignes.place1.visible and m._insignes.place2.visible, "membres équipés")
	_clic(cas, t.emplacements.main)
	_piece(cas, 5)
	verifier(t.action.disabled and t.lignes[2].text.contains("Bricolin #3"), "nom et numéro du porteur")
	cas._cliquer(t.action)
	verifier_egal(p.porteur(5), 3, "pas de vol")
	_piece(cas, 4)
	verifier(t.lignes[1].text.contains("Disponible") and t.action.text == "Remplacer", "outil libre")
	var actuel := p.forces_aventure(p.trouver(1))
	var essai := p.trouver(1).duplicate(true)
	essai.equipements.main = 4
	var apres := p.forces_aventure(essai)
	for code: String in Langues.CODES:
		Langues.choisir(code)
		vue.rafraichir()
		cas._disposer(vue)
		_cadre(cas, code + " maillet → panier")
		for stat: String in actuel:
			var ecart := "%.1f → %.1f" % [actuel[stat], apres[stat]]
			verifier(t.comparaison.text.contains(ecart), code + " " + stat + " " + ecart)
	verifier_egal(p.equipements(1).main, 1, "comparer ne change rien")
	_clic(cas, t.action)
	verifier_egal(p.equipements(1), {"main": 4, "corps": 2, "tete": 3}, "seule la main change")
	verifier_egal(p.pieces_libres(), [1], "maillet rendu à l'atelier")
	_clic(cas, t.emplacements.tete)
	verifier_egal(t.action.text, "Retirer", "la coiffe portée est proposée en premier")
	_clic(cas, t.action)
	var finale := {"main": 4, "corps": 2, "tete": 0}
	verifier_egal(p.equipements(1), finale, "seule la coiffe est rendue")
	verifier_egal([journal.size(), journal.back()], [5, finale], "un enregistrement par changement")
	verifier(not t.apercu.tete.visible and t.apercu.main.visible and t.apercu.corps.visible, "dessins à jour")
	verifier_egal(p.pieces_libres(), [1, 3], "stock partagé")
	verifier_egal(vue.expedition._projet, p.prevoir_cartes(), "prévision immédiate dans Expédition")
	verifier(m._textes.debit.text != avant, "le rendement du groupe évolue")
	_clic(cas, m._boutons.place1)
	verifier(not t.apercu.main.visible and not t.apercu.corps.visible, "portrait du deuxième Mon")
	_clic(cas, m._boutons.place0)
	_clic(cas, t.retour)
	verifier_egal([m.uid, p.equipements(m.uid)], [1, finale], "retour sans transfert")
	_clic(cas, m._boutons.expedition)
	verifier_egal(vue.expedition._textes.debit.text, m._textes.debit.text, "même prévision affichée")
	_clic(cas, vue._boutons_onglets[Panneau.Onglet.ATELIER])
	var atelier := vue.fiche_mon.atelier
	_clic(cas, atelier.boutons.panier)
	verifier(atelier.equiper.disabled and not atelier.retirer.disabled, "panier de ce Mon")
	_clic(cas, atelier.boutons.maillet)
	verifier(not atelier.equiper.disabled and atelier.equiper.text == "Remplacer", "maillet libre")
	cas._demonter()
	TranslationServer.set_locale(langue)


func test_recettes_vides_et_retour_au_meme_resident() -> void:
	var langue := TranslationServer.get_locale()
	var cas := Souris.new()
	cas._monter()
	var vue := cas.panneau
	var m := vue.mon_equipe
	var t := m.tenue
	_clic(cas, vue._boutons_onglets[Panneau.Onglet.EQUIPE])
	_clic(cas, m._boutons.candidat0)
	var uid := m.uid
	for code: String in Langues.CODES:
		Langues.choisir(code)
		vue.rafraichir()
		for place: String in t.emplacements:
			_clic(cas, t.emplacements[place])
			for b: Button in t.lignes:
				_clic(cas, b)
				_cadre(cas, code + " " + b.text)
				verifier(t.action.disabled and not t.fabriquer.disabled, "aucun exemplaire")
				var recette: String = b.get_meta("piece").recette
				verifier_egal(cas.p.atelier.recettes[recette].emplacement, place, "modèle compatible")
				_clic(cas, t.fabriquer)
				var f := vue.fiche_mon
				verifier(f.atelier.is_visible_in_tree() and f.atelier.boutons[recette].has_focus(), "bonne fabrication")
				verifier_egal([f.uid, f.atelier.recette], [uid, recette], "résident et modèle conservés")
				_clic(cas, f.retour_equipe)
				verifier(b.has_focus() and b.button_pressed and m.uid == uid, "retour sur le bon objet et le bon Mon")
	for r: String in cas.p.ressources:
		cas.p.ressources[r] = 100.0
	_clic(cas, t.fabriquer)
	var atelier := vue.fiche_mon.atelier
	_clic(cas, atelier.fabriquer)
	cas.p.atelier.avancer(30)
	_clic(cas, vue.fiche_mon.retour_equipe)
	_clic(cas, t.action)
	verifier_egal(cas.p.equipements(uid).tete, 1, "coiffe réellement fabriquée pour le résident")
	_clic(cas, t.retour)
	verifier(m._insignes.candidat0.is_visible_in_tree(), "pièce du résident visible")
	cas._demonter()
	TranslationServer.set_locale(langue)


func _touche(fenetre: Viewport, code: Key, ctrl := false) -> void:
	for appui: bool in [true, false]:
		var evt := InputEventKey.new()
		evt.keycode = code
		evt.ctrl_pressed = ctrl
		evt.pressed = appui
		fenetre.push_input(evt, true)


func test_fabriquer_un_second_exemplaire_depuis_la_tenue() -> void:
	var cas := Souris.new()
	cas._monter()
	var p := cas.p
	for r: String in p.ressources:
		p.ressources[r] = 100.0
	verifier(p.fabriquer("brassard"), "premier exemplaire")
	p.atelier.avancer(30)
	verifier(p.equiper(2, 1), "premier exemplaire déjà porté")
	var vue := cas.panneau
	var t := vue.mon_equipe.tenue
	_clic(cas, vue._boutons_onglets[Panneau.Onglet.EQUIPE])
	_clic(cas, t.emplacements.corps)
	_piece(cas, 1)
	verifier(t.action.disabled, "pièce indisponible")
	t.lignes.back().grab_focus()
	_touche(cas.vue, KEY_TAB)
	verifier(t.fabriquer.has_focus(), "Tab saute l'action indisponible")
	_clic(cas, t.fabriquer)
	_clic(cas, vue.fiche_mon.atelier.fabriquer)
	_clic(cas, vue.fiche_mon.retour_equipe)
	verifier(t.action.disabled, "la commande en cours n'est pas encore disponible")
	p.atelier.avancer(30)
	vue.rafraichir()
	verifier(t.lignes[0].button_pressed and t.lignes[0].get_meta("piece").id == 2 and not t.action.disabled,
		"le nouvel exemplaire libre prend le relais de la pièce occupée")
	_clic(cas, t.action)
	verifier_egal([p.porteur(1), p.porteur(2)], [2, 1], "les deux porteurs ont leur propre exemplaire")
	cas._demonter()


func test_pagination_acces_clavier_et_clic_perime() -> void:
	var cas := Souris.new()
	cas._monter()
	var p := cas.p
	for id: int in range(1000, 1009):
		p.atelier.pieces[id] = "arrosoir"
	var m := cas.panneau.mon_equipe
	var t := m.tenue
	_clic(cas, cas.panneau._boutons_onglets[Panneau.Onglet.EQUIPE])
	for i: int in 15:
		_touche(cas.vue, KEY_TAB)
		if t.emplacements.main.has_focus():
			break
	verifier(t.emplacements.main.has_focus(), "Tab atteint la main depuis les membres")
	_touche(cas.vue, KEY_ENTER)
	verifier(t.lignes[0].has_focus(), "première pièce au clavier")
	_touche(cas.vue, KEY_DOWN)
	_touche(cas.vue, KEY_ENTER)
	verifier(t.lignes[1].button_pressed, "choix par flèche et Entrée")
	_clic(cas, t.apres)
	_clic(cas, t.apres)
	_cadre(cas, "dernière page")
	verifier(t.apres.disabled and t.lignes[0].text.contains("#1008"), "dernier exemplaire accessible")
	_piece(cas, 1008)
	_clic(cas, t.action)
	verifier_egal(p.equipements(m.uid).main, 1008, "le numéro choisi et non le premier du stock")
	verifier(t.lignes[0].button_pressed and t.avant.disabled, "le numéro équipé reste sélectionné")
	_piece(cas, 1000)
	var ferme: float = p.forces_aventure(p.trouver(m.uid)).ferme
	verifier(t.comparaison.text.contains("%.1f → %.1f" % [ferme, ferme]), "échange de deux exemplaires de même effet")
	_piece(cas, 1008)
	verifier(p.equiper(m.uid, 1002, true), "remplacement extérieur entre lecture et clic")
	_clic(cas, t.action)
	verifier_egal(p.equipements(m.uid).main, 1002, "le retrait périmé ne vise jamais le remplaçant")
	_touche(cas.vue, KEY_ESCAPE)
	verifier(t.emplacements.main.has_focus() and not t.choix.visible, "Échap rend les renforts et le focus")
	_touche(cas.vue, KEY_ENTER)
	_clic(cas, t.fabriquer)
	_touche(cas.vue, KEY_BACKSPACE)
	verifier(m.is_visible_in_tree() and t.lignes[0].has_focus(), "retour clavier de Fabrication")
	_clic(cas, m._boutons.composer)
	_clic(cas, m._boutons.place2)
	verifier(not t.zone_objets.visible and not t.choix.visible and m._boutons.candidat0.is_visible_in_tree(),
		"une place vide ferme le choix et rend les résidents accessibles")
	cas._demonter()


func test_fenetre_sauvegarde_et_propriete_steam() -> void:
	var langue := TranslationServer.get_locale()
	var marche := preload("res://tests/steam/test_marche_en_jeu.gd").new()
	marche.faux.inventaire = [marche._item(76)]
	marche._ouvrir()
	marche._vaincre()
	marche.faux.run_callbacks()
	var p := marche.jeu.partie
	var uid: int = marche._instance(76).uid
	verifier(p.choisir_aventuriers([uid, 1, 2]), "le Mon Steam est sélectionné")
	p.atelier.pieces = {1: "casque"}
	marche.ui.ouvrir_panneau()
	var panneau := marche.ui.panneau()
	var fenetre := marche.ui.fenetre_panneau()
	var m := panneau.mon_equipe
	var t := m.tenue
	_touche(fenetre, KEY_PAGEDOWN, true)
	verifier(m.is_visible_in_tree() and m.uid == uid, "ouverture de la page dans la fenêtre")
	t.emplacements.tete.grab_focus()
	_touche(fenetre, KEY_ENTER)
	verifier(t.lignes[0].has_focus(), "liste active dans la fenêtre")
	t.action.grab_focus()
	_touche(fenetre, KEY_ENTER)
	verifier_egal(p.porteur(1), uid, "équipement par Entrée")
	var relue := Panneau.Partie.new()
	verifier(not relue.charger(marche.chemin, 0).is_empty(), "sauvegarde immédiate avant fermeture")
	verifier_egal(relue.porteur(1), 0, "la sauvegarde seule ne vaut pas confirmation de propriété")
	verifier(relue.steam.synchroniser(relue, marche.service), "relecture de la propriété au chargement")
	verifier_egal(relue.porteur(1), uid, "porteur conservé après confirmation")
	marche.faux.automatique = false
	marche.service.actualiser_inventaire()
	marche.faux._livrer(marche.faux.derniere_poignee, {"statut": 2})
	verifier(m.uid != uid and not t.apercu.tete.visible, "sélection corrigée à la suspension")
	verifier(t.action.disabled and t.lignes[0].text.contains("#%d" % uid), "casque toujours réservé")
	marche.faux.automatique = true
	marche._lecture()
	verifier(m.uid == uid and t.apercu.tete.visible, "retour du vrai titulaire")
	marche.faux.inventaire.clear()
	marche._lecture()
	verifier(t.action.disabled and p.porteur(1) == uid, "dernière vente encore incertaine")
	marche.service._process(4.0)
	marche.faux.run_callbacks()
	verifier(m.uid != uid and not t.apercu.tete.visible, "départ du porteur immédiatement visible")
	verifier(not t.action.disabled and t.lignes[0].text.contains(Langues.texte("TENUE_LIBRE")), "seule la vente libère le casque")
	verifier_egal(panneau.expedition.equipe, p.aventuriers, "équipe à jour")
	marche._fermer()
	echecs.append_array(marche.echecs)
	TranslationServer.set_locale(langue)
