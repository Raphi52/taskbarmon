## La souris de test appartient au SubViewport. Sur un bureau Windows caché la
## position du curseur système peut être hors fenêtre, même après push_input.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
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


## `depart_reel` : le vrai départ, un seul Mon, au lieu du décor à trois (tests/depart_trio.gd).
func _monter(depart_reel := false) -> void:
	Langues.charger_traductions()
	sans_chance(p)
	p.hasard.seed = 35
	if depart_reel:
		p.nouvelle()
	else:
		DepartTrio.nouvelle(p)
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
		# Le moteur relit la taille du contenu entre deux images : sans elle, une page remplie à l'instant ne défile pas.
		noeud.get_combined_minimum_size()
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
	panneau.voir_au_village(1)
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
	panneau.voir_au_village(2)
	_disposer(panneau)
	_cliquer(f._comparer)
	_cliquer(f._boutons[achat.uid])
	verifier(f._commerce.visible and f.statut.text.contains("9007199254740993"), "numéro Steam exact de l'achat")
	verifier(not f.village.visible and not f.competences.is_visible_in_tree(), "aucune action sur un Mon verrouillé")
	verifier(not f._stats.mine.text.contains(" +") and not f._stats.mine.text.contains(" -"), "pas d'écart sans témoin affiché")
	verifier(f.propriete.is_visible_in_tree(), "retour possible même avant le boss")
	_cliquer(f.propriete)
	verifier(f.village.visible and f.temoin == 2 and f.uid == 2, "retour au Mon que l'on comparait")
	panneau.montrer_onglet(Panneau.Onglet.INVENTAIRE)
	verifier(not panneau.inventaire.mons.has(achat.uid), "un achat verrouillé ne s'équipe pas")
	panneau.montrer_onglet(Panneau.Onglet.VILLAGE)
	f.choisir(achat.uid)
	p.ajouter_creature("capioche", 1, 0, "capture")
	panneau.montrer_collection(Panneau.Vue.NURSERIE)
	panneau._voir_pile("capioche")
	_disposer(panneau)
	var carte := panneau._grille.get_node("Carte_%d" % achat.uid) as Panneau.Carte
	_cliquer(carte)
	verifier_egal(panneau.nurserie.choix, [0, 0], "un achat verrouillé ne devient pas parent")
	verifier_egal(carte.niveau.text, Langues.texte("STEAM_VERROU"), "sa carte dit pourquoi")
	_demonter()
	service.free()


func test_erreur_de_page_steam_lisible_apres_actualisation() -> void:
	_monter()
	var service := Inventaire.new()
	var f := panneau.fiche_mon
	f.service = service
	p.steam.synchroniser(p, service)
	panneau.voir_au_village(1)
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
	p.butin_actif = false # La première pièce du sac doit être le brassard fabriqué ici.
	_monter()
	var fiche := panneau.fiche_mon
	var boss: int = p.aventure.boss_vaincus.tricopaga
	_cliquer(panneau._grille.get_node("Carte_tricopaga"))
	_cliquer(panneau._ouvrir)
	verifier(fiche.detaillee.is_visible_in_tree() and fiche.uid == boss, "la carte mène à la bonne fiche")
	_cliquer(panneau._boutons_onglets[Panneau.Onglet.VILLAGE])
	verifier(fiche.village.is_visible_in_tree() and fiche.uid == boss, "le Village garde le Mon choisi")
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
	verifier(taux.text.contains(Langues.texte("VILLAGE_TAUX", [Langues.taux(p.revenus().mine)])) and p.revenus().mine > ancien,
		"revenu du panneau")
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
	_cliquer(panneau.atelier.fabriquer)
	verifier_egal(p.atelier.file.size(), 1, "commande payée")
	p.avancer(p.atelier.recettes.brassard.secondes, true)
	panneau._process(1.0)
	var duree := p.duree_parcours()
	_cliquer(panneau._boutons_onglets[Panneau.Onglet.INVENTAIRE])
	var sac := panneau.inventaire
	_cliquer(sac.mons[3])
	_cliquer(sac.cases[0])
	_cliquer(sac.equiper)
	verifier(p.equipements(3).corps == 1 and p.duree_parcours() < duree, "le brassard accélère le niveau")
	_cliquer(sac.equiper)
	_cliquer(sac.mons[boss])
	_cliquer(sac.cases[0])
	_cliquer(sac.equiper)
	verifier_egal([p.equipements(3).corps, p.equipements(boss).corps], [0, 1], "retrait puis réattribution")
	_cliquer(panneau._boutons_onglets[Panneau.Onglet.VILLAGE])
	_cliquer(fiche._boutons[boss])
	_cliquer(village.cibles.reserve)
	verifier_egal(p.trouver(boss).consigne, "reserve", "retour en réserve au clic")
	_cliquer(village.cibles.aventure)
	verifier_egal(p.aventuriers, [3, boss], "duo au clic")
	_demonter()
	Langues.choisir(langue)


