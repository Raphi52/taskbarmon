## Vrai panneau et événements Godot : une façade, son équipe et son enseigne
## doivent mener au même poste. Aucun appel direct à l'action de la page.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Souris := preload("res://tests/interface/test_village.gd")
const Panneau := Souris.Panneau
const Village := Panneau.FicheMon.Village
const Langues := Panneau.Langues

var cas := Souris.new()
var p := cas.p
var vue := cas.panneau
var v: Village
var locale := TranslationServer.get_locale()


func _ouvrir() -> void:
	Langues.choisir("fr")
	cas._monter()
	DepartTrio.nouvelle(p)
	for id: String in ["patatou", "capioche", "bricolin", "poelpe", "patatou"]:
		p.ajouter_creature(id, 1, 0, "capture")
	for i: int in 5:
		verifier(p.deplacer(4 + i, ["ferme", "mine", "atelier", "cuisine", "ferme"][i]), "installer les ouvriers")
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.VILLAGE])
	cas._cliquer(vue.fiche_mon._boutons[4])
	v = vue.fiche_mon.village


func _fermer() -> void:
	cas._demonter()
	TranslationServer.set_locale(locale)


func _touche(touche: Key) -> void:
	for appui: bool in [true, false]:
		var evt := InputEventKey.new()
		evt.keycode = touche
		evt.pressed = appui
		cas.vue.push_input(evt, true)
	cas._disposer(vue)


func _verifier_effectifs() -> void:
	for id: String in p.village.niveaux:
		var attendus: Array[int] = []
		for c: Dictionary in p.creatures:
			if c.poste == id:
				attendus.append(c.uid)
		var presents: Array[int] = []
		for mon: Village.Paysage.Ouvrier in v.lignes[id].equipe.get_children():
			presents.append(mon.uid)
			verifier_egal(mon.choisi, mon.uid == v.uid, "marque de sélection du Mon")
			verifier(v.cibles[id].get_global_rect().has_point(mon.global_position), "pieds sur la cible " + id)
		verifier_egal(presents, attendus, "ouvriers réels " + id)
		verifier(v.lignes[id].etat.text.contains("%d/%d" % [presents.size(), p.village.places(id)]), "occupation " + id)


func test_clic_sur_les_facades_depot_sur_les_ouvriers_et_previsions() -> void:
	_ouvrir()
	for id: String in ["mine", "cuisine", "atelier", "ferme"]:
		var cible: Button = v.cibles[id]
		var facade := cible.get_node("Facade") as TextureRect
		verifier(facade.is_visible_in_tree() and facade.texture == Village.Style.illustration(id), "illustration " + id)
		cas._cliquer(facade)
		verifier_egal(p.trouver(4).poste, id, "clic sur le bâtiment " + id)
		_verifier_effectifs()
	for id: String in ["mine", "cuisine", "atelier", "ferme"]:
		var avant := p.vers_dict()
		var depart: String = p.trouver(4).poste
		var projet := p.prevoir(4, id)
		var ouvrier: Node2D = v.lignes[id].equipe.get_child(0)
		cas._bouger(vue.fiche_mon._boutons[4].get_global_rect().get_center())
		cas._appuyer(true)
		cas._bouger(cas.souris + Vector2(26, 0), true)
		cas._bouger(ouvrier.global_position - Vector2(0, 15), true)
		verifier_egal(cas.vue.gui_get_drag_data(), 4, "glisser le bon Mon")
		verifier(v.paysage.depot and v.paysage._destination == id and not v.paysage._refusee, "destination marquée " + id)
		for poste: String in [depart, id]:
			var gain := "%s → %s" % [Langues.taux(p.revenus()[poste]), Langues.taux(projet.revenus[poste])]
			verifier_egal(v.lignes[poste].taux.text, Langues.texte("VILLAGE_TAUX", [gain]), "avant dépôt " + poste)
		verifier_egal(p.vers_dict(), avant, "le survol laisse la partie intacte")
		cas._appuyer(false)
		cas._bouger(Vector2.ZERO)
		verifier(not v.paysage.depot and v.paysage._destination.is_empty(), "marques effacées après le dépôt")
		verifier_egal(p.trouver(4).poste, id, "dépôt sur l’ouvrier " + id)
		verifier_egal(p.revenus(), projet.revenus, "prévision réalisée")
		_verifier_effectifs()
	_fermer()


