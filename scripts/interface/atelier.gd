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
const Lisse := preload("res://scripts/dessin_lisse.gd")
const Village := preload("res://scripts/interface/village.gd")
const Pose := preload("res://scripts/interface/pose.gd")

const BANDEAU := Rect2(12, 8, 1152, 48)
const RECETTES := Rect2(12, 62, 494, 471)
const FICHE := Rect2(514, 62, 366, 471)
const COMMANDES := Rect2(888, 62, 276, 471)
const DERNIERES := 8
const PLACES_PAR_PAGE := 3
const MANQUE := Color("ffb0a6")
const ASSEZ := Color("8fe6b4")

var partie: Partie
var recette := ""
var quantite := 1
var boutons := {}
## Une page montre trois emplacements ; son onglet les nomme.
var pages: Array[Control] = []
var onglets: Array[Button] = []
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
var _titres := {}
var _titre_chances: Label
var _titre_dernieres: Label
var _possede: Label
var _vide: Label
var _commande_appuyee := 0


func _init(p: Partie) -> void:
	partie = p
	recette = partie.atelier.recettes.keys()[0]
	size = Vector2(1176, 541)
	_construire_bandeau()
	_construire_recettes()
	_construire_fiche()
	_construire_commandes()


func _draw() -> void:
	draw_style_box(Style.capsule(), BANDEAU)
	for cadre: Rect2 in [RECETTES, FICHE, COMMANDES]:
		draw_style_box(Style.cuir(), cadre)
	draw_style_box(Style.boite(Style.CREME, Style.OR, 2, 16, 0, 0), Rect2(528, 76, 338, 128))
	Lisse.ellipse(self, Vector2(598, 180), Vector2(52, 12), Color(Style.FAUVE, 0.22))


func _construire_bandeau() -> void:
	var x := BANDEAU.position.x + 22
	for poste: Dictionary in partie.postes():
		var ressource: String = poste.ressource
		Pose.image(self, Rect2(x, 15, 34, 34), Objets.illustration(ressource))
		stocks[ressource] = Pose.texte(self, Rect2(x + 40, 12, 144, 40), 16, Style.CREME, true, HORIZONTAL_ALIGNMENT_LEFT)
		x += 190
	batiment = Pose.bouton(self, Rect2(798, 15, 352, 34), voir_village.emit, 14, Style.OR)


func _construire_recettes() -> void:
	var places: Array = Partie.Atelier.TENUE_VIDE.keys()
	var nombre_pages := ceili(float(places.size()) / PLACES_PAR_PAGE)
	var largeur := (470.0 - 6.0 * (nombre_pages - 1)) / nombre_pages
	for i: int in nombre_pages:
		var onglet := Pose.bouton(self, Rect2(RECETTES.position.x + 12 + i * (largeur + 6), 69, largeur, 32), montrer_page.bind(i), 13)
		onglet.toggle_mode = true
		_surligner(onglet)
		onglets.append(onglet)
	for i: int in nombre_pages:
		var page := Control.new()
		page.mouse_filter = MOUSE_FILTER_IGNORE
		page.size = size
		add_child(page)
		pages.append(page)
		var y := 105.0
		for place: String in places.slice(i * PLACES_PAR_PAGE, (i + 1) * PLACES_PAR_PAGE):
			_titres[place] = Pose.texte(page, Rect2(26, y, 466, 20), 15, Style.OR, true, HORIZONTAL_ALIGNMENT_LEFT)
			var x := RECETTES.position.x + 12
			for id: String in partie.atelier.recettes:
				if partie.atelier.recettes[id].emplacement == place:
					_ajouter_recette(page, id, Rect2(x, y + 21, 113, 116))
					x += 119
			y += 141
	montrer_page(page_de(recette))


func _surligner(b: Button) -> void:
	for etat: String in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(etat, Style.boite(Style.ORANGE, Color("fffbe6"), 4, 12, 4, 1))


