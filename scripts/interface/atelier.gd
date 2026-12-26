## Fabrication : à gauche tout ce qu'on sait faire, au milieu la recette choisie avec ses ingrédients et sa
## quantité, à droite les commandes en cours et les dernières pièces sorties. Porter se fait dans l'inventaire.
extends Control

signal modification
signal voir_piece(id: int)
signal voir_village

const Partie := preload("res://scripts/jeu/partie.gd")
const Objets := preload("res://scripts/interface/objets_equipement.gd")
const CaseObjet := preload("res://scripts/interface/case_objet.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Village := preload("res://scripts/interface/village.gd")
const Pose := preload("res://scripts/interface/pose.gd")


const STOCKS := Rect2(112, 62, 470, 36)
const RECETTES := Rect2(112, 106, 470, 484)
const FICHE := Rect2(592, 206, 336, 384)
const COMMANDES := Rect2(938, 62, 248, 528)
const DERNIERES := 8
const PLACES_PAR_PAGE := 3
const MANQUE := Style.DANGER_TEXTE
const ASSEZ := Style.REUSSITE_TEXTE

var partie: Partie
var recette := ""
var quantite := 1
var boutons := {}
## Une page montre trois emplacements ; son onglet les nomme.
var pages: Array[Control] = []
var onglets: Array[Button] = []
var _pages_choix := Style.Capsule.new()
var fabriquer: Button
var moins: Button
var plus: Button
var maximum: Button
var nombre: Label
var ingredients: Array[Dictionary] = []
var chances: Array[Label] = []
var noms_qualites: Array[Label] = []
var commandes: Array[Dictionary] = []
var dernieres: Array[CaseObjet] = []
var stocks := {}
var batiment: Button
var nom: Label
var effet: Label
var detail: Label
var file: Label
var illustration: TextureRect
var _fond_objet := Style.Vedette.new(24.0)
var _titre: Label
var _titres := {}
var _titre_chances: Label
var _titre_dernieres: Label
var _possede: Label
var _vide: Label
var _commande_appuyee := 0


func _init(p: Partie) -> void:
	partie = p
	recette = partie.atelier.recettes.keys()[0]
	size = Vector2(1200, 602)
	_titre = Style.titre_page(self)
	_construire_bandeau()
	_construire_recettes()
	_construire_fiche()
	_construire_commandes()


func _draw() -> void:
	draw_style_box(Style.carte(18), STOCKS)
	for cadre: Rect2 in [RECETTES, FICHE, COMMANDES]:
		draw_style_box(Style.carte(), cadre)


func _construire_bandeau() -> void:
	var x := STOCKS.position.x + 7
	for poste: Dictionary in partie.postes():
		var ressource: String = poste.ressource
		Pose.image(self, Rect2(x, 69, 22, 22), Objets.illustration(ressource))
		stocks[ressource] = Pose.texte(self, Rect2(x + 24, 64, 91, 32), 13, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_LEFT)
		x += 115
	batiment = Pose.bouton(self, Rect2(806, 14, 284, 36), voir_village.emit)
	Style.bouton_secondaire(batiment, 13)


func _construire_recettes() -> void:
	var places: Array = Partie.Atelier.TENUE_VIDE.keys()
	_pages_choix.position = RECETTES.position + Vector2(10, 10)
	_pages_choix.size = Vector2(RECETTES.size.x - 20, 34)
	add_child(_pages_choix)
	for i: int in ceili(float(places.size()) / PLACES_PAR_PAGE):
		var onglet := _pages_choix.ajouter("", montrer_page.bind(i))
		onglet.focus_mode = FOCUS_ALL
		onglets.append(onglet)
	for i: int in onglets.size():
		var page := Control.new()
		page.mouse_filter = MOUSE_FILTER_IGNORE
		page.size = size
		add_child(page)
		pages.append(page)
		var y := RECETTES.position.y + 48
		for place: String in places.slice(i * PLACES_PAR_PAGE, (i + 1) * PLACES_PAR_PAGE):
			_titres[place] = Pose.texte(page, Rect2(126, y, 440, 20), 14, Style.SECONDAIRE, true, HORIZONTAL_ALIGNMENT_LEFT)
			var x := RECETTES.position.x + 12
			for id: String in partie.atelier.recettes:
				if partie.atelier.recettes[id].emplacement == place:
					_ajouter_recette(page, id, Rect2(x, y + 21, 105, 116))
					x += 113.5
			y += 145
	montrer_page(page_de(recette))


## Une carte de recette : fond pâle de ce qu'elle améliore, pied blanc avec son nom et son bonus.
func _ajouter_recette(page: Control, id: String, cadre: Rect2) -> void:
	const RAYON := 16
	var b := Pose.bouton(page, cadre, choisir.bind(id))
	b.toggle_mode = true
	b.name = id
	var fond := Style.couleur_effet(partie.atelier.recettes[id].effet).lightened(0.4)
	for etat: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var teinte := fond.darkened(0.05) if etat == "hover" else fond
		b.add_theme_stylebox_override(etat, Style.boite(teinte, Color.TRANSPARENT, 0, RAYON, 0, 0))
	b.add_theme_stylebox_override("focus", Style.boite(Color.TRANSPARENT, Style.INFO, 3, RAYON, 0, 0))
	var pied := Panel.new()
	pied.mouse_filter = MOUSE_FILTER_IGNORE
	pied.position = Vector2(0, cadre.size.y - 42)
	pied.size = Vector2(cadre.size.x, 42)
	pied.add_theme_stylebox_override("panel", Style.ouvert_en_bas(Style.boite(Style.BLANC, Color.TRANSPARENT, 0, RAYON, 0, 0)))
	b.add_child(pied)
	# Le contour noir referme la carte, dont le pied est blanc.
	var tour := Panel.new()
	tour.mouse_filter = MOUSE_FILTER_IGNORE
	tour.size = cadre.size
	b.add_child(tour)
	var image := Pose.image(b, Rect2(19, 4, 67, 67), Objets.illustration(id))
	var titre := Pose.texte(b, Rect2(4, 75, 97, 20), 13, Style.ENCRE)
	var puce := Style.Puce.new(partie.atelier.recettes[id].effet, 18)
	puce.position = Vector2(22, 94)
	b.add_child(puce)
	var bonus := Pose.texte(b, Rect2(43, 93, 58, 20), 13, Style.REUSSITE_TEXTE, true, HORIZONTAL_ALIGNMENT_LEFT)
	boutons[id] = b
	b.set_meta("vue", {"image": image, "titre": titre, "bonus": bonus, "tour": tour})


static func _cercler(b: Button, choisie: bool) -> void:
	var vue: Dictionary = b.get_meta("vue")
	b.set_pressed_no_signal(choisie)
	if vue.get("choisie") == choisie:
		return
	vue.choisie = choisie
	var forme := Style.anneau_selection(16) if choisie else Style.boite(Color.TRANSPARENT, Style.CONTOUR, 2, 16, 0, 0)
	vue.tour.add_theme_stylebox_override("panel", forme)


## L'objet choisi en grand sur la couleur de son effet, sa carte dessous.
func _construire_fiche() -> void:
	_fond_objet.position = Vector2(FICHE.position.x, 62)
	_fond_objet.size = Vector2(FICHE.size.x, 138)
	_fond_objet.poser(Vector2(FICHE.size.x * 0.5, 122), 62)
	add_child(_fond_objet)
	illustration = Pose.image(self, Rect2(FICHE.get_center().x - 66, 54, 132, 132))
	var x := FICHE.position.x + 14
	nom = Pose.texte(self, Rect2(x, 214, 308, 28), 22, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_LEFT)
	nom.clip_text = true
	effet = Pose.texte(self, Rect2(x, 214, 308, 28), 16, Style.REUSSITE_TEXTE, true, HORIZONTAL_ALIGNMENT_RIGHT)
	detail = Pose.texte(self, Rect2(x, 243, 308, 38), 13, Style.SECONDAIRE, false, HORIZONTAL_ALIGNMENT_LEFT)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_titre_chances = Pose.texte(self, Rect2(x, 396, 308, 20), 13, Style.SECONDAIRE, true, HORIZONTAL_ALIGNMENT_LEFT)
	for rang: int in partie.atelier.qualites.size():
		var l := Pose.texte(self, Rect2(x + rang * 62, 418, 60, 44), 15, Style.ENCRE)
		l.mouse_filter = MOUSE_FILTER_PASS
		l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		l.add_theme_stylebox_override("normal", Style.boite(Style.BLANC, Objets.couleur(rang), 2, 13, 0, 3))
		noms_qualites.append(Pose.texte(l, Rect2(4, 21, 52, 18), 11, Style.ENCRE))
		chances.append(l)
	_possede = Pose.texte(self, Rect2(x, 463, 308, 20), 12, Style.SECONDAIRE, true, HORIZONTAL_ALIGNMENT_LEFT)
	moins = Pose.bouton(self, Rect2(x, 484, 48, 40), _changer_quantite.bind(-1))
	moins.text = "−"
	nombre = Pose.texte(self, Rect2(x + 54, 484, 112, 40), 24, Style.ENCRE)
	nombre.add_theme_stylebox_override("normal", Style.boite(Style.BLANC, Style.RAIL_BARRE, 2, 14, 0, 0))
	plus = Pose.bouton(self, Rect2(x + 172, 484, 48, 40), _changer_quantite.bind(1))
	plus.text = "+"
	maximum = Pose.bouton(self, Rect2(x + 226, 484, 82, 40), func() -> void:
		quantite = maxi(1, partie.fabricables(recette))
		actualiser())
	for b: Button in [moins, plus]:
		Style.bouton_secondaire(b, 22)
	Style.bouton_secondaire(maximum, 15)
	fabriquer = Pose.bouton(self, Rect2(x, 528, 308, 54), _commander)
	Style.bouton_principal(fabriquer, 16)
	# La police s'ajuste à la place : sans cela, un manque trop long élargissait le bouton pour de bon.
	for b: Button in [fabriquer, batiment]:
		b.clip_text = true


func _ajouter_ingredient() -> void:
	var ligne := Panel.new()
	ligne.mouse_filter = MOUSE_FILTER_IGNORE
	ligne.size = Vector2(308, 34)
	add_child(ligne)
	var c := CaseObjet.new(28)
	c.position = Vector2(4, 3)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.focus_mode = FOCUS_NONE
	ligne.add_child(c)
	var titre := Pose.texte(ligne, Rect2(40, 0, 160, 34), 14, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_LEFT)
	var compte := Pose.texte(ligne, Rect2(204, 0, 94, 34), 16, ASSEZ, true, HORIZONTAL_ALIGNMENT_RIGHT)
	ingredients.append({"ligne": ligne, "case": c, "titre": titre, "compte": compte})


func _construire_commandes() -> void:
	var x := COMMANDES.position.x + 12
	file = Pose.texte(self, Rect2(x, 70, 224, 28), 16, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_LEFT)
	_vide = Pose.texte(self, Rect2(x + 6, 120, 212, 240), 14, Style.SECONDAIRE, true)
	_vide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for i: int in partie.atelier.capacite:
		var ligne := Panel.new()
		ligne.position = Vector2(x, 102 + i * 63)
		ligne.size = Vector2(224, 58)
		# La première avance, les autres attendent.
		ligne.add_theme_stylebox_override("panel", Style.boite(Style.REUSSITE_PALE if i == 0 else Style.BOUTON_CLAIR,
			Color.TRANSPARENT, 0, 14, 0, 0))
		add_child(ligne)
		var c := CaseObjet.new(46)
		c.position = Vector2(6, 6)
		c.mouse_filter = MOUSE_FILTER_IGNORE
		c.focus_mode = FOCUS_NONE
		ligne.add_child(c)
		var titre := Pose.texte(ligne, Rect2(60, 5 if i == 0 else 10, 124, 19), 14, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_LEFT)
		var reste := Pose.texte(ligne, Rect2(60, 24 if i == 0 else 29, 122, 18), 12, Style.ENCRE, false, HORIZONTAL_ALIGNMENT_LEFT)
		var jauge := ProgressBar.new()
		Style.barre(jauge, Style.REUSSITE, Style.BLANC)
		jauge.position = Vector2(60, 44)
		jauge.size = Vector2(124, 8)
		ligne.add_child(jauge)
		var annuler := Pose.BoutonSuivi.new()
		Pose.bouton(ligne, Rect2(188, 14, 30, 30), _annuler.bind(i), 18, Style.BLANC, annuler)
		Style.bouton_danger(annuler, 18)
		for etat: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			annuler.get_theme_stylebox(etat).set_content_margin_all(0)
		annuler.text = "×"
		annuler.button_down.connect(func() -> void: _commande_appuyee = commandes[i].id)
		# Au deuxième appui, la croix peut déjà viser la commande suivante.
		annuler.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.double_click and e.button_index == MOUSE_BUTTON_LEFT:
				annuler.accept_event())
		commandes.append({"ligne": ligne, "case": c, "titre": titre, "reste": reste, "jauge": jauge, "annuler": annuler, "id": 0})
	_titre_dernieres = Pose.texte(self, Rect2(x, 424, 224, 28), 16, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_LEFT)
	for i: int in DERNIERES:
		var c := CaseObjet.new(50)
		c.position = Vector2(x + (i % 4) * 58, 458 + floori(i / 4.0) * 60)
		c.pressed.connect(_voir_derniere.bind(i))
		add_child(c)
		dernieres.append(c)


