## La page Fabrication par la souris : choisir, compter, commander, annuler, retrouver sa pièce.
extends "res://tests/cas_de_test.gd"

const Souris := preload("res://tests/interface/test_village.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Langues := Panneau.Langues
const Objets := Panneau.Atelier.Objets

var cas := Souris.new()
var p := cas.p
var a: Panneau.Atelier
var langue := TranslationServer.get_locale()


func _ouvrir(stock := 100.0) -> void:
	Langues.choisir("fr")
	p.butin_actif = false # La première pièce du banc doit venir de la commande.
	cas._monter()
	for r: String in p.ressources:
		p.ressources[r] = stock
	cas._cliquer(cas.panneau._boutons_onglets[Panneau.Onglet.ATELIER])
	a = cas.panneau.atelier
	verifier(a.is_visible_in_tree() and not cas.panneau.fiche_mon.visible, "page à part")


func _fin() -> void:
	cas._demonter()
	TranslationServer.set_locale(langue)


static func _largeur(b: Button) -> float:
	return b.get_theme_font("font").get_multiline_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x


## Aucun texte ne déborde de sa place, aucune cible ne sort du panneau.
static func debordements(page: Control) -> Array[String]:
	var ecarts: Array[String] = []
	var panneau := Rect2(Vector2.ZERO, Panneau.TAILLE)
	for c: Control in page.find_children("*", "Control", true, false):
		# Une grille dépasse de sa fenêtre de défilement, c'est son rôle.
		var defile := c is ScrollBar or c is GridContainer or c.get_parent() is GridContainer or c.get_parent() is ScrollContainer
		if not c.is_visible_in_tree() or defile or c.size.x < 3.0 or c.size.y < 3.0:
			continue
		var texte: String = str(c.get("text")) if c is Label or c is Button else ""
		if not panneau.encloses(c.get_global_rect().grow(-1)):
			ecarts.append("hors du panneau : %s %s" % [c.name, texte])
		if c is Label and c.autowrap_mode != TextServer.AUTOWRAP_OFF:
			if c.get_line_count() * c.get_line_height() > c.size.y:
				ecarts.append("trop haut : " + texte)
		elif c is Button and c.clip_text and _largeur(c) > c.size.x - c.get_theme_stylebox("normal").get_minimum_size().x + 0.5:
			ecarts.append("texte coupé : " + texte)
		elif c is Button and texte != "" and c.get_combined_minimum_size().y > c.size.y + 0.5:
			ecarts.append("bouton trop bas : " + texte)
		elif texte != "" and c.get_combined_minimum_size().x > c.size.x + 0.5:
			ecarts.append("trop large (%.0f > %.0f) : %s" % [c.get_combined_minimum_size().x, c.size.x, texte])
	return ecarts


## Les textes sous 11 px : la règle de lisibilité de toutes les pages.
static func petits(page: Control) -> Array[String]:
	var trouves: Array[String] = []
	for c: Control in page.find_children("*", "Control", true, false):
		if (c is Label or c is Button) and c.is_visible_in_tree() and c.text != "" and c.get_theme_font_size("font_size") < 11:
			trouves.append("%s (%d px)" % [c.text, c.get_theme_font_size("font_size")])
	return trouves


func _verifier_soldes(etat: String, oeufs_chauffes: int, festin: bool) -> void:
	var avant := p.vers_dict().duplicate(true)
	var village := cas.panneau.fiche_mon.village
	var bruts := p.revenus()
	var cout := p.carburant.cout_surchauffe_par_heure()
	for code: String in Langues.CODES:
		Langues.choisir(code)
		cas.panneau.rafraichir()
		village.actualiser(1)
		for poste: Dictionary in p.postes():
			var res: String = poste.ressource
			var net: float = bruts[poste.id] - oeufs_chauffes * cout.get(res, 0.0)
			if res == "plats" and festin:
				net -= p.carburant.plats_par_heure(p.village.niveaux.cuisine)
			var contexte := "%s %s %s" % [etat, code, res]
			var taux: Label = village.lignes[poste.id].taux
			var stock: Label = a.stocks[res]
			verifier_egal(taux.text, Langues.texte("VILLAGE_TAUX", [Langues.taux(net)]), "Village " + contexte)
			verifier(stock.is_visible_in_tree(), "stock visible " + contexte)
			verifier_egal(stock.text, "%d  %s" % [floori(p.ressources[res]), taux.text], "Fabrication " + contexte)
		verifier_egal(debordements(a), [] as Array[String], "place des soldes " + etat + " " + code)
		verifier_egal(p.vers_dict(), avant, "affichage sans effet " + etat + " " + code)


func test_soldes_nets_du_village_dans_les_trois_langues() -> void:
	_ouvrir()
	for mon: Dictionary in p.creatures:
		if mon.poste != "":
			verifier(p.deplacer(mon.uid, "reserve"), "sans travailleur")
	p.oeuf = {"espece": "capioche", "avancement": 0.0, "duree": 3600.0}
	p.activer_festin(true)
	verifier(p.choisir_surchauffe(3), "surchauffe maximale")
	_verifier_soldes("un œuf", 1, true)
	p.ressources.outils = 0.0
	_verifier_soldes("surchauffe en pause", 0, true)
	p.ressources.plats = 0.0
	_verifier_soldes("tout en pause", 0, false)
	p.ressources.outils = 100.0
	_verifier_soldes("reprise sans Festin", 1, false)
	p.ressources.plats = 100.0
	_verifier_soldes("reprise complète", 1, true)
	for res: String in p.cout_couveuse_2():
		p.ressources[res] += p.cout_couveuse_2()[res]
	verifier(p.debloquer_couveuse_2(), "deuxième place achetée")
	p.oeufs[1] = p.oeuf.duplicate()
	_verifier_soldes("deux œufs", 2, true)
	p.oeufs[1].avancement = p.oeufs[1].duree
	p.choisir_surchauffe(2)
	var mineur := p.ajouter_creature("capioche", 12, 0, "capture")
	verifier(p.deplacer(mineur.uid, "mine"), "mineur affecté")
	verifier(p.revenus().mine > p.carburant.cout_surchauffe_par_heure().minerai, "mine excédentaire")
	_verifier_soldes("solde positif et un œuf terminé", 1, true)
	_fin()


func test_chaque_recette_s_achete_dans_les_trois_langues() -> void:
	_ouvrir(9999.0)
	# Les recettes T2 (carte 4) et T3 (carte 8) se commandent une fois ces cartes ouvertes.
	p.aventure.niveau_debloque = 10
	var numero := 0
	for code: String in Langues.CODES:
		Langues.choisir(code)
		cas.panneau.rafraichir()
		var dessins := {}
		for id: String in p.atelier.recettes:
			var modele: Dictionary = p.atelier.recettes[id]
			var b: Button = a.boutons[id]
			var image: Texture2D = b.get_meta("vue").image.texture
			verifier(image != null and not dessins.has(image), id + " a son dessin")
			dessins[image] = true
			var contexte := code + " " + id
			cas._cliquer(a.onglets[a.page_de(id)])
			verifier(b.is_visible_in_tree(), "sur sa page " + contexte)
			cas._cliquer(b)
			verifier(a.recette == id and b.button_pressed and a.illustration.texture == image, "choisie " + contexte)
			verifier_egal([a.nom.text, a.detail.text], [Objets.nom(id), Objets.detail(id)], "textes " + contexte)
			verifier(a.effet.text.contains(str(roundi(100 * modele.bonus))), "effet " + contexte)
			var attendus := {}
			for ressource: String in modele.cout:
				attendus[Langues.ressource(ressource)] = "%s/%d" % [Langues.nombre(floorf(p.ressources[ressource])), modele.cout[ressource]]
			var affiches := {}
			for vue: Dictionary in a.ingredients:
				var visible: bool = vue.titre.is_visible_in_tree()
				verifier(vue.compte.is_visible_in_tree() == visible and vue.case.is_visible_in_tree() == visible,
					"icône, nom et quantité ensemble " + contexte)
				if visible:
					verifier(not affiches.has(vue.titre.text), "ingrédient unique " + contexte)
					affiches[vue.titre.text] = vue.compte.text
			verifier_egal(affiches, attendus, "tous les ingrédients et leurs stocks " + contexte)
			verifier_egal(debordements(a), [] as Array[String], "place des textes " + contexte)
			verifier_egal(petits(a), [] as Array[String], "textes lisibles " + contexte)
			cas._cliquer(a.fabriquer)
			numero += 1
			verifier(a.commandes[0].ligne.visible and a.commandes[0].titre.text == a.nom.text, "commande visible " + contexte)
			p.atelier.avancer(modele.secondes)
			cas.panneau._process(1)
			verifier_egal(p.atelier.pieces.get(numero), id, "livrée " + contexte)
			verifier_egal(a.dernieres[0].contenu, {"id": numero}, "première des dernières pièces " + contexte)
	_fin()


func test_recette_verrouillee_file_vide_indique_la_carte_requise() -> void:
	_ouvrir(9999.0)
	p.aventure.niveau_debloque = 1
	for code: String in Langues.CODES:
		Langues.choisir(code)
		cas.panneau.rafraichir()
		for id: String in ["arrosoir", "gants"]:
			cas._cliquer(a.onglets[a.page_de(id)])
			cas._cliquer(a.boutons[id])
			var carte := Langues.texte("ATELIER_CARTE", [p.atelier.carte_requise(id)])
			verifier(a.recette == id and a.fabriquer.disabled and a.fabriquer.text == carte
				and not a.fabriquer.text.contains(Langues.texte("ATELIER_PLEIN")), "carte requise " + code + " " + id)
			cas._cliquer(a.fabriquer)
			verifier(p.atelier.file.is_empty(), "aucune commande verrouillée")
	_fin()


func test_deux_pages_de_trois_emplacements() -> void:
	_ouvrir()
	verifier_egal(a.boutons.size(), 24, "toutes les recettes")
	var visibles := func() -> Array:
		return a.boutons.keys().filter(func(id: String) -> bool: return a.boutons[id].is_visible_in_tree()) \
			.map(func(id: String) -> String: return p.atelier.recettes[id].emplacement)
	for i: int in 2:
		cas._cliquer(a.onglets[i])
		var places: Array = visibles.call()
		var attendues: Array = [["main", "corps", "tete"], ["cou", "dos", "pieds"]][i]
		verifier_egal([places.size(), attendues.map(func(place: String) -> int: return places.count(place))], [12, [4, 4, 4]], "page %d" % i)
		verifier(a.onglets[i].button_pressed and not a.onglets[1 - i].button_pressed, "onglet %d allumé seul" % i)
	verifier_egal(a.recette, p.atelier.recettes.keys()[0], "feuilleter garde la recette choisie")
	a.onglets[0].grab_focus()
	cas._touche(KEY_ENTER)
	verifier(a.pages[0].visible and not a.pages[1].visible, "onglet au clavier")
	_fin()


func test_annulation_indique_la_place_a_liberer() -> void:
	_ouvrir()
	verifier(p.fabriquer("brassard", 2), "commande double")
	p.ressources.recolte = p.reglages.plafond_stock - 5.5
	a.actualiser()
	var b: Button = a.commandes[0].annuler
	verifier(b.disabled and b.tooltip_text.contains("1 " + Langues.ressource("recolte")), "une unité à libérer")
	p.ressources.recolte -= 0.5
	a.actualiser()
	verifier(not b.disabled and b.tooltip_text.contains("+8") and b.tooltip_text.contains("+6"), "remboursement complet")
	cas._cliquer(b)
	verifier(p.atelier.file.is_empty() and p.ressources.recolte == p.reglages.plafond_stock, "annulée sans perte")
	_fin()


func test_essence_seule_manquante_puis_prix_de_trois_arrosoirs() -> void:
	_ouvrir()
	p.aventure.niveau_debloque = p.atelier.carte_requise("arrosoir")
	p.ressources.recolte = 101.75
	p.ressources.minerai = 93.25
	for code: String in Langues.CODES:
		Langues.choisir(code)
		p.ressources.essence_rivages = 1.75
		cas.panneau.rafraichir()
		cas._cliquer(a.boutons.arrosoir)
		var essence := Langues.ressource("essence_rivages")
		verifier_egal([a.fabriquer.disabled, a.fabriquer.text], [true, Langues.texte("ATELIER_MANQUE", [Langues.nombre(0.25) + " " + essence])],
			"seule l'Essence manque, au centième près " + code)
		var manquants := {}
		for vue: Dictionary in a.ingredients:
			if vue.compte.is_visible_in_tree() and vue.compte.get_theme_color("font_color") == Panneau.Atelier.MANQUE:
				manquants[vue.titre.text] = vue.compte.text
		verifier_egal(manquants, {essence: "1/2"}, "stock insuffisant en rouge " + code)
		p.ressources.essence_rivages = 6.75
		a.actualiser()
		cas._cliquer(a.maximum)
		verifier(a.quantite == 3 and not a.fabriquer.disabled, "maximum limité par l'Essence " + code)
		var prix := {}
		for vue: Dictionary in a.ingredients:
			if vue.compte.is_visible_in_tree():
				verifier_egal(vue.compte.get_theme_color("font_color"), Panneau.Atelier.ASSEZ, "stock suffisant " + code)
				prix[vue.titre.text] = vue.compte.text
		verifier_egal(prix, {Langues.ressource("recolte"): "101/72", Langues.ressource("minerai"): "93/48",
			essence: "6/6"}, "trois fois le coût, stocks inchangés " + code)
	_fin()


func test_manques_multiples_lisibles_avec_essence() -> void:
	_ouvrir(0.0)
	p.aventure.niveau_debloque = p.atelier.carte_requise("gants")
	cas._cliquer(a.boutons.gants)
	for code: String in Langues.CODES:
		Langues.choisir(code)
		for plats: int in [0, 70]:
			p.ressources.plats = float(plats)
			cas.panneau.rafraichir()
			var manques := ["130 " + Langues.ressource("recolte")]
			if plats == 0:
				manques.append("70 " + Langues.ressource("plats"))
			manques.append("3 " + Langues.ressource("essence_hauteurs"))
			var attendu := Langues.texte("ATELIER_MANQUE", [" + ".join(manques)])
			verifier_egal(a.fabriquer.text.replace("\n", " "), attendu, "manques complets " + code)
			verifier_egal(debordements(a), [] as Array[String], "manques entiers " + code)
			verifier_egal(a.fabriquer.size, Vector2(308, 50), "le bouton garde sa place " + code)
			verifier(a.fabriquer.get_theme_font_size("font_size") >= 14 and a.fabriquer.text.count("\n") <= 1,
				"manques lisibles " + code + " " + attendu)
	_fin()


func test_essence_limite_la_quantite_et_se_paie_avec_la_commande() -> void:
	_ouvrir(1000.0)
	cas._cliquer(a.boutons.arrosoir)
	verifier(a.fabriquer.disabled and a.fabriquer.text == "Débloquer la carte 4", "palier encore fermé")
	p.aventure.niveau_debloque = 4
	p.ressources.essence_rivages = 0.0
	a.actualiser()
	var prix := p.atelier.prix("arrosoir", 2)
	verifier(a.fabriquer.disabled and a.fabriquer.text.contains("Essence des Rivages"), "manque visible")
	cas._cliquer(a.fabriquer)
	verifier(p.atelier.file.is_empty(), "pas de commande partielle")
	p.ressources.essence_rivages = float(prix.essence_rivages)
	cas.panneau._process(1)
	cas._cliquer(a.maximum)
	verifier_egal(a.quantite, 2, "le troisième ingrédient limite la commande")
	var stock := p.ressources.duplicate()
	for i: int in prix.size():
		var id: String = prix.keys()[i]
		verifier_egal(a.ingredients[i].compte.text, "%s/%d" % [Langues.nombre(floorf(stock[id])), prix[id]], "prix double " + id)
	cas._cliquer(a.fabriquer)
	for id: String in prix:
		verifier_egal(p.ressources[id], stock[id] - prix[id], "débit " + id)
	verifier(a.fabriquer.disabled and a.ingredients[2].compte.text.begins_with("0/"), "stock actualisé")
	cas._cliquer(a.boutons.brassard)
	verifier(not a.ingredients[2].ligne.visible and not a.ingredients[2].case.is_visible_in_tree()
		and not a.ingredients[2].titre.is_visible_in_tree() and not a.ingredients[2].compte.is_visible_in_tree(), "pas d'Essence résiduelle")
	_fin()


func test_quantite_prix_et_annulation() -> void:
	_ouvrir()
	var journal := [0]
	a.modification.connect(func() -> void: journal[0] += 1)
	cas._cliquer(a.boutons.brassard)
	verifier(a.moins.disabled and a.nombre.text == "1", "on part d'une pièce")
	cas._cliquer(a.plus)
	cas._cliquer(a.plus)
	cas._cliquer(a.moins)
	verifier_egal([a.nombre.text, a.ingredients[0].compte.text, a.ingredients[1].compte.text], ["2", "100/8", "100/6"], "prix de deux")
	cas._cliquer(a.maximum)
	verifier_egal([a.quantite, a.ingredients[0].compte.text], [25, "100/100"], "tout ce qu'on peut payer")
	verifier(a.plus.disabled and a.maximum.disabled and a.fabriquer.text.contains("×25"), "au maximum")
	cas._cliquer(a.boutons.casque)
	verifier_egal(a.quantite, 1, "chaque recette repart de un")
	cas._cliquer(a.plus)
	cas._cliquer(a.fabriquer)
	verifier_egal([p.atelier.file[0].nombre, p.ressources.minerai, p.ressources.outils, a.quantite], [2, 88.0, 96.0, 1], "deux casques payés")
	p.atelier.avancer(18 + 9)
	cas.panneau._process(1)
	verifier_egal([a.commandes[0].case.etat.nombre, a.commandes[0].jauge.value], [1, 50.0], "il en reste un, à moitié fait")
	verifier_egal(a.commandes[0].reste.text, "9 s", "temps restant")
	cas._cliquer(a.commandes[0].annuler)
	verifier_egal([p.atelier.file.size(), p.atelier.pieces.size(), p.ressources.minerai, p.ressources.outils], [0, 1, 94.0, 98.0], "un casque gardé, un remboursé")
	verifier(a._vide.visible and not a.commandes[0].ligne.visible, "file vide expliquée")
	verifier_egal(journal[0], 2, "une sauvegarde par geste accepté")
	_fin()


func test_annuler_stock_plein_puis_depenser_et_reessayer() -> void:
	_ouvrir()
	verifier(p.fabriquer("brassard", 3) and p.fabriquer("casque"), "deux commandes")
	p.atelier.avancer(18)
	a.actualiser()
	var journal := [0]
	a.modification.connect(func() -> void: journal[0] += 1)
	var ligne := a.commandes[0]
	# Le stock se remplit entre l'affichage du bouton et le clic.
	p.crediter("recolte", p.reglages.plafond_stock)
	var stock := p.ressources.duplicate()
	var atelier := p.atelier.vers_dict()
	cas._cliquer(ligne.annuler)
	var messages := {"en": "No room", "fr": "Manque de place", "zh_CN": "空间不足"}
	for code: String in Langues.CODES:
		Langues.choisir(code)
		cas.panneau.rafraichir()
		verifier(ligne.annuler.disabled and ligne.reste.text.contains(messages[code]), "motif visible " + code)
		verifier(ligne.annuler.tooltip_text.contains("6 " + Langues.ressource("recolte"))
			and ligne.annuler.accessibility_name.contains(ligne.annuler.tooltip_text), "dépense indiquée " + code)
		verifier(not a.commandes[1].annuler.disabled, "le casque n'utilise pas de récolte " + code)
		verifier_egal(debordements(a), [] as Array[String], "place du message " + code)
		cas._cliquer(ligne.annuler)
	verifier_egal([p.ressources, p.atelier.vers_dict(), journal[0]], [stock, atelier, 0], "refus sans effet ni sauvegarde")
	verifier_egal(ligne.jauge.value, 50.0, "la jauge reste à mi-chemin")
	cas._cliquer(a.boutons.panier)
	cas._cliquer(a.fabriquer)
	var attendu := Langues.texte("ATELIER_ANNULER") + "\n+8 %s · +6 %s" % [Langues.ressource("minerai"), Langues.ressource("recolte")]
	verifier(not ligne.annuler.disabled and ligne.annuler.tooltip_text == attendu,
		"dépenser 6 récoltes réactive aussitôt la croix")
	atelier = p.atelier.vers_dict()
	atelier.file.remove_at(0)
	cas._cliquer(ligne.annuler)
	stock.minerai += 8.0
	stock.outils -= 2.0
	verifier_egal(p.ressources, stock, "panier payé et deux brassards remboursés")
	verifier_egal(p.atelier.vers_dict(), atelier, "casque puis panier, premier brassard livré")
	verifier_egal(journal[0], 2, "une fabrication et une annulation")
	_fin()


func test_reessayer_au_clavier_des_que_les_deux_ingredients_tiennent() -> void:
	_ouvrir(p.reglages.plafond_stock)
	verifier(p.fabriquer("casque") and p.fabriquer("brassard", 2), "deux commandes")
	p.crediter("minerai", 6.25)
	p.crediter("recolte", 3.0)
	cas.panneau._process(1)
	var croix: Button = a.commandes[1].annuler
	verifier(croix.disabled and croix.tooltip_text.contains("1 Minerai + 3 Récolte"), "les deux dépenses en unités entières")
	verifier(p.payer({"recolte": 3}), "récolte libérée")
	cas.panneau._process(1)
	verifier(croix.disabled and not croix.tooltip_text.contains("Récolte"), "un quart de minerai en trop suffit encore")
	verifier(p.payer({"minerai": 1}), "minerai libéré")
	cas.panneau._process(1)
	verifier(not croix.disabled, "réactivée sans refermer l'atelier")
	var stock := p.ressources.duplicate()
	stock.minerai += 8.0
	stock.recolte += 6.0
	var atelier := p.atelier.vers_dict()
	atelier.file.remove_at(1)
	croix.grab_focus()
	cas._touche(KEY_ENTER)
	verifier_egal(p.ressources, stock, "le solde fractionnaire est conservé")
	verifier_egal(p.atelier.vers_dict(), atelier, "seule la deuxième ligne a été annulée")
	_fin()


func test_double_clic_n_annule_pas_la_commande_suivante() -> void:
	_ouvrir()
	verifier(p.fabriquer("casque") and p.fabriquer("panier"), "deux annulations possibles")
	a.actualiser()
	cas._cliquer(a.commandes[0].annuler)
	var atelier := p.atelier.vers_dict()
	var stock := p.ressources.duplicate()
	verifier_egal(atelier.file.size(), 1, "premier clic accepté")
	var appui := InputEventMouseButton.new()
	appui.position = cas.souris
	appui.global_position = cas.souris
	appui.button_index = MOUSE_BUTTON_LEFT
	appui.button_mask = MOUSE_BUTTON_MASK_LEFT
	appui.pressed = true
	appui.double_click = true
	cas.vue.push_input(appui, true)
	cas._appuyer(false)
	verifier_egal(p.ressources, stock, "un seul remboursement au double clic")
	verifier_egal(p.atelier.vers_dict(), atelier, "le panier qui remonte reste en file")
	_fin()


func test_commande_livree_pendant_le_clic_ne_transmet_pas_l_annulation() -> void:
	_ouvrir()
	verifier(p.fabriquer("casque") and p.fabriquer("panier"), "deux commandes")
	a.actualiser()
	cas._bouger(a.commandes[0].annuler.get_global_rect().get_center())
	cas._appuyer(true)
	p.atelier.avancer(18)
	cas.panneau._process(1)
	var atelier := p.atelier.vers_dict()
	var stock := p.ressources.duplicate()
	cas._appuyer(false)
	verifier_egal(p.ressources, stock, "le casque est livré, rien à rembourser")
	verifier_egal(p.atelier.vers_dict(), atelier, "relâcher la croix ne supprime pas le panier")
	_fin()


## Brassard 4 Minerai + 3 Récolte : le manque suit le stock au centième (convention de l'Expédition), le prix reste entier.
func test_manques_au_centieme_jusqu_au_seuil_payable() -> void:
	_ouvrir(0.0)
	cas._cliquer(a.boutons.brassard)
	for code: String in Langues.CODES:
		Langues.choisir(code)
		var minerai := Langues.ressource("minerai")
		var recolte := Langues.ressource("recolte")
		for etape: Array in [
				[1.15, 0.5, "1/4", "%s %s + %s %s" % [Langues.nombre(2.85), minerai, Langues.nombre(2.5), recolte]],
				[1.4, 0.5, "1/4", "%s %s + %s %s" % [Langues.nombre(2.6), minerai, Langues.nombre(2.5), recolte]],
				[1.15, 3.0, "1/4", Langues.nombre(2.85) + " " + minerai],
				[0.0, 2.0, "0/4", "4 %s + 1 %s" % [minerai, recolte]],
				[4.0 - 1.0 / Panneau.Partie.PRECISION, 3.0, "3/4", Langues.nombre(0.01) + " " + minerai],
				[4.0, 3.0 - 1.0 / Panneau.Partie.PRECISION, "4/4", Langues.nombre(0.01) + " " + recolte]]:
			p.ressources.minerai = etape[0]
			p.ressources.recolte = etape[1]
			cas.panneau._process(1)
			var contexte := "%s minerai %s récolte %s" % [code, etape[0], etape[1]]
			verifier_egal([a.ingredients[0].compte.text, a.fabriquer.text.replace("\n", " "), a.fabriquer.disabled],
				[etape[2], Langues.texte("ATELIER_MANQUE", [etape[3]]), true], contexte)
			verifier(not a.fabriquer.text.contains(" 0 ") and a.fabriquer.get_theme_font_size("font_size") >= 14,
				"manque lisible sans zéro " + contexte)
			verifier_egal(debordements(a), [] as Array[String], "sans débordement " + contexte)
		p.ressources.minerai = 4.0
		p.ressources.recolte = 3.0
		cas.panneau._process(1)
		verifier(not a.fabriquer.disabled and a.fabriquer.text.begins_with(Langues.texte("ATELIER_CREER")),
			"actif au seuil exact " + code)
	var avant := p.ressources.duplicate()
	cas._cliquer(a.fabriquer)
	verifier_egal([p.ressources.minerai, p.ressources.recolte, p.atelier.file.size()], [0.0, 0.0, 1], "un brassard payé au prix entier")
	verifier_egal(avant.minerai - p.ressources.minerai, 4.0, "règle de paiement inchangée")
	_fin()


func test_manque_file_pleine_et_achat_refuse() -> void:
	_ouvrir()
	for i: int in p.atelier.capacite:
		verifier(p.fabriquer("maillet", 1 + i), "file remplie")
	p.ressources.recolte = 4.0
	p.ressources.outils = 0.0
	for code: String in Langues.CODES:
		Langues.choisir(code)
		cas.panneau.rafraichir()
		cas._cliquer(a.boutons.panier)
		verifier(a.fabriquer.disabled and a.fabriquer.text == Langues.texte("ATELIER_PLEIN"), "file pleine " + code)
		verifier_egal(debordements(a), [] as Array[String], "cinq commandes " + code)
	p.atelier.avancer(14)
	cas.panneau._process(1)
	Langues.choisir("fr")
	cas.panneau.rafraichir()
	verifier_egal(a.fabriquer.text, "Manque 2 Récolte + 2 Outils", "le manque exact")
	verifier(a.boutons.panier.get_meta("vue").image.modulate.a < 1.0 and a.boutons.maillet.get_meta("vue").image.modulate.a < 1.0,
		"les recettes hors de prix sont en retrait")
	var avant := p.vers_dict()
	cas._cliquer(a.fabriquer)
	verifier_egal(p.vers_dict(), avant, "aucun achat partiel")
	# Une dépense extérieure entre deux gestes : le clic périmé ne passe pas en négatif.
	p.ressources.recolte = 12.0
	p.ressources.outils = 4.0
	a.actualiser()
	cas._cliquer(a.maximum)
	verifier_egal(a.quantite, 2, "deux paniers possibles")
	p.ressources.outils = 2.0
	cas._cliquer(a.fabriquer)
	verifier_egal([p.ressources.outils, a.quantite], [2.0, 1], "refusé puis ramené à ce qu'on peut payer")
	_fin()


func test_chances_de_qualite_dans_les_trois_langues() -> void:
	_ouvrir()
	p.atelier.qualites = Panneau.Partie.lire_json("res://donnees/recettes.json").qualites
	for code: String in Langues.CODES:
		Langues.choisir(code)
		# Épique se débloque au niveau 2, Légendaire au niveau 4.
		for niveau: int in range(1, p.village.niveau_max() + 1):
			p.village.niveaux.atelier = niveau
			a.actualiser()
			var parts := p.atelier.chances(niveau)
			var contexte := "%s niveau %d" % [code, niveau]
			for rang: int in parts.size():
				_verifier_chance(rang, parts[rang], contexte)
			verifier(a.batiment.text.contains(str(niveau)) and a.batiment.text.contains(str(100 - parts[0])), contexte)
	_fin()


func _verifier_chance(rang: int, part: int, contexte: String) -> void:
	var valeur := a.chances[rang]
	var nom := a.noms_qualites[rang]
	var qualite := Objets.qualite(rang, p.atelier.qualites)
	var bonus := Objets.bonus(p.atelier.recettes[a.recette], p.atelier.bonus(a.recette, rang))
	contexte += " " + qualite
	verifier_egal(valeur.text, Objets.pourcent(part / 100.0), "chance " + contexte)
	verifier_egal(nom.text, qualite, "nom " + contexte)
	verifier_egal(valeur.tooltip_text, qualite + "\n" + bonus, "infobulle " + contexte)
	var boite := valeur.get_theme_stylebox("normal") as StyleBoxFlat
	# À 0 %, l'étiquette s'éteint sans perdre sa lisibilité (contraste vérifié plus bas).
	verifier_egal(boite.border_color == Objets.couleur(rang), part > 0, "bord de la qualité, éteint à 0 % " + contexte)
	verifier_egal(boite.bg_color == Panneau.Atelier.Style.ETEINT, part == 0, "fond éteint à 0 % seulement " + contexte)
	verifier(nom.get_theme_font_size("font_size") >= 11, "nom lisible " + contexte)
	var fond := boite.bg_color * valeur.modulate * valeur.self_modulate
	var marge := 3 * valeur.get_global_transform().get_scale().x
	verifier(valeur.get_global_rect().grow(-marge).encloses(nom.get_global_rect()), "nom dans le cadre %s %s %s" % [contexte, valeur.get_global_rect(), nom.get_global_rect()])
	if not is_equal_approx(fond.a, 1.0):
		verifier(false, "fond translucide sous le pourcentage et le nom " + contexte)
		return
	var papier := fond.srgb_to_linear().get_luminance()
	for texte: Label in [valeur, nom]:
		# Le nom hérite de modulate du pourcentage, mais pas de self_modulate.
		var encre := texte.get_theme_color("font_color") * texte.modulate * texte.self_modulate
		if texte == nom:
			encre *= valeur.modulate
		var lettres := fond.blend(encre).srgb_to_linear().get_luminance()
		var contraste := (maxf(papier, lettres) + 0.05) / (minf(papier, lettres) + 0.05)
		verifier(contraste >= 4.5, "%s %s contraste %.2f" % [contexte, texte.text, contraste])


func test_dernieres_pieces_et_acces_au_village() -> void:
	_ouvrir()
	p.atelier._livrer(40, "toque", 3)
	p.atelier._livrer(41, "casque", 0)
	a.actualiser()
	verifier_egal([a.dernieres[0].contenu.id, a.dernieres[1].contenu.id, a.dernieres[1].etat.rang], [41, 40, 3], "les plus récentes d'abord")
	cas._cliquer(a.dernieres[1])
	var sac := cas.panneau.inventaire
	verifier(sac.is_visible_in_tree() and sac.piece == 40 and sac.nom_piece.text == "Toque", "un clic la montre dans le sac")
	cas._cliquer(cas.panneau._boutons_onglets[Panneau.Onglet.ATELIER])
	cas._cliquer(a.batiment)
	verifier(cas.panneau.fiche_mon.village.is_visible_in_tree() and cas.panneau.fiche_mon.village.objectif == "atelier", "accès à l'amélioration")
	_fin()