func _ajouter_recette(page: Control, id: String, cadre: Rect2) -> void:
	var b := Pose.bouton(page, cadre, choisir.bind(id), 13)
	b.toggle_mode = true
	_surligner(b)
	b.name = id
	var image := Pose.image(b, Rect2(22, 4, 69, 69), Objets.illustration(id))
	var titre := Pose.texte(b, Rect2(4, 72, 105, 20), 13, Style.CONTOUR)
	Pose.image(b, Rect2(22, 92, 20, 20), Objets.icone_effet(partie.atelier.recettes[id].effet))
	var bonus := Pose.texte(b, Rect2(45, 91, 60, 22), 13, Color("20634f"), true, HORIZONTAL_ALIGNMENT_LEFT)
	boutons[id] = b
	b.set_meta("vue", {"image": image, "titre": titre, "bonus": bonus})


func _construire_fiche() -> void:
	illustration = Pose.image(self, Rect2(540, 80, 116, 116))
	nom = Pose.texte(self, Rect2(668, 82, 190, 30), 21, Style.CONTOUR, true, HORIZONTAL_ALIGNMENT_LEFT)
	effet = Pose.texte(self, Rect2(668, 111, 190, 24), 15, Color("20634f"), true, HORIZONTAL_ALIGNMENT_LEFT)
	detail = Pose.texte(self, Rect2(668, 137, 190, 62), 13, Style.CONTOUR, false, HORIZONTAL_ALIGNMENT_LEFT)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_titre_chances = Pose.texte(self, Rect2(534, 326, 326, 20), 13, Style.OR)
	for rang: int in partie.atelier.qualites.size():
		var l := Pose.texte(self, Rect2(530 + rang * 67, 348, 64, 46), 16, Style.CONTOUR)
		l.mouse_filter = MOUSE_FILTER_PASS
		l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		l.add_theme_stylebox_override("normal", Style.boite(Style.CREME, Objets.couleur(rang), 3, 10, 0, 4))
		noms_qualites.append(Pose.texte(l, Rect2(3, 20, 58, 23), 11, Style.CONTOUR, false))
		chances.append(l)
	_possede = Pose.texte(self, Rect2(534, 395, 326, 22), 13, Style.CREME, false)
	moins = Pose.bouton(self, Rect2(534, 420, 54, 42), _changer_quantite.bind(-1), 24)
	moins.text = "−"
	nombre = Pose.texte(self, Rect2(592, 420, 112, 42), 26, Style.CREME)
	nombre.add_theme_stylebox_override("normal", Style.boite(Color("1f110e8c"), Style.OR, 1, 12, 0, 0))
	plus = Pose.bouton(self, Rect2(708, 420, 54, 42), _changer_quantite.bind(1), 24)
	plus.text = "+"
	maximum = Pose.bouton(self, Rect2(770, 420, 90, 42), func() -> void:
		quantite = maxi(1, partie.fabricables(recette))
		actualiser(), 15, Style.OR)
	fabriquer = Pose.bouton(self, Rect2(534, 468, 326, 52), _commander, 18, Color("9ceac4"))


func _ajouter_ingredient() -> void:
	var ligne := Control.new()
	ligne.mouse_filter = MOUSE_FILTER_IGNORE
	ligne.size = Vector2(326, 36)
	add_child(ligne)
	var c := CaseObjet.new(36)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.focus_mode = FOCUS_NONE
	ligne.add_child(c)
	var titre := Pose.texte(ligne, Rect2(46, 0, 171, 36), 14, Style.CREME, false, HORIZONTAL_ALIGNMENT_LEFT)
	var compte := Pose.texte(ligne, Rect2(222, 0, 104, 36), 18, ASSEZ, true, HORIZONTAL_ALIGNMENT_RIGHT)
	ingredients.append({"ligne": ligne, "case": c, "titre": titre, "compte": compte})