func test_survol_du_meme_poste_compare_les_deux_debits_nets() -> void:
	var langue := TranslationServer.get_locale()
	_monter()
	var uid: int = p.aventure.boss_vaincus.tricopaga
	verifier(p.deplacer(uid, "mine"), "mineur affecté")
	p.ressources.merge({"minerai": 5.0, "recolte": 5.0, "plats": 5.0}, true)
	p.activer_festin(true)
	p.choisir_surchauffe(3)
	p.oeuf = {"espece": "capioche", "avancement": 0.0, "duree": 3600.0}
	var village := panneau.fiche_mon.village
	var brut: float = p.revenus().mine
	var prix: float = p.carburant.cout_surchauffe_par_heure().minerai
	var festin := p.carburant.plats_par_heure(1)
	for code: String in Langues.CODES:
		Langues.choisir(code)
		for actif: bool in [false, true]:
			_bouger(Vector2(4, 4))
			p.ressources.outils = 5.0 if actif else 0.0
			var stock := p.ressources.duplicate()
			var cout := prix if actif else 0.0
			panneau.voir_au_village(uid)
			_disposer(panneau)
			_bouger(village.cibles.mine.get_global_rect().get_center())
			verifier_egal(village._survol, "mine", "survol du même poste")
			verifier_egal(village.lignes.mine.taux.text, Langues.texte("VILLAGE_TAUX", [Langues.taux(brut - cout)]),
				"surchauffe sans faux écart en " + code)
			verifier_egal(village.lignes.cuisine.taux.text, Langues.texte("VILLAGE_TAUX", [Langues.taux(-festin)]),
				"Festin sans faux écart en " + code)
			_bouger(village.cibles.ferme.get_global_rect().get_center())
			var gain := "%s → %s" % [Langues.taux(brut - cout), Langues.taux(0.0 - cout)]
			verifier_egal(village.lignes.mine.taux.text, Langues.texte("VILLAGE_TAUX", [gain]), "départ du mineur en " + code)
			verifier_egal([p.trouver(uid).poste, p.ressources, p.revenus().mine], ["mine", stock, brut], "survol sans effet")
	_demonter()
	TranslationServer.set_locale(langue)


func test_batiments_et_fiches_dans_les_trois_langues() -> void:
	var langue := TranslationServer.get_locale()
	_monter()
	var fiche := panneau.fiche_mon
	for code: String in Langues.CODES:
		Langues.choisir(code)
		panneau.voir_au_village(4)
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