func test_focus_refus_reserve_tout_auto_et_pause() -> void:
	_ouvrir()
	var mine: Button = v.cibles.mine
	var mon: Village.Paysage.Ouvrier = v.lignes.mine.equipe.get_child(0)
	verifier(v.paysage.is_processing(), "paysage animé dans Village")
	var phase := mon._phase
	var pied := mon.global_position
	v.paysage._process(0.1)
	verifier(mon._phase != phase and mon.global_position == pied, "travail local, ancré au sol")
	mine.grab_focus()
	verifier(v.lignes.mine.detail.is_visible_in_tree() and v.lignes.mine.taux.text.contains("→"), "prévision clavier")
	_touche(KEY_RIGHT)
	verifier(v.cibles.ferme.has_focus() and v.selection == "ferme", "focus sur la ferme")
	_touche(KEY_LEFT)
	verifier(mine.has_focus() and v.selection == "mine", "retour à la mine")
	_touche(KEY_ENTER)
	verifier_egal(p.trouver(4).poste, "mine", "affectation au clavier")
	cas._cliquer(v.cibles.aventure)
	verifier_egal(v.aide.text, Langues.texte("VILLAGE_TRIO"), "trio plein")
	cas._cliquer(v.cibles.reserve)
	verifier_egal(p.trouver(4).consigne, "reserve", "mise en réserve")
	_verifier_effectifs()
	for uid: int in [6, 7]:
		verifier(p.deplacer(uid, "mine"), "remplir la mine")
	vue.rafraichir()
	cas._cliquer(mine)
	verifier_egal(v.aide.text, Langues.texte("VILLAGE_PLEIN"), "mine complète")
	verifier(v.paysage._destination == "mine" and v.paysage._refusee, "la mine complète porte la marque du refus")
	verifier_egal(p.trouver(4).consigne, "reserve", "refus sans éviction")
	cas._cliquer(v.tout_auto)
	for c: Dictionary in p.creatures:
		verifier_egal(c.consigne, "auto", "tout auto")
	_verifier_effectifs()
	cas._cliquer(vue.fiche_mon.competences)
	verifier(not v.paysage.is_processing(), "arrêt sous les compétences")
	cas._cliquer(vue.fiche_mon.competences)
	verifier(v.paysage.is_processing(), "reprise au retour")
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.EXPEDITION])
	verifier(not v.paysage.is_processing(), "arrêt hors de la fiche")
	_fermer()


func _controler_textes(contexte: String) -> void:
	var panneau := Rect2(Vector2.ZERO, Vector2(cas.vue.size))
	verifier_egal(vue.size, Vector2(Panneau.TAILLE), "taille du panneau " + contexte)
	for controle: Control in v.find_children("*", "Control", true, false):
		if not controle.is_visible_in_tree() or not (controle is Label or controle is Button):
			continue
		var texte: String = controle.text
		var cadre := controle.get_global_rect()
		var minimum := controle.get_combined_minimum_size()
		var info := "%s %s · %s pour %s" % [contexte, texte, cadre, minimum]
		verifier(panneau.encloses(cadre) and v.get_global_rect().encloses(cadre), "dans le panneau " + info)
		verifier(not controle.clip_text and controle.size.x >= minimum.x and controle.size.y >= minimum.y, "texte entier " + info)
	for id: String in p.village.niveaux:
		var cible: Button = v.cibles[id]
		var plaque := cible.get_node("Enseigne") as Panel
		var taux: Label = v.lignes[id].taux
		var police := cible.get_theme_font("font")
		var largeur := police.get_string_size(cible.text, HORIZONTAL_ALIGNMENT_LEFT, -1, cible.get_theme_font_size("font_size")).x
		verifier(cible.get_global_rect().encloses(plaque.get_global_rect()), "enseigne sur sa cible " + id + contexte)
		verifier(plaque.size.x >= maxf(largeur, taux.get_combined_minimum_size().x) + 12, "marges " + id + contexte)
		verifier(taux.position.y + taux.get_combined_minimum_size().y <= cible.size.y - 5, "filet sous le gain " + id + contexte)