func _construire_commandes() -> void:
	var x := COMMANDES.position.x + 12
	file = Pose.texte(self, Rect2(x, 70, 252, 26), 17, Style.OR)
	_vide = Pose.texte(self, Rect2(x + 10, 120, 232, 150), 15, Style.CREME, false)
	_vide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for i: int in partie.atelier.capacite:
		var ligne := Control.new()
		ligne.position = Vector2(x, 100 + i * 51)
		ligne.size = Vector2(252, 48)
		add_child(ligne)
		var c := CaseObjet.new(48)
		c.mouse_filter = MOUSE_FILTER_IGNORE
		c.focus_mode = FOCUS_NONE
		ligne.add_child(c)
		var titre := Pose.texte(ligne, Rect2(56, 0, 152, 20), 14, Style.CREME, true, HORIZONTAL_ALIGNMENT_LEFT)
		var reste := Pose.texte(ligne, Rect2(56, 18, 152, 18), 13, Style.OR, false, HORIZONTAL_ALIGNMENT_LEFT)
		var jauge := ProgressBar.new()
		Village.jauge(jauge)
		jauge.mouse_filter = MOUSE_FILTER_IGNORE
		jauge.position = Vector2(56, 38)
		jauge.size = Vector2(152, 9)
		jauge.custom_minimum_size.y = 9
		ligne.add_child(jauge)
		var annuler := Pose.BoutonSuivi.new()
		Pose.bouton(ligne, Rect2(214, 7, 36, 34), _annuler.bind(i), 18, Style.CREME, annuler)
		annuler.text = "×"
		annuler.button_down.connect(func() -> void: _commande_appuyee = commandes[i].id)
		# Au deuxième appui, la croix peut déjà viser la commande suivante.
		annuler.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.double_click and e.button_index == MOUSE_BUTTON_LEFT:
				annuler.accept_event())
		commandes.append({"ligne": ligne, "case": c, "titre": titre, "reste": reste, "jauge": jauge, "annuler": annuler, "id": 0})
	_titre_dernieres = Pose.texte(self, Rect2(x, 362, 252, 26), 15, Style.OR)
	for i: int in DERNIERES:
		var c := CaseObjet.new(58)
		c.position = Vector2(x + 1 + (i % 4) * 64, 394 + floori(i / 4.0) * 64)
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
	var revenus := partie.revenus()
	for poste: Dictionary in partie.postes():
		var stock: Label = stocks[poste.ressource]
		stock.text = "%d  %s" % [floori(partie.ressources[poste.ressource]),
			Langues.texte("VILLAGE_TAUX", ["+%d" % roundi(revenus.get(poste.id, 0.0))])]
		stock.tooltip_text = Langues.ressource(poste.ressource)
		Pose.ajuster(stock, 16)
	batiment.text = Langues.texte("ATELIER_NIVEAU", [Village.nom("atelier"), partie.village.niveaux.atelier,
		100 - partie.atelier.chances()[0]])
	batiment.tooltip_text = Langues.texte("ATELIER_NIVEAU_AIDE")
	Pose.ajuster_bouton(batiment, 14)
	_actualiser_recettes()
	_actualiser_fiche()
	_actualiser_commandes()
	_actualiser_dernieres()


func _actualiser_recettes() -> void:
	for place: String in _titres:
		_titres[place].text = Objets.emplacement(place)
	var places: Array = Partie.Atelier.TENUE_VIDE.keys()
	for i: int in onglets.size():
		onglets[i].text = " · ".join(places.slice(i * PLACES_PAR_PAGE, (i + 1) * PLACES_PAR_PAGE).map(Objets.emplacement))
		Pose.ajuster_bouton(onglets[i], 13)
	for id: String in boutons:
		var modele: Dictionary = partie.atelier.recettes[id]
		var b: Button = boutons[id]
		var vue: Dictionary = b.get_meta("vue")
		var payable := partie.peut_payer(modele.cout)
		vue.image.modulate.a = 1.0 if payable else 0.5
		vue.titre.text = Objets.nom(id)
		vue.titre.modulate.a = 1.0 if payable else 0.72
		Pose.ajuster(vue.titre, 13)
		vue.bonus.text = "+" + Objets.pourcent(modele.bonus)
		b.tooltip_text = Objets.nom(id) + "\n" + Objets.bonus(modele, modele.bonus)
		b.accessibility_name = b.tooltip_text.replace("\n", " · ")
		b.set_pressed_no_signal(id == recette)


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
		var centre := 206 + (i + 0.5) * 120 / ressources.size()
		ligne.position = Vector2(534, centre - ligne.size.y / 2)
		var ressource: String = ressources[i]
		var stock: float = partie.ressources[ressource]
		vue.case.afficher(Objets.illustration(ressource), 0)
		vue.titre.text = Langues.ressource(ressource)
		Pose.ajuster(vue.titre, 14)
		vue.compte.text = "%d/%d" % [floori(stock), prix[ressource]]
		Pose.ajuster(vue.compte, 18)
		vue.compte.add_theme_color_override("font_color", ASSEZ if stock >= prix[ressource] else MANQUE)


