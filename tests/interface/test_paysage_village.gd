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
		verifier(facade.is_visible_in_tree() and facade.texture == Village.Paysage.Decoration.batiment(id, 1), "illustration " + id)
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
	cas._cliquer(mine.get_node("Enseigne"))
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
		cas._cliquer(v.cibles.mine.get_node("Enseigne"))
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


func test_trois_apparences_niveau_ecrit_et_fete() -> void:
	_ouvrir()
	for poste: Dictionary in p.postes():
		p.crediter(poste.ressource, p.reglages.plafond_stock)
	var mine: Button = v.cibles.mine
	var facade := mine.get_node("Facade") as TextureRect
	var vues := {}
	for niveau: int in range(1, 11):
		p.village.niveaux.mine = niveau
		vue.rafraichir()
		cas._disposer(vue)
		vues[facade.texture] = vues.get(facade.texture, 0) + 1
		var plaque := mine.get_node("Enseigne") as Panel
		var ecrit := plaque.get_node("Niveau") as Label
		verifier_egal(ecrit.text, Langues.texte("FICHE_NIVEAU", [niveau]), "niveau écrit sur la pancarte")
		verifier(plaque.get_global_rect().encloses(ecrit.get_global_rect()), "niveau %d dans la pancarte" % niveau)
	verifier_egal(vues.values(), [3, 4, 3], "trois apparences : niveaux 1 à 3, 4 à 7, 8 à 10")
	p.village.niveaux.mine = 1
	vue.rafraichir()
	cas._cliquer(mine)
	cas._cliquer(v.lignes.mine.hausse)
	verifier_egal([p.village.niveaux.mine, v.paysage._fete], [2, "mine"], "l’amélioration payée se fête")
	for i: int in 45:
		v.paysage._process(1.0 / 30)
	verifier(v.paysage._fete.is_empty(), "la fête s’arrête seule")
	_fermer()


func test_pancartes_separees_et_page_cachee_sans_images() -> void:
	_ouvrir()
	var paysage := v.paysage
	for code: String in Langues.CODES:
		Langues.choisir(code)
		vue.rafraichir()
		cas._disposer(vue)
		var cadres: Array[Rect2] = [paysage.couveuse.get_global_rect()]
		for id: String in p.village.niveaux:
			var plaque := v.cibles[id].get_node("Enseigne") as Control
			for autre: Rect2 in cadres:
				verifier(not autre.intersects(plaque.get_global_rect()), "pancarte dégagée %s %s" % [code, id])
			cadres.append(plaque.get_global_rect())
			# Les ouvriers sont peints avant la pancarte : aucun ne la cache.
			verifier(plaque.get_index() > v.lignes[id].equipe.get_index(), "pancarte devant l’équipe " + id)
	var facade := v.cibles.mine.get_node("Facade") as TextureRect
	verifier(facade.texture != null and paysage._ailes != null, "images chargées page ouverte")
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.EXPEDITION])
	verifier(facade.texture == null and paysage._ailes == null and paysage._nid == null, "images relâchées page cachée")
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.VILLAGE])
	verifier(facade.texture != null, "images de retour")
	_fermer()


func test_un_ouvrier_a_la_fois_part_et_revient_sans_passer_sous_une_pancarte() -> void:
	_ouvrir()
	var equipe: Node2D = v.lignes.ferme.equipe
	verifier_egal(equipe.get_child_count(), 2, "deux ouvriers à la ferme")
	var sortis := {}
	var loin := 0.0
	for i: int in 2000:
		v.paysage._process(1.0 / 30)
		var croises := 0
		for id: String in ["mine", "ferme"]:
			for mon: Node2D in v.lignes[id].equipe.get_children():
				croises += int(mon.global_position.y - v.paysage.global_position.y > 200)
		verifier(croises <= 1, "jamais deux Mons au même endroit du carrefour")
		var dehors := 0
		for j: int in 2:
			var ecart := (equipe.get_child(j) as Node2D).position.distance_to(v.paysage._place("ferme", j))
			loin = maxf(loin, ecart)
			if ecart > 1.0:
				dehors += 1
				sortis[j] = true
		verifier(dehors <= 1, "un seul ouvrier dehors")
	verifier(sortis.size() == 2 and loin > 60, "chacun son tour jusqu’au bout du chemin")
	for code: String in Langues.CODES:
		Langues.choisir(code)
		vue.rafraichir()
		cas._disposer(vue)
		for id: String in p.village.niveaux:
			var trajet := v.paysage._trajet(id, 0)
			for pas: int in 60:
				var pied: Vector2 = Village.Paysage._sur(trajet, pas * 4.0)
				var corps := Rect2(pied - Vector2(18, 46), Vector2(36, 46))
				for autre: String in p.village.niveaux:
					var plaque := (v.cibles[autre].get_node("Enseigne") as Control).get_global_rect()
					plaque.position -= v.paysage.global_position
					verifier(not corps.intersects(plaque), "%s : le Mon de %s visible devant %s" % [code, id, autre])
	_fermer()
