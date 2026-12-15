## La souris de test appartient au SubViewport. Sur un bureau Windows caché la
## position du curseur système peut être hors fenêtre, même après push_input.
extends "res://tests/cas_de_test.gd"

const Partie := preload("res://scripts/jeu/partie.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Langues := preload("res://scripts/interface/langues.gd")

var vue := SubViewport.new()
var panneau := Panneau.new()
var p := Partie.new()
var souris := Vector2.ZERO


## Seul le panneau reçoit ces liens. Le service de test n'ouvre jamais de navigateur.
class Inventaire extends Panneau.FicheMon.Service:
	var fiable := true
	var indisponible := false
	var objets := [{"objet": "9007199254740993", "espece": "capioche", "variante": 2}]

	func etat_inventaire() -> Dictionary:
		return {"etat": "jeu", "compte": "42", "charge": true, "fiable": fiable, "rares": objets}

	func lien_steam(_marche: bool) -> String:
		return "test" if fiable else ""

	func ouvrir_page(_marche: bool) -> bool:
		return not indisponible


func _monter() -> void:
	Langues.charger_traductions()
	p.hasard.seed = 35
	p.nouvelle()
	for i: int in 150:
		if p.aventure.boss_vaincus.has("tricopaga"):
			break
		p.avancer(1.0, true)
	var collection := Panneau.Collection.new()
	collection.suivre(p)
	vue.size = Panneau.TAILLE
	(Engine.get_main_loop() as SceneTree).root.add_child(vue)
	panneau.preparer(p, collection, Panneau.Reglages.new(), null)
	vue.add_child(panneau)
	vue.notify_mouse_entered()
	_disposer(panneau)
	_cliquer(panneau._boutons_onglets[Panneau.Onglet.COLLECTION])
	verifier_egal(panneau.onglet, Panneau.Onglet.COLLECTION, "accès direct à la collection")


func _demonter() -> void:
	vue.notify_mouse_exited()
	vue.free()


## Le banc est synchrone. Déclencher le rangement des conteneurs avant le geste suivant.
func _disposer(noeud: Node) -> void:
	if noeud is Container:
		noeud.notification(Container.NOTIFICATION_SORT_CHILDREN)
	for enfant: Node in noeud.get_children():
		if enfant is Control and enfant.visible:
			_disposer(enfant)


func _bouger(point: Vector2, appui: bool = false) -> void:
	var evt := InputEventMouseMotion.new()
	evt.button_mask = MOUSE_BUTTON_MASK_LEFT if appui else 0
	evt.position = point
	evt.global_position = point
	evt.relative = point - souris
	souris = point
	vue.push_input(evt, true)


func _appuyer(appui: bool) -> void:
	var evt := InputEventMouseButton.new()
	evt.button_index = MOUSE_BUTTON_LEFT
	evt.pressed = appui
	evt.button_mask = MOUSE_BUTTON_MASK_LEFT if appui else 0
	evt.position = souris
	evt.global_position = souris
	vue.push_input(evt, true)


func _cliquer(c: Control) -> void:
	_bouger(c.get_global_rect().get_center())
	_appuyer(true)
	_appuyer(false)
	_disposer(panneau)


func _touche(touche: Key) -> void:
	for appui: bool in [true, false]:
		var evenement := InputEventKey.new()
		evenement.keycode = touche
		evenement.pressed = appui
		vue.push_input(evenement, true)
	_disposer(panneau)


func test_parcourir_les_individus_au_clavier_au_dela_des_sept_lignes() -> void:
	_monter()
	for espece: String in p.especes:
		p.ajouter_creature(espece, 30, 0, "capture")
	var f := panneau.fiche_mon
	panneau.ouvrir_fiche(1)
	_disposer(panneau)
	var liste := f._defilement
	var curseur := liste.get_v_scroll_bar()
	verifier(curseur.is_visible_in_tree() and curseur.get_combined_minimum_size().x >= 8, "ascenseur visible")
	f._boutons[7].grab_focus()
	_touche(KEY_TAB)
	var suivant: Button = f._boutons[8]
	verifier(suivant.has_focus() and liste.get_global_rect().encloses(suivant.get_global_rect()), "le huitième est visible avant validation")
	verifier(not suivant.get_theme_stylebox("focus") is StyleBoxEmpty, "repère sur le Mon parcouru au clavier")
	_touche(KEY_ENTER)
	verifier_egal(f.uid, 8, "le Mon sous le clavier, même après défilement")
	_demonter()


func test_propriete_d_un_achat_verrouille_puis_retour_a_l_individu_jouable() -> void:
	_monter()
	var service := Inventaire.new()
	var f := panneau.fiche_mon
	f.service = service
	p.steam.synchroniser(p, service)
	var achat: Dictionary = p.steam.fiches().front()
	panneau.ouvrir_fiche(2, Panneau.Onglet.ATELIER)
	_disposer(panneau)
	_cliquer(f._comparer)
	_cliquer(f._boutons[achat.uid])
	verifier(f._commerce.visible and f.statut.text.contains("9007199254740993"), "numéro Steam exact de l'achat")
	verifier(not f.atelier.visible and not f.competences.is_visible_in_tree(), "aucune action sur un Mon verrouillé")
	verifier(not f._stats.mine.text.contains(" +") and not f._stats.mine.text.contains(" -"), "pas d'écart sans témoin affiché")
	verifier(f.propriete.is_visible_in_tree(), "retour possible même avant le boss")
	_cliquer(f.propriete)
	verifier(f.atelier.visible and f.temoin == 2 and f.uid == 2, "retour au Mon que l'on équipait")
	f.choisir(achat.uid)
	_cliquer(panneau._boutons_onglets[Panneau.Onglet.NURSERIE])
	verifier(f.nurserie.visible and f.uid == 2, "l'onglet ouvre la nurserie malgré l'achat verrouillé")
	_demonter()
	service.free()


func test_erreur_de_page_steam_lisible_apres_actualisation() -> void:
	_monter()
	var service := Inventaire.new()
	var f := panneau.fiche_mon
	f.service = service
	p.steam.synchroniser(p, service)
	panneau.ouvrir_fiche(1)
	_disposer(panneau)
	_cliquer(f.propriete)
	service.indisponible = true
	_cliquer(f.inventaire)
	panneau._process(1)
	verifier(f._conditions.is_visible_in_tree() and f._conditions.text == Langues.texte("STEAM_INDISPONIBLE"),
		"le refus d'ouverture reste visible même sur une fiche locale")
	_cliquer(f._boutons[2])
	verifier(not f._conditions.visible, "erreur oubliée en changeant de Mon")
	_cliquer(f._boutons[p.steam.fiches().front().uid])
	_cliquer(f.marche)
	panneau._process(1)
	verifier_egal(f._conditions.text, Langues.texte("STEAM_INDISPONIBLE"), "l'erreur survit à la seconde suivante")
	service.indisponible = false
	_cliquer(f.marche)
	verifier_egal(f._conditions.text, Langues.texte("STEAM_CONDITIONS"), "la nouvelle tentative réussit")
	_demonter()
	service.free()


func test_de_la_collection_au_depot_puis_au_brassard() -> void:
	var langue := TranslationServer.get_locale()
	Langues.choisir("fr")
	_monter()
	var fiche := panneau.fiche_mon
	var boss: int = p.aventure.boss_vaincus.tricopaga
	_cliquer(panneau._grille.get_node("Carte_tricopaga"))
	verifier(fiche.visible and fiche.uid == boss, "la carte ouvre la bonne fiche")
	var village := fiche.village
	var taux: Label = village.lignes.mine.taux
	var depart: Button = fiche._boutons[boss]
	var mine: Button = village.cibles.mine
	var ancien: float = p.revenus().mine
	_bouger(depart.get_global_rect().get_center())
	_appuyer(true)
	_bouger(souris + Vector2(26, 0), true)
	_bouger(mine.get_global_rect().get_center(), true)
	verifier(vue.gui_is_dragging() and vue.gui_get_drag_data() == boss, "glisser le bon UID")
	verifier(taux.text.contains("→") and p.revenus().mine == ancien, "prévision sans effet avant le dépôt")
	_appuyer(false)
	_bouger(Vector2(5, 5))
	verifier_egal(p.trouver(boss).poste, "mine", "dépôt dans la mine")
	verifier(taux.text.contains("%.2f/h" % float(p.revenus().mine)) and p.revenus().mine > ancien, "revenu du panneau")
	var stock: float = p.ressources.minerai
	p.avancer(5.0, true)
	verifier(is_equal_approx(p.ressources.minerai - stock, p.revenus().mine * 5.0 / 3600.0), "revenu gagné")
	for uid: int in [1, 2]:
		_cliquer(fiche._boutons[uid])
		_cliquer(village.cibles.auto)
	verifier_egal(p.aventuriers, [3], "deux retours au village depuis le trio")
	_cliquer(fiche._boutons[boss])
	_cliquer(fiche._comparer)
	_cliquer(fiche._boutons[3])
	verifier(fiche.temoin == boss and fiche.uid == 3, "comparaison de deux individus")
	_cliquer(village.cibles.reserve)
	verifier_egal(p.aventuriers, [3], "le dernier aventurier reste en jeu")
	verifier_egal(village.aide.text, Langues.texte("VILLAGE_DERNIER"), "explication visible")
	_cliquer(panneau._boutons_onglets[Panneau.Onglet.ATELIER])
	var atelier := fiche.atelier
	verifier(atelier.visible and fiche.uid == 3, "fabrication pour le même Mon")
	_cliquer(atelier.fabriquer)
	verifier_egal(p.atelier.file.size(), 1, "commande payée")
	p.avancer(p.atelier.recettes.brassard.secondes, true)
	panneau._process(1.0)
	var duree := p.duree_parcours()
	_cliquer(atelier.equiper)
	verifier(p.equipements(3).corps == 1 and p.duree_parcours() < duree, "le brassard accélère le niveau")
	_cliquer(atelier.retirer)
	_cliquer(fiche._boutons[boss])
	_cliquer(atelier.equiper)
	verifier_egal([p.equipements(3).corps, p.equipements(boss).corps], [0, 1], "retrait puis réattribution")
	_cliquer(panneau._boutons_onglets[Panneau.Onglet.VILLAGE])
	_cliquer(village.cibles.reserve)
	verifier_egal(p.trouver(boss).consigne, "reserve", "retour en réserve au clic")
	_cliquer(village.cibles.aventure)
	verifier_egal(p.aventuriers, [3, boss], "duo au clic")
	_demonter()
	Langues.choisir(langue)


func test_recettes_batiments_et_fiches_dans_les_trois_langues() -> void:
	var langue := TranslationServer.get_locale()
	_monter()
	var fiche := panneau.fiche_mon
	for code: String in Langues.CODES:
		Langues.choisir(code)
		panneau.ouvrir_fiche(4, Panneau.Onglet.ATELIER)
		for id: String in p.atelier.recettes:
			fiche.atelier.boutons[id].pressed.emit()
			var definition: Dictionary = p.atelier.recettes[id]
			verifier(fiche.atelier.effet.text.contains(str(int(definition.secondes))), "durée en %s" % code)
			for ressource: String in definition.cout:
				verifier(fiche.atelier.cout.text.contains(Langues.ressource(ressource)), "coût en %s" % code)
			verifier(not fiche.atelier.boutons[id].text.contains("OBJET_"), "nom de recette")
		panneau.montrer_onglet(Panneau.Onglet.VILLAGE)
		_disposer(panneau)
		var sols: Array[int] = []
		for id: String in p.village.niveaux:
			var cible: Button = fiche.village.cibles[id]
			var cadre := cible.get_global_rect()
			sols.append(roundi(cadre.end.y))
			_bouger(cadre.get_center())
			_disposer(panneau)
			verifier_egal(cible.text, Panneau.FicheMon.Village.nom(id), "bâtiment en %s" % code)
			verifier_egal(cible.get_global_rect(), cadre, "le survol ne déplace pas sa cible")
			for autre: String in p.village.niveaux:
				var offre: Button = fiche.village.lignes[autre].hausse
				verifier_egal(offre.is_visible_in_tree(), autre == id, "une offre pour %s en %s" % [id, code])
				if autre != id:
					verifier(not cadre.intersects(fiche.village.cibles[autre].get_global_rect()), "cibles distinctes")
				else:
					verifier(fiche.village.get_global_rect().encloses(offre.get_global_rect()), "amélioration accessible")
		verifier(sols.max() - sols.min() >= 70, "entrées au sol en profondeur en %s" % code)
	_demonter()
	Langues.choisir(langue)