## Économie (Option D) : niveau sur 10, coût secondaire dès le niveau 5, plafond du palier suivant, Maîtrise.
func test_paliers_jusqu_au_niveau_10_et_maitrise_du_village() -> void:
	var langue := TranslationServer.get_locale()
	_monter()
	var v := panneau.fiche_mon.village
	panneau.voir_au_village(4)
	_disposer(panneau)
	v.selection = "mine"
	v.actualiser(v.uid)
	var hausse: Button = v.lignes.mine.hausse
	verifier(v.lignes.mine.titre.text.contains(Langues.texte("VILLAGE_NIVEAU", [1, 10])), "niveau sur 10")
	var offre := p.village.amelioration("mine")
	verifier(hausse.text.contains(Langues.nombre(offre.plafond_stock)), "plafond du palier suivant annoncé")
	# Le plafond porte son nom (« max ») : « a / b » reste réservé au stock face à un prix.
	verifier(v.lignes.mine.production.text.contains(Langues.texte("RESSOURCES_PLAFOND", [roundi(p.plafond_ressource("minerai"))]))
		and not v.lignes.mine.production.text.contains(" / "), "stock et plafond nommé")
	# Niveau 5 : la ressource secondaire s'ajoute au prix, en clair et en manque.
	p.village.niveaux.mine = 5
	offre = p.village.amelioration("mine")
	verifier_egal(offre.cout.size(), 2, "deux ressources au niveau 5")
	for r: String in offre.cout:
		p.ressources[r] = 0.0
	v.actualiser(v.uid)
	for r: String in offre.cout:
		verifier(hausse.text.contains("/ %s %s" % [Langues.nombre(offre.cout[r]), Langues.ressource(r)]), "manque de " + r)
	verifier(hausse.disabled, "pas assez pour payer")
	for r: String in offre.cout:
		p.ressources[r] = float(offre.cout[r])
	v.actualiser(v.uid)
	verifier(not hausse.disabled and hausse.text.contains(" + "), "deux montants à payer")
	_disposer(panneau)
	_cliquer(hausse)
	verifier_egal(p.village.niveaux.mine, 6, "achat au palier 5 → 6")
	p.village.niveaux.mine = p.village.niveau_max()
	v.actualiser(v.uid)
	verifier(hausse.disabled and hausse.text == Langues.texte("VILLAGE_MAX"), "niveau 10 : plus d'offre")
	# Maîtrise : rang, bonus, jauge, et l'interrupteur qui allume le trop-plein sans autre clic.
	p.carburant.verser(p.carburant.cout_rang(0) + 250.0)
	v.actualiser(v.uid)
	verifier_egal(v.maitrise_titre.text, Langues.texte("MAITRISE_TITRE", [1, 1]), "rang 1, +1 %")
	verifier_egal([v.maitrise_barre.value, v.maitrise_barre.max_value], [250.0, p.carburant.cout_rang(1)], "jauge du rang 2")
	# « Tout seul » : allumé (dès le vrai départ, tests/jeu/test_tout_seul.gd), il montre le trop-plein allumé ; éteint, le trop-plein redevient un choix.
	p.activer_tout_seul(true)
	v.actualiser(v.uid)
	verifier(v.tout_seul.button_pressed, "Tout seul montré allumé")
	verifier(v.maitrise_auto.button_pressed and v.maitrise_auto.disabled, "trop-plein allumé par Tout seul")
	_disposer(panneau)
	_cliquer(v.tout_seul)
	verifier(not p.carburant.tout_seul and not v.tout_seul.button_pressed, "un clic éteint Tout seul")
	verifier(not p.carburant.trop_plein() and not v.maitrise_auto.button_pressed and not v.maitrise_auto.disabled,
		"trop-plein éteint et de nouveau cliquable")
	_cliquer(v.maitrise_auto)
	verifier(p.carburant.maitrise_auto and v.maitrise_auto.button_pressed, "un clic allume le trop-plein")
	_cliquer(v.maitrise_auto)
	verifier(not p.carburant.maitrise_auto, "un second clic l'éteint")
	for code: String in Langues.CODES:
		Langues.choisir(code)
		v.actualiser(v.uid)
		_disposer(panneau)
		var cadre := v.get_global_rect()
		verifier(Rect2(Vector2.ZERO, Panneau.TAILLE).encloses(cadre), "le village tient dans le panneau en %s" % code)
		for c: Control in [v.maitrise_titre, v.maitrise_barre, v.maitrise_auto, v.tout_seul]:
			verifier(cadre.encloses(c.get_global_rect()), "Maîtrise dans le village en %s" % code)
		verifier(v.maitrise_titre.get_global_rect().end.x <= v.maitrise_barre.get_global_rect().position.x
			and v.maitrise_barre.get_global_rect().end.x <= v.maitrise_auto.get_global_rect().position.x,
			"titre, jauge et interrupteur sans chevauchement en %s" % code)
		verifier(not v.paysage.get_global_rect().intersects(v.maitrise.get_global_rect()), "le paysage reste dégagé")
		verifier(cadre.encloses(hausse.get_global_rect()), "offre entière en %s" % code)
	_demonter()
	Langues.choisir(langue)