func test_offre_depuis_expedition_et_achat_au_clavier() -> void:
	_ouvrir()
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.EXPEDITION])
	cas._cliquer(vue.expedition._boutons.village)
	var offre: Button = v.lignes.mine.hausse
	verifier(v.is_visible_in_tree() and v.selection == "mine" and v.objectif == "mine", "objectif au retour")
	verifier(offre.is_visible_in_tree() and offre.disabled and offre.text.contains("0 / 12 Minerai"), "prix non couvert")
	cas._cliquer(offre)
	verifier_egal(p.village.niveaux.mine, 1, "aucun achat à découvert")
	p.crediter("minerai", 12)
	vue.rafraichir()
	v.cibles.mine.grab_focus()
	_touche(KEY_DOWN)
	verifier(offre.has_focus() and not offre.disabled and offre.text.contains("Payer 12 Minerai"), "paiement clavier")
	var gain: float = p.revenus().mine
	_touche(KEY_ENTER)
	verifier_egal(p.ressources.minerai, 0.0, "débit unique")
	verifier(p.revenus().mine > gain and v.lignes.mine.taux.text == Langues.texte("VILLAGE_TAUX", [Langues.taux(p.revenus().mine)]),
		"vrai gain après achat")
	verifier_egal(v._effet.text, "Mine · " + Village.benefice(3, 4, 0, 20), "bilan de l’amélioration")
	_fermer()


func test_trajet_vers_chaque_offre_et_textes_des_trois_langues() -> void:
	_ouvrir()
	for poste: Dictionary in p.postes():
		p.crediter(poste.ressource, p.reglages.plafond_stock)
	for code: String in Langues.CODES:
		Langues.choisir(code)
		vue.rafraichir()
		cas._disposer(vue)
		for poste: Dictionary in p.postes():
			var id: String = poste.id
			var cible: Button = v.cibles[id]
			var depart := cible.get_global_rect().get_center()
			cas._bouger(depart)
			cas._disposer(vue)
			_controler_textes(code + " prévision " + id)
			var achat: Button = v.lignes[id].hausse
			var arrivee := achat.get_global_rect().get_center()
			for i: int in range(1, 21):
				cas._bouger(depart.lerp(arrivee, i / 20.0))
				verifier(achat.is_visible_in_tree(), "garder l’offre " + id + " depuis le bâtiment")
			var avant: float = p.ressources[poste.ressource]
			var offre := p.village.amelioration(id)
			if offre.is_empty():
				verifier(achat.disabled and achat.text == Langues.texte("VILLAGE_MAX"), "plafond " + id)
				cas._cliquer(achat)
				verifier_egal(p.ressources[poste.ressource], avant, "pas de paiement au maximum")
			else:
				var prix: int = offre.cout[poste.ressource]
				verifier(achat.text.contains("%d %s" % [prix, Langues.ressource(poste.ressource)]), "prix " + id)
				cas._cliquer(achat)
				verifier_egal(p.ressources[poste.ressource], avant - prix, "coût " + id)
				verifier_egal(p.village.places(id), offre.places, "places " + id)
				verifier_egal(p.village.bonus(id), offre.bonus, "bonus " + id)
			_controler_textes(code + " achat " + id)
	_fermer()


func test_cinq_ouvriers_et_sortie_vers_un_poste_vide() -> void:
	_ouvrir()
	p.crediter("minerai", 57)
	vue.rafraichir()
	cas._bouger(v.cibles.mine.get_global_rect().get_center())
	cas._disposer(vue)
	for i: int in 2:
		cas._cliquer(v.lignes.mine.hausse)
	verifier(p.deplacer(8, "mine"), "installer le huitième Mon hors des sept lignes affichées")
	for uid: int in [6, 7, 4]:
		cas._cliquer(vue.fiche_mon._boutons[uid])
		cas._cliquer(v.cibles.mine)
	_verifier_effectifs()
	var equipe: Node2D = v.lignes.mine.equipe
	verifier_egal(equipe.get_child_count(), 5, "la mine agrandie accueille les cinq Mons")
	var precedent := -INF
	for dessin: Village.Paysage.Ouvrier in equipe.get_children():
		verifier(dessin.global_position.x - precedent >= 30, "silhouettes distinctes")
		precedent = dessin.global_position.x
	for code: String in Langues.CODES:
		Langues.choisir(code)
		vue.rafraichir()
		cas._bouger(v.cibles.ferme.get_global_rect().get_center())
		cas._disposer(vue)
		_controler_textes(code + " mine pleine")
		verifier(v.lignes.mine.taux.text.contains("→"), "baisse annoncée à la mine")
	cas._cliquer(v.cibles.ferme.get_node("Enseigne"))
	verifier_egal(p.trouver(4).poste, "ferme", "un clic sur l’enseigne du poste vide l’affecte")
	_verifier_effectifs()
	_fermer()