# --- Gestes -------------------------------------------------------------------------------------------------------

func page_de(id: String) -> int:
	return floori(float(Partie.Atelier.TENUE_VIDE.keys().find(partie.atelier.recettes[id].emplacement)) / PLACES_PAR_PAGE)


## Feuilleter ne change pas la recette choisie.
func montrer_page(numero: int) -> void:
	for i: int in pages.size():
		pages[i].visible = i == numero
		onglets[i].set_pressed_no_signal(i == numero)


func choisir(id: String) -> void:
	recette = id
	montrer_page(page_de(id))
	quantite = 1
	actualiser()


func _changer_quantite(pas: int) -> void:
	# Maj + clic avance de dix, comme dans les jeux de gestion.
	quantite += pas * (10 if Input.is_key_pressed(KEY_SHIFT) else 1)
	actualiser()


func _commander() -> void:
	if partie.fabriquer(recette, quantite):
		quantite = 1
		actualiser()
		modification.emit()
	else:
		actualiser()


func _annuler(i: int) -> void:
	# Une livraison peut changer la ligne entre l'appui et le relâchement.
	var id: int = commandes[i].id
	var annule := id == _commande_appuyee and partie.annuler_commande(id)
	actualiser()
	if annule:
		modification.emit()


func _voir_derniere(i: int) -> void:
	if not dernieres[i].contenu.is_empty():
		voir_piece.emit(dernieres[i].contenu.id)