func _actualiser_fiche() -> void:
	var a := partie.atelier
	var modele: Dictionary = a.recettes[recette]
	illustration.texture = Objets.illustration(recette)
	nom.text = Objets.nom(recette)
	Pose.ajuster(nom, 21)
	effet.text = Objets.bonus(modele, modele.bonus, true)
	effet.tooltip_text = Objets.bonus(modele, modele.bonus)
	Pose.ajuster(effet, 16)
	detail.text = Objets.detail(recette)
	_actualiser_ingredients(a.prix(recette, quantite))
	_titre_chances.text = Langues.texte("ATELIER_CHANCES")
	var parts := a.chances()
	for rang: int in chances.size():
		var chance := chances[rang]
		var qualite := noms_qualites[rang]
		chance.text = Objets.pourcent(parts[rang] / 100.0)
		qualite.text = Objets.qualite(rang, a.qualites)
		Pose.ajuster(qualite, 12)
		# À 0 %, inverser le contraste sans atténuer le nom, enfant du pourcentage.
		var disponible := parts[rang] > 0
		var boite := chance.get_theme_stylebox("normal") as StyleBoxFlat
		boite.bg_color = Style.CREME.lerp(boite.border_color, 0.34) if disponible else Style.CONTOUR
		var encre := Style.CONTOUR if disponible else Style.CREME
		chance.add_theme_color_override("font_color", encre)
		qualite.add_theme_color_override("font_color", encre)
		chance.tooltip_text = "%s\n%s" % [qualite.text, Objets.bonus(modele, a.bonus(recette, rang))]
	var portes := partie.porteurs()
	var total := 0
	var sur_mons := 0
	for id: int in a.pieces:
		if a.pieces[id] == recette:
			total += 1
			sur_mons += int(portes.has(id))
	_possede.text = Langues.texte("ATELIER_STOCK", [total - sur_mons, sur_mons])
	_actualiser_achat(modele)


func _actualiser_achat(modele: Dictionary) -> void:
	var atelier := partie.atelier
	var possibles := partie.fabricables(recette)
	var pleine := atelier.file.size() >= atelier.capacite
	nombre.text = str(quantite)
	Style.desactiver(moins, quantite <= 1)
	Style.desactiver(plus, quantite >= possibles)
	Style.desactiver(maximum, quantite >= possibles)
	maximum.text = Langues.texte("ATELIER_MAX")
	if not atelier.recette_debloquee(recette):
		var carte := Langues.texte("CARNET_CARTE", [atelier.carte_requise(recette)])
		fabriquer.text = Langues.texte("EXP_DEBLOQUER", [carte])
	elif pleine:
		fabriquer.text = Langues.texte("ATELIER_PLEIN")
	elif possibles == 0:
		fabriquer.text = Langues.texte("ATELIER_MANQUE", [_manque(modele)])
	else:
		fabriquer.text = "%s%s\n%s" % [Langues.texte("ATELIER_CREER"), "  ×%d" % quantite if quantite > 1 else "",
			Langues.duree(float(modele.secondes) * quantite)]
	Pose.ajuster_bouton(fabriquer, 18)
	# Si les manques tiennent mal sur une ligne, garder le nom et le nombre du dernier ingrédient ensemble.
	if fabriquer.get_theme_font_size("font_size") < 14 and fabriquer.text.contains(" + "):
		fabriquer.text = "\n+ ".join(fabriquer.text.rsplit(" + ", true, 1))
		Pose.ajuster_bouton(fabriquer, 18)
	Style.desactiver(fabriquer, pleine or possibles == 0)


func _manque(modele: Dictionary) -> String:
	var manques := {}
	for ressource: String in modele.cout:
		var ecart: float = float(modele.cout[ressource]) - partie.ressources[ressource]
		if ecart > 0:
			manques[ressource] = ecart
	return _quantites(manques)


func _quantites(ressources: Dictionary) -> String:
	var liste: PackedStringArray = []
	for nom_ressource: String in ressources:
		liste.append("%d %s" % [ceili(ressources[nom_ressource]), Langues.ressource(nom_ressource)])
	return " + ".join(liste)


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
			vue.annuler.informer(Langues.texte("ATELIER_ANNULER_BLOQUE", [_quantites(manque)]))
		vue.reste.add_theme_color_override("font_color", Style.OR if manque.is_empty() else MANQUE)
		Pose.ajuster(vue.reste, 13)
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
