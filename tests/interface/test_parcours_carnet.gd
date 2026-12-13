## Le vrai panneau ouvert par la patte, avec les événements de la souris du
## banc : en mode sans écran, la fenêtre Windows n'a pas de curseur.
extends "res://tests/cas_de_test.gd"

const Essai := preload("res://tests/interface/test_bande_compacte.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Onglet := Panneau.Onglet
const Langues := Panneau.Langues

var essai := Essai.new()
var souris: SubViewport
var vue: Panneau
var langue := TranslationServer.get_locale()


func _ouvrir() -> void:
	essai._clic(essai.ui._cadre_equipe().get_center())
	vue = essai.ui.panneau()
	verifier(vue != null and vue.aventure.is_visible_in_tree(), "Team ouvre Adventure")
	souris = SubViewport.new()
	souris.size = Panneau.TAILLE
	essai.ui.fenetre_panneau().add_child(souris)
	vue.reparent(souris)
	souris.notify_mouse_entered()
	_disposer(vue)


func _fin() -> void:
	essai._demonter()
	echecs.append_array(essai.echecs)
	TranslationServer.set_locale(langue)


func _disposer(c: Control) -> void:
	if c is Container:
		c.notification(Container.NOTIFICATION_SORT_CHILDREN)
	for enfant: Node in c.get_children():
		if enfant is Control and enfant.visible:
			_disposer(enfant)


func _clic(b: BaseButton) -> void:
	verifier(b.is_visible_in_tree() and not b.disabled, "bouton disponible " + b.name)
	var point := b.get_global_rect().get_center()
	var mouvement := InputEventMouseMotion.new()
	mouvement.position = point
	souris.push_input(mouvement, true)
	for appui: bool in [true, false]:
		var clic := InputEventMouseButton.new()
		clic.button_index = MOUSE_BUTTON_LEFT
		clic.position = point
		clic.pressed = appui
		souris.push_input(clic, true)
	if essai.ui.panneau_ouvert():
		_disposer(vue)


func test_de_la_patte_au_carnet_puis_retour_et_langues() -> void:
	essai._monter()
	essai._vue("aventure", 320)
	_ouvrir()
	var entree := vue.aventure.carnet
	var p := essai.jeu.partie
	var avant := p.vers_dict()
	_clic(entree)
	var e := vue.expedition
	var livre := e.carnet
	verifier(livre != null and livre.is_visible_in_tree(), "un clic ouvre le carnet")
	if livre == null:
		_fin()
		return
	verifier_egal(livre.numero, 2, "le boss suivant, même pendant le repos sur la 1")
	_clic(livre._cartes[0])
	for code: String in Langues.CODES:
		_clic(vue._boutons_onglets[Onglet.REGLAGES])
		_clic(vue._boutons_langues[code])
		_clic(vue._boutons_onglets[Onglet.EXPEDITION])
		verifier(livre.is_visible_in_tree() and livre.numero == 1, "page conservée dans " + code)
		verifier_egal(livre._retour.text, Langues.texte("CARNET_RETOUR"), "retour traduit")
		_clic(livre._retour)
		verifier(e._textes.stock.is_visible_in_tree() and e._textes.gain.is_visible_in_tree(), "village et butin")
		_clic(vue._direct)
		verifier_egal(TranslationServer.get_locale(), code, "langue appliquée")
		verifier(entree.text.contains(Langues.texte("CARNET_TOTAL", [1])), "compteur traduit")
		verifier(entree.get_minimum_size().x <= 349, "bouton dans sa place en " + code)
		_clic(entree)
		_clic(livre._cartes[0])
	verifier_egal(p.vers_dict(), avant, "aucun effet sur la partie")
	_fin()


func _touche(touche: Key) -> void:
	for appui: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = touche
		event.pressed = appui
		souris.push_input(event, true)
	_disposer(vue)


func _avancer(secondes: float) -> void:
	essai.jeu._process(secondes)
	essai.ui._process(secondes)
	if essai.ui.panneau_ouvert():
		vue._process(secondes)
		if vue.aventure.visible:
			vue.aventure._process(secondes)


func test_le_raccourci_ne_remplace_pas_une_preparation_en_attente() -> void:
	essai._monter()
	_ouvrir()
	_avancer(54)
	var p := essai.jeu.partie
	var avant := p.vers_dict()
	_clic(vue._boutons_onglets[Onglet.EXPEDITION])
	var e := vue.expedition
	_clic(e._boutons.precedente)
	_clic(e._boutons.place1)
	_clic(e._boutons.candidat0)
	_clic(e._boutons.recolte1)
	var choix := [e._destination, e.place, e.equipe.duplicate(), e.priorites.duplicate()]
	verifier(e.equipe != p.aventuriers and e._destination == 2 and not e.priorites.is_empty(), "trois choix en attente")
	_clic(vue._direct)
	_touche(KEY_TAB)
	verifier(vue.aventure.carnet.has_focus(), "le premier Tab atteint le journal")
	_touche(KEY_ENTER)
	var livre := e.carnet
	verifier(livre != null and livre.numero == 3, "la cible affichée sur Adventure prime pour la consultation")
	if livre == null:
		_fin()
		return
	_clic(livre._preparer)
	verifier(livre.visible and livre._confirmer, "remplacement soumis au joueur")
	_clic(vue._boutons_onglets[Onglet.REGLAGES])
	_clic(vue._boutons_langues.fr)
	_clic(vue._boutons_onglets[Onglet.EXPEDITION])
	verifier(not livre._confirmer and livre.numero == 3, "une confirmation ne reste pas armée")
	_touche(KEY_ESCAPE)
	verifier(e._boutons.carnet.has_focus() and not livre.visible, "Échap rend la main à la préparation")
	verifier_egal([e._destination, e.place, e.equipe, e.priorites], choix, "rien d'écrasé")
	verifier_egal(p.vers_dict(), avant, "aucun changement en jeu")
	_fin()


func test_apres_dix_boss_meme_trio_chrono_reouverture_et_progression() -> void:
	essai._monter()
	var jeu := essai.jeu
	var p := jeu.partie
	var trio := p.aventuriers.duplicate()
	var a := p.aventure
	var bande := jeu.affichage
	_ouvrir()
	_clic(vue._boutons_onglets[Onglet.REGLAGES])
	_clic(vue._boutons_langues.fr)
	_clic(vue._direct)
	for n: int in range(2, 11):
		_avancer(a.repos + p.prevoir_aventure().duree - 1)
		_avancer(1)
		verifier_egal([a.dernier_gain.niveau, a.carnet.total(), a.carte_ciblee], [n, n, 0], "campagne automatique")
		verifier_egal(Array(vue.aventure._tampons), ["Boss"], "prise en grand")
		_avancer(3)
		verifier_egal(bande._tampon_visible(), "boss", "tampon après la prise")
	verifier(vue.aventure.carnet.text.contains("10/30") and vue.aventure.carnet.text.contains("Carte 1 · Chrono ≤ 21 s"),
		"le premier retour utile")
	# L'atelier fabrique les pièces pendant que la carte 10 se répète toute seule.
	for recette: String in ["panier", "brassard", "brassard"]:
		verifier(p.fabriquer(recette), "commande payée")
	_avancer(a.repos + p.prevoir_aventure().duree)
	verifier(vue.aventure._tampons.is_empty() and bande._tampon_visible() == "", "répétition sans tampon")
	for uid: int in trio:
		verifier(p.equiper(uid, uid), "équipement fabriqué")
	_clic(vue.aventure.carnet)
	var e := vue.expedition
	var livre := e.carnet
	verifier_egal([livre.numero, livre._textes.case13.text], [1, "18 s"], "chrono atteignable par le trio")
	_clic(livre._preparer)
	verifier_egal([e.numero, a.niveau, a.carte_ciblee], [1, 10, 0], "boucle seulement proposée")
	_clic(e._boutons.lancer)
	verifier_egal([p.aventuriers, a.carte_ciblee], [trio, 1], "rejouer sans remplacer de Mon")
	_clic(vue._direct)
	_avancer(a.repos + 17)
	_avancer(1)
	_avancer(0.35)
	verifier_egal([a.carnet.total(), a.dernier_gain.nouveaux_tampons, bande._tampon_visible()],
		[11, ["vitesse"], "vitesse"], "seul le chrono est nouveau")
	verifier(vue.aventure.carnet.get_minimum_size().x <= 349, "deux chiffres et flèche dans la marge")
	verifier_egal(Array(vue.aventure._tampons), ["Chrono 18 s"], "le reçu donne le vrai temps")
	verifier(vue.aventure.gain.contains("XP") and not bande.objectif.is_empty(), "butin, XP et village")
	var age := bande._age_tampons
	_clic(vue._fermer)
	_ouvrir()
	verifier_egal(Array(vue.aventure._tampons), ["Chrono 18 s"], "même reçu à la réouverture")
	_clic(vue.aventure.carnet)
	e = vue.expedition
	livre = e.carnet
	verifier_egal([livre.numero, livre._textes.case12.text], [1, "18 s"], "chrono dans le carnet")
	_clic(livre._retour)
	verifier(e._textes.tampons.text.contains("Chrono 18 s") and e._textes.gain.text.contains("XP"),
		"le reçu de préparation laisse les gains visibles")
	verifier_egal(bande._age_tampons, age, "aucune relance au retour")
	_avancer(3)
	verifier_egal(bande._tampon_visible(), "", "animation terminée pendant le repos")
	_clic(e._boutons.avancer)
	_clic(e._boutons.lancer)
	_avancer(0.1)
	verifier_egal([a.carte_ciblee, a.niveau, p.aventuriers, bande._tampon_visible()], [0, 10, trio, ""], "retour automatique")
	_clic(vue._direct)
	verifier_egal([vue.aventure.niveau, vue.aventure._tampons[0]], [1, "Chrono 18 s"], "le reçu reste celui de la carte 1")
	_avancer(a.repos)
	verifier(vue.aventure.niveau == 10 and vue.aventure._tampons.is_empty(), "fin du reçu à la reprise")
	print("PARCOURS carnet 10/30 → 11/30, 18 s, trio ", p.aventuriers, ", retour ", a.niveau)
	_fin()


func test_deux_tampons_sur_un_meme_tour_et_aucun_sur_le_suivant() -> void:
	essai._monter()
	var jeu := essai.jeu
	var p := jeu.partie
	var a := p.aventure
	_avancer(573 - 36)
	for id: String in ["panier", "brassard", "brassard"]:
		verifier(p.fabriquer(id), "commande payée")
	_avancer(a.repos + p.prevoir_aventure().duree)
	for uid: int in p.aventuriers:
		verifier(p.equiper(uid, uid), "équiper le trio")
	# Revenir en descendant les cartes : le trio a gagné assez de niveaux
	# pour obtenir les deux tampons manquants de la 1 ensemble.
	for n: int in range(10, 1, -1):
		verifier(a.choisir_carte(n), "boucle sur la carte %d" % n)
		_avancer(a.repos + p.prevoir_aventure().duree)
	_ouvrir()
	_clic(vue.aventure.carnet)
	var e := vue.expedition
	_clic(e.carnet._cartes[0])
	_clic(e.carnet._preparer)
	_clic(e._boutons.recolte1)
	_clic(e._boutons.lancer)
	_clic(vue._direct)
	var avant := a.carnet.total()
	_avancer(a.repos + p.prevoir_aventure().duree - 1)
	_avancer(1)
	var g := a.dernier_gain
	verifier_egal([g.nouveaux_tampons, a.carnet.total()], [["vitesse", "recolte"], avant + 2], "deux exploits")
	verifier_egal(Array(vue.aventure._tampons), ["Time 15 s", "Haul 57"], "vraies valeurs du tour")
	# Comme sur Windows, revenir à la bande avant de saisir sa poignée.
	_clic(vue._fermer)
	var bande := jeu.affichage
	var vus: Array[String] = []
	var precedent := ""
	for i: int in 85:
		_avancer(0.1)
		if i == 2:
			essai._vue("aventure", 320)
		if i == 26:
			essai._vue("aventure", 365)
		var id := bande._tampon_visible()
		if id != precedent and id != "":
			vus.append(id)
		precedent = id
	verifier_egal(vus, ["vitesse", "recolte"], "chaque tampon apparaît une seule fois")
	_ouvrir()
	_avancer(a.repos - p.fraction_seconde + p.prevoir_aventure().duree)
	_avancer(0.4)
	verifier(vue.aventure._tampons.is_empty() and bande._tampon_visible() == "", "même carte sans nouveau tampon")
	verifier_egal(a.carnet.total(), avant + 2, "aucun doublon")
	_fin()


func test_revelation_masquage_et_rechargement_ne_rejouent_pas_le_tampon() -> void:
	essai._monter()
	var jeu := essai.jeu
	var a := jeu.partie.aventure
	var bande := jeu.affichage
	_avancer(a.repos + jeu.partie.prevoir_aventure().duree - 1)
	_avancer(1)
	# Réserver uniquement la place de l'annonce, sans créer de Mon ni de tirage.
	bande.revelation.show()
	bande.suivre_coup(2.5)
	verifier_egal(bande._tampon_visible(), "", "aucune superposition avec une rare")
	bande.effacer_revelation()
	_avancer(0.2)
	verifier_egal(bande._tampon_visible(), "boss", "tampon après libération du cartel")
	bande.revelation.show()
	bande.suivre_coup(0.1)
	bande.effacer_revelation()
	_avancer(0.2)
	verifier_egal(bande._tampon_visible(), "", "pas de deuxième annonce après interruption")
	_ouvrir()
	_clic(vue._boutons_onglets[Onglet.REGLAGES])
	_clic(vue._case_masquer)
	verifier(not bande.is_visible_in_tree(), "masquage réel")
	_clic(vue._case_masquer)
	_clic(vue._boutons_langues.fr)
	_clic(vue._fermer)
	essai.bande.free()
	essai.bande = load("res://scenes/bande.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(essai.bande)
	essai.jeu = essai.bande.get_node("Jeu")
	essai.ui = essai.bande.get_node("Interface")
	essai._vue("aventure", 365)
	_ouvrir()
	_avancer(0.5)
	verifier_egal(TranslationServer.get_locale(), "fr", "langue persistante")
	verifier_egal(essai.jeu.partie.aventure.dernier_gain, a.dernier_gain, "sauvegarde fidèle en plein repos")
	verifier(vue.aventure.carnet.text.contains("2/30 tampons") and vue.aventure._tampons.size() == 1, "bilan retrouvé")
	verifier_egal(essai.jeu.affichage._tampon_visible(), "", "aucune animation à la relecture")
	_fin()


func test_a_trente_le_trophee_remplace_la_cible_et_le_carnet_reste_accessible() -> void:
	essai._monter()
	var p := essai.jeu.partie
	var a := p.aventure
	_avancer(573 - 36)
	for id: String in ["panier", "brassard", "brassard", "panier", "panier"]:
		verifier(p.fabriquer(id), "commande payée")
	_avancer(a.repos + p.prevoir_aventure().duree)
	for uid: int in p.aventuriers:
		verifier(p.equiper(uid, uid), "équipement")
	for phase: int in 2:
		if phase == 1:
			for uid: int in [2, 3]:
				verifier(p.retirer(uid) and p.equiper(uid, uid + 2), "paniers")
				verifier(p.choisir_priorite(uid, "recolte"), "récolte")
		for n: int in range(1, 11):
			verifier(a.choisir_carte(n), "carte ouverte")
			_avancer(a.repos + p.prevoir_aventure().duree)
	verifier_egal(a.carnet.total(), 30, "les trente vrais tampons")
	_ouvrir()
	for code: String in Langues.CODES:
		_clic(vue._boutons_onglets[Onglet.REGLAGES])
		_clic(vue._boutons_langues[code])
		_clic(vue._direct)
		var b := vue.aventure.carnet
		verifier(b.text.contains("30/30") and b.text.ends_with(Langues.texte("CARNET_TROPHEE")), "titre final en " + code)
		verifier(b.get_minimum_size().x <= 349, "bouton complet")
		var icone := vue.aventure._embleme
		var bord := b.get_theme_stylebox("normal").content_margin_left
		verifier(icone.position.x + 32 * icone.scale.x <= bord, "rubans de la coupe hors du texte")
		_clic(b)
		verifier(vue.expedition.carnet.is_visible_in_tree() and not vue.expedition.carnet._suite.visible,
			"pas de défi inventé après le dernier")
	_fin()