# --- Relire -------------------------------------------------------------------------------------------------------

func actualiser() -> void:
	quantite = clampi(quantite, 1, maxi(1, partie.fabricables(recette)))
	_titre.text = Langues.texte("ONGLET_ATELIER")
	var revenus := partie.revenus_nets(partie.revenus())
	var police := 13
	for poste: Dictionary in partie.postes():
		var stock: Label = stocks[poste.ressource]
		stock.text = "%s  %s" % [Langues.nombre(floorf(partie.ressources[poste.ressource])),
			Langues.texte("VILLAGE_TAUX", [Langues.taux(float(revenus[poste.id]))])]
		stock.tooltip_text = Langues.ressource(poste.ressource)
		Pose.ajuster(stock, 13)
		police = mini(police, stock.get_theme_font_size("font_size"))
	# Quatre nombres, une seule taille : celle du plus long.
	for stock: Label in stocks.values():
		stock.add_theme_font_size_override("font_size", police)
	batiment.text = Langues.texte("ATELIER_NIVEAU", [Village.nom("atelier"), partie.village.niveaux.atelier,
		100 - partie.atelier.chances()[0]])
	batiment.tooltip_text = Langues.texte("ATELIER_NIVEAU_AIDE")
	Pose.ajuster_bouton(batiment, 13)
	_actualiser_recettes()
	_actualiser_fiche()
	_actualiser_commandes()
	_actualiser_dernieres()


func _actualiser_recettes() -> void:
	for place: String in _titres:
		_titres[place].text = Objets.emplacement(place)
	var places: Array = Partie.Atelier.TENUE_VIDE.keys()
	for i: int in onglets.size():
		_pages_choix.ecrire(i, " · ".join(places.slice(i * PLACES_PAR_PAGE, (i + 1) * PLACES_PAR_PAGE).map(Objets.emplacement)))
	for id: String in boutons:
		var modele: Dictionary = partie.atelier.recettes[id]
		var b: Button = boutons[id]
		var vue: Dictionary = b.get_meta("vue")
		var payable := partie.atelier.recette_debloquee(id) and partie.peut_payer(modele.cout)
		vue.image.modulate.a = 1.0 if payable else 0.5
		vue.titre.text = Objets.nom(id)
		vue.titre.modulate.a = 1.0 if payable else 0.72
		Pose.ajuster(vue.titre, 13)
		vue.bonus.text = "+" + Objets.pourcent(modele.bonus)
		b.tooltip_text = Objets.nom(id) + "\n" + Objets.bonus(modele, modele.bonus)
		b.accessibility_name = b.tooltip_text.replace("\n", " · ")
		_cercler(b, id == recette)


## Les lignes se partagent la même hauteur pour garder les boutons en place d'une recette à l'autre.
func _actualiser_ingredients(prix: Dictionary) -> void:
	var ressources := prix.keys()
	while ingredients.size() < ressources.size():
		_ajouter_ingredient()
	for i: int in ingredients.size():
		var vue := ingredients[i]
		var ligne: Control = vue.ligne
		ligne.visible = i < ressources.size()
		if not ligne.visible:
			continue
		var centre := 282 + (i + 0.5) * 112 / ressources.size()
		ligne.position = Vector2(FICHE.position.x + 14, centre - ligne.size.y / 2)
		var ressource: String = ressources[i]
		var stock: float = partie.ressources[ressource]
		vue.case.afficher(Objets.illustration(ressource), 0)
		vue.titre.text = Langues.ressource(ressource)
		Pose.ajuster(vue.titre, 14)
		vue.compte.text = "%s/%s" % [Langues.nombre(floorf(stock)), Langues.nombre(prix[ressource])]
		Pose.ajuster(vue.compte, 16)
		var assez: bool = stock >= prix[ressource]
		vue.compte.add_theme_color_override("font_color", ASSEZ if assez else MANQUE)
		if vue.get("assez") != assez:
			vue.assez = assez
			ligne.add_theme_stylebox_override("panel", Style.boite(Style.BOUTON_CLAIR if assez else Style.DANGER_PALE,
				Color.TRANSPARENT, 0, 12, 0, 0))


func _actualiser_fiche() -> void:
	var a := partie.atelier
	var modele: Dictionary = a.recettes[recette]
	illustration.texture = Objets.illustration(recette)
	_fond_objet.montrer(partie.atelier.recettes[recette].effet)
	nom.text = Objets.nom(recette)
	effet.text = Objets.bonus(modele, modele.bonus, true)
	effet.tooltip_text = Objets.bonus(modele, modele.bonus)
	Pose.ajuster(effet, 16)
	# Le nom et le bonus se partagent la même ligne.
	nom.size.x = 300 - effet.get_combined_minimum_size().x
	Pose.ajuster(nom, 22)
	detail.text = Objets.detail(recette)
	var prix := a.prix(recette, quantite)
	_actualiser_ingredients(prix)
	_titre_chances.text = Langues.texte("ATELIER_CHANCES")
	var parts := a.chances()
	for rang: int in chances.size():
		var chance := chances[rang]
		var qualite := noms_qualites[rang]
		chance.text = Objets.pourcent(parts[rang] / 100.0)
		qualite.text = Objets.qualite(rang, a.qualites)
		# À 0 %, l'étiquette s'éteint : fond gris, texte encore lisible.
		var disponible := parts[rang] > 0
		var boite := chance.get_theme_stylebox("normal") as StyleBoxFlat
		boite.bg_color = Style.QUALITES_PALES[rang] if disponible else Style.ETEINT
		boite.border_color = Objets.couleur(rang) if disponible else Style.RAIL_BARRE
		var encre: Color = Style.QUALITES_TEXTES[rang] if disponible else Style.SECONDAIRE
		chance.add_theme_color_override("font_color", encre)
		qualite.add_theme_color_override("font_color", encre)
		chance.tooltip_text = "%s\n%s" % [qualite.text, Objets.bonus(modele, a.bonus(recette, rang))]
	_repartir_chances()
	var portes := partie.porteurs()
	var total := 0
	var sur_mons := 0
	for id: int in a.pieces:
		if a.pieces[id] == recette:
			total += 1
			sur_mons += int(portes.has(id))
	_possede.text = Langues.texte("ATELIER_STOCK", [total - sur_mons, sur_mons])
	_actualiser_achat(modele, prix)


## Chaque étiquette prend la place de son nom : « Légendaire » reste lisible à côté de « Rare ».
func _repartir_chances() -> void:
	const ECART := 2.0
	var police := noms_qualites[0].get_theme_font("font")
	var largeurs: Array[float] = []
	var libre := FICHE.size.x - 28 - ECART * (chances.size() - 1)
	for l: Label in noms_qualites:
		largeurs.append(maxf(30.0, ceilf(police.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x)))
		libre -= largeurs[-1]
	var x := FICHE.position.x + 14
	for rang: int in chances.size():
		var largeur := largeurs[rang] + libre / chances.size()
		chances[rang].position.x = x
		chances[rang].size.x = largeur
		noms_qualites[rang].size.x = largeur - 8
		Pose.ajuster(noms_qualites[rang], 11)
		x += largeur + ECART


func _actualiser_achat(modele: Dictionary, prix: Dictionary) -> void:
	var atelier := partie.atelier
	var possibles := partie.fabricables(recette)
	var pleine := atelier.file.size() >= atelier.capacite
	nombre.text = str(quantite)
	Style.desactiver(moins, quantite <= 1)
	Style.desactiver(plus, quantite >= possibles)
	Style.desactiver(maximum, quantite >= possibles)
	maximum.text = Langues.texte("ATELIER_MAX")
	if not atelier.recette_debloquee(recette):
		fabriquer.text = Langues.texte("ATELIER_CARTE", [atelier.carte_requise(recette)])
	elif pleine:
		fabriquer.text = Langues.texte("ATELIER_PLEIN")
	elif possibles == 0:
		var manque := Langues.manques(prix, partie.ressources)
		fabriquer.text = Langues.texte("ATELIER_MANQUE", [Langues.quantites(manque, 0, true)])
	else:
		fabriquer.text = "%s%s\n%s" % [Langues.texte("ATELIER_CREER"), "  ×%d" % quantite if quantite > 1 else "",
			Langues.duree(float(modele.secondes) * quantite)]
	# Deux lignes tiennent dans la hauteur du bouton à 16.
	Pose.ajuster_bouton(fabriquer, 15 if fabriquer.text.contains("\n") else 18)
	# Si les manques tiennent mal sur une ligne, garder le nom et le nombre du dernier ingrédient ensemble.
	if fabriquer.get_theme_font_size("font_size") < 14 and fabriquer.text.contains(" + "):
		fabriquer.text = "\n+ ".join(fabriquer.text.rsplit(" + ", true, 1))
		Pose.ajuster_bouton(fabriquer, 16)
	fabriquer.size.y = 50
	Style.desactiver(fabriquer, pleine or possibles == 0)


func _actualiser_commandes() -> void:
	var a := partie.atelier
	file.text = Langues.texte("ATELIER_FILE", [a.file.size(), a.capacite])
	_vide.visible = a.file.is_empty()
	_vide.text = Langues.texte("ATELIER_VIDE")
	for i: int in commandes.size():
		var vue := commandes[i]
		vue.ligne.visible = i < a.file.size()
		if not vue.ligne.visible:
			vue.id = 0
			continue
		var commande: Dictionary = a.file[i]
		vue.id = commande.id
		vue.case.afficher(Objets.illustration(commande.recette), 0, {"nombre": commande.nombre})
		vue.titre.text = Objets.nom(commande.recette)
		Pose.ajuster(vue.titre, 14)
		vue.reste.text = Langues.duree(ceilf(a.secondes_commande(commande)))
		vue.jauge.visible = i == 0
		if i == 0:
			vue.jauge.value = 100.0 * (1.0 - a.secondes_restantes() / float(a.recettes[commande.recette].secondes))
		var rendu := a.prix(commande.recette, commande.nombre)
		var manque := partie.place_a_liberer(rendu)
		Style.desactiver(vue.annuler, not manque.is_empty())
		if manque.is_empty():
			vue.annuler.informer(Langues.texte("ATELIER_ANNULER") + "\n" + Objets.aide_retour(rendu, manque))
		else:
			vue.reste.text += " · " + Langues.texte("ATELIER_PLACE")
			vue.annuler.informer(Langues.texte("ATELIER_ANNULER_BLOQUE", [Langues.quantites(manque)]))
		vue.reste.add_theme_color_override("font_color", Style.ENCRE if manque.is_empty() else MANQUE)
		Pose.ajuster(vue.reste, 12)
		vue.annuler.accessibility_name = vue.annuler.tooltip_text + " · " + vue.titre.text


## Les pièces les plus récentes d'abord : c'est là qu'on découvre une belle qualité.
func _actualiser_dernieres() -> void:
	_titre_dernieres.text = Langues.texte("ATELIER_DERNIERES")
	var a := partie.atelier
	var ids := a.pieces.keys()
	ids.sort()
	ids.reverse()
	for i: int in dernieres.size():
		var c := dernieres[i]
		c.set_pressed_no_signal(false)
		if i >= ids.size():
			c.contenu = {}
			c.afficher(null, CaseObjet.VIDE)
			c.tooltip_text = ""
			c.focus_mode = FOCUS_NONE
			c.mouse_default_cursor_shape = CURSOR_ARROW
			continue
		var id: int = ids[i]
		var modele: Dictionary = a.recettes[a.pieces[id]]
		c.contenu = {"id": id}
		c.focus_mode = FOCUS_ALL
		c.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		c.afficher(Objets.illustration(a.pieces[id]), a.rang(id))
		c.tooltip_text = "%s\n%s\n%s" % [Objets.nom(a.pieces[id]), Objets.qualite(a.rang(id), a.qualites),
			Objets.bonus(modele, a.bonus_piece(id))]
		c.accessibility_name = c.tooltip_text.replace("\n", " · ")
